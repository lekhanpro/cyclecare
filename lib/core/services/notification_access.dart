import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show immutable, kIsWeb;
import 'package:flutter/services.dart' show PlatformException;
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:permission_handler/permission_handler.dart' as system;
import 'package:timezone/data/latest_all.dart'
    if (dart.library.js_interop) 'no_time_zones.dart'
    as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../features/reminders/domain/reminder.dart' show ReminderPrivacy;
import '../../features/reminders/domain/reminder_planner.dart' show NoticeRepeat;
import 'notification_actions.dart';

bool _timeZonesInitialized = false;

/// Loads the time-zone database once. Android can return legacy IANA names
/// such as Asia/Calcutta, which the compact database omits, so the app ships
/// only the complete one.
void ensureTimeZones() {
  if (_timeZonesInitialized) return;
  tzdata.initializeTimeZones();
  _timeZonesInitialized = true;
}

tz.Location notificationTimeZone(String identifier) {
  ensureTimeZones();
  return tz.getLocation(identifier);
}

// ─────────────────────────────────────────────────────────────────────────────
// Notification access and delivery honesty
//
// CycleCare schedules reminders on the device through flutter_local_notifications.
// There is no server and no push. That means the app can say exactly one true
// thing about a reminder: whether the operating system accepted the schedule.
// Whether anything ever appears is decided later, by the OS, and depends on the
// per-app notification switch, battery optimisation and — on Android 12+ — the
// exact-alarm permission.
//
// So nothing in this file returns a bare `void` or a bare `bool` named
// "success". Every call that crosses into the platform comes back with what was
// asked, what the OS accepted, and what failed with the reason. The UI is then
// able to report "handed to Android" rather than "delivered", which is the only
// claim the app can actually support.
//
// The platform calls sit behind [NotificationGateway] so the reminder flows can
// be tested against a denied permission or a refusing scheduler without a
// device. [PluginNotificationGateway] is the real one.
// ─────────────────────────────────────────────────────────────────────────────

/// What the operating system has told us about posting notifications.
///
/// [notRequested] and [denied] are deliberately separate. Android reports both
/// as "notifications are not enabled", but they need opposite interfaces: one
/// asks for permission, the other has already been refused and can only be
/// fixed in system settings. Collapsing them is why apps show a permission
/// prompt that can no longer appear.
enum NotificationAccess {
  /// The app has never asked. A prompt is still possible.
  notRequested,

  /// The OS says CycleCare may post notifications.
  granted,

  /// Asked and refused, or switched off later in system settings. Only the
  /// system settings screen can change this.
  denied,

  /// The platform exposes no per-app switch we can read, so the app must not
  /// claim to know either way.
  unsupported,
}

/// Everything known about whether a scheduled reminder can actually arrive.
@immutable
class NotificationEnvironment {
  const NotificationEnvironment({
    required this.access,
    required this.exactAlarms,
    required this.canOpenSystemSettings,
  });

  /// Before the platform has been asked. Not a claim that anything is wrong.
  const NotificationEnvironment.unknown()
    : access = NotificationAccess.unsupported,
      exactAlarms = true,
      canOpenSystemSettings = false;

  final NotificationAccess access;

  /// Whether the OS will honour a to-the-minute alarm. When false, Android
  /// batches the notification into a maintenance window, so a reminder set for
  /// 8:00 may arrive meaningfully later. The schedule still succeeds.
  final bool exactAlarms;

  /// Whether this platform can deep-link to the app's own notification
  /// settings. False means the recovery copy has to describe the path instead
  /// of offering a button that would do nothing.
  final bool canOpenSystemSettings;

  /// The OS has refused. A reminder switched on now will be scheduled and will
  /// not appear.
  bool get blocked => access == NotificationAccess.denied;

  /// A prompt is still available.
  bool get canRequest => access == NotificationAccess.notRequested;

  /// Known to be allowed. Still not a promise of delivery — battery
  /// optimisation and exact-alarm limits apply on top of this.
  bool get allowed => access == NotificationAccess.granted;

  NotificationEnvironment copyWith({
    NotificationAccess? access,
    bool? exactAlarms,
    bool? canOpenSystemSettings,
  }) => NotificationEnvironment(
    access: access ?? this.access,
    exactAlarms: exactAlarms ?? this.exactAlarms,
    canOpenSystemSettings: canOpenSystemSettings ?? this.canOpenSystemSettings,
  );

  @override
  bool operator ==(Object other) =>
      other is NotificationEnvironment &&
      other.access == access &&
      other.exactAlarms == exactAlarms &&
      other.canOpenSystemSettings == canOpenSystemSettings;

  @override
  int get hashCode => Object.hash(access, exactAlarms, canOpenSystemSettings);
}

/// One reminder the OS would not take, and why.
@immutable
class ScheduleFailure {
  const ScheduleFailure({
    required this.reminderId,
    required this.reminderTitle,
    required this.reason,
  });

  final String reminderId;
  final String reminderTitle;

  /// Written for the person, not for a log. It appears in the interface.
  final String reason;
}

/// A reminder that was intentionally not scheduled, with the reason stated.
///
/// Separate from [ScheduleFailure]: nothing went wrong, there is simply nothing
/// to schedule yet — a period heads-up with no recorded period has no date to
/// count back from. Saying so is what stops the row claiming it is armed.
@immutable
class ScheduleSkip {
  const ScheduleSkip({
    required this.reminderId,
    required this.reminderTitle,
    required this.reason,
  });

  final String reminderId;
  final String reminderTitle;
  final String reason;
}

/// The result of persisting reminders and asking the OS to schedule them.
@immutable
class ReminderScheduleReport {
  const ReminderScheduleReport({
    required this.environment,
    required this.requested,
    required this.accepted,
    required this.failures,
    required this.skipped,
    this.next = const {},
  });

  const ReminderScheduleReport.none()
    : environment = const NotificationEnvironment.unknown(),
      requested = 0,
      accepted = 0,
      failures = const [],
      skipped = const [],
      next = const {};

  final NotificationEnvironment environment;

  /// Reminders that were switched on, and so had a schedule attempted.
  final int requested;

  /// Reminders the OS accepted. "Accepted", never "delivered".
  final int accepted;

  final List<ScheduleFailure> failures;
  final List<ScheduleSkip> skipped;

  /// The next accepted notice of each reminder, by reminder id.
  final Map<String, DateTime> next;

  /// Why reminder [id] is not armed, or null when it is.
  String? reasonFor(String id) {
    for (final failure in failures) {
      if (failure.reminderId == id) return failure.reason;
    }
    for (final skip in skipped) {
      if (skip.reminderId == id) return skip.reason;
    }
    return null;
  }

  bool get hasFailures => failures.isNotEmpty;
  bool get hasSkips => skipped.isNotEmpty;

  /// Everything switched on was taken by the OS. Says nothing about arrival.
  bool get fullyAccepted => failures.isEmpty && skipped.isEmpty;

  /// Timing may drift because exact alarms are unavailable.
  bool get approximate => accepted > 0 && !environment.exactAlarms;
}

/// The result of an immediate test notification.
///
/// [handedToSystem] is the honest ceiling: the OS took the request without
/// error. It is not evidence that a notification appeared, which is why the
/// interface pairs it with "if nothing appears, access is off".
@immutable
class TestNotificationReport {
  const TestNotificationReport({
    required this.handedToSystem,
    required this.environment,
    this.failureReason,
  });

  final bool handedToSystem;
  final NotificationEnvironment environment;

  /// Set when the platform call threw, or when access is known to be refused
  /// so there was no point asking.
  final String? failureReason;

  /// The OS took it and is known to be allowed to show it. Still not delivery.
  bool get plausiblyVisible => handedToSystem && !environment.blocked;
}

/// One scheduling request, resolved by the service and executed by a gateway.
@immutable
class ScheduleRequest {
  const ScheduleRequest({
    required this.id,
    required this.title,
    required this.body,
    required this.when,
    required this.channelId,
    required this.channelName,
    required this.channelDescription,
    this.repeat = NoticeRepeat.never,
    this.privacy = ReminderPrivacy.discreet,
    this.payload,
    this.doneLabel,
  });

  final int id;
  final String title;
  final String body;
  final DateTime when;
  final String channelId;
  final String channelName;
  final String channelDescription;

  /// Clock reminders repeat. A notice tied to an estimated date does not: it
  /// is rescheduled when the estimate moves.
  final NoticeRepeat repeat;
  final ReminderPrivacy privacy;

  /// Travels with the notification, so a tap or an action still knows what it
  /// is about when the app is closed.
  final NotificationPayload? payload;

  /// Label of the "done" action. Null for a notice with nothing to tick off,
  /// which then has no buttons at all.
  final String? doneLabel;

  bool get repeatDaily => repeat == NoticeRepeat.daily;
}

/// The platform calls the reminder flows depend on.
///
/// An interface rather than direct plugin use, so "permission denied" and
/// "the scheduler refused" are states a test can produce.
abstract class NotificationGateway {
  /// Prepares the plugin and timezone data. Must not request permission:
  /// the prompt belongs to a moment the person chose, not to app start.
  Future<void> initialize();

  /// The OS's current answer, or null where the platform cannot say.
  Future<bool?> notificationsEnabled();

  /// Shows the system permission prompt. Null where there is nothing to ask.
  Future<bool?> requestNotificationPermission();

  /// Whether to-the-minute alarms are permitted. Null means "not applicable",
  /// which is treated as exact.
  Future<bool?> exactAlarmsAllowed();

  /// Asks the OS to post [request] later. Throws if it refuses.
  Future<void> schedule(ScheduleRequest request, {required bool exact});

  /// Asks the OS to post a notification now. Throws if it refuses.
  Future<void> showNow({
    required int id,
    required String title,
    required String body,
    required String channelId,
    required String channelName,
  });

  Future<void> cancel(int id);

  /// Clears every scheduled and visible notification CycleCare owns.
  Future<void> cancelAll();

  /// Opens Android's "Alarms & reminders" grant. Null where there is none.
  Future<bool?> requestExactAlarms();

  /// Opens the app's own system settings. False when the platform has none.
  Future<bool> openSystemSettings();

  /// Whether [openSystemSettings] can do anything on this platform.
  bool get canOpenSystemSettings;
}

/// The real gateway: flutter_local_notifications, plus permission_handler for
/// the one thing the notification plugin cannot do — open system settings.
class PluginNotificationGateway implements NotificationGateway {
  PluginNotificationGateway({
    FlutterLocalNotificationsPlugin? plugin,
    this.onResponse,
  }) : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;

  /// Called when a notification is tapped while the app is running.
  final DidReceiveNotificationResponseCallback? onResponse;

  /// The icon it was started with. Another one means starting it again.
  String? _startedWith;

  bool get _isAndroid => !kIsWeb && Platform.isAndroid;
  bool get _isIOS => !kIsWeb && (Platform.isIOS || Platform.isMacOS);

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  IOSFlutterLocalNotificationsPlugin? get _ios => _plugin
      .resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin
      >();

  @override
  bool get canOpenSystemSettings => _isAndroid || _isIOS;

  @override
  Future<void> initialize() async {
    final zone = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(notificationTimeZone(zone.identifier));
    final icon = notificationIcon;
    if (_startedWith == icon) return;

    Future<void> start(String icon) => _plugin.initialize(
      settings: notificationSettings(icon),
      onDidReceiveNotificationResponse: onResponse,
      onDidReceiveBackgroundNotificationResponse: handleNotificationAction,
    );
    try {
      await start(icon);
    } on PlatformException {
      // A build without the drawable must still remind people.
      await start('@mipmap/ic_launcher');
    }
    _startedWith = icon;
  }

  @override
  Future<bool?> notificationsEnabled() async {
    if (_isAndroid) return _android?.areNotificationsEnabled();
    if (_isIOS) {
      final options = await _ios?.checkPermissions();
      return options?.isEnabled;
    }
    return null;
  }

  @override
  Future<bool?> requestNotificationPermission() async {
    if (_isAndroid) return _android?.requestNotificationsPermission();
    if (_isIOS) {
      return _ios?.requestPermissions(alert: true, badge: true, sound: true);
    }
    return null;
  }

  @override
  Future<bool?> exactAlarmsAllowed() async {
    if (!_isAndroid) return null;
    return _android?.canScheduleExactNotifications();
  }

  @override
  Future<bool?> requestExactAlarms() async =>
      _isAndroid ? _android?.requestExactAlarmsPermission() : null;

  @override
  Future<void> schedule(ScheduleRequest request, {required bool exact}) =>
      _plugin.zonedSchedule(
        id: request.id,
        title: request.title,
        body: request.body,
        scheduledDate: tz.TZDateTime.from(request.when, tz.local),
        notificationDetails: notificationDetails(
          channelId: request.channelId,
          channelName: request.channelName,
          channelDescription: request.channelDescription,
          privacy: request.privacy,
          doneLabel: request.doneLabel,
        ),
        payload: request.payload?.encode(),
        // Falling back to inexact rather than throwing: a reminder that
        // arrives in the next maintenance window is worth far more than no
        // reminder, and the drift is reported instead of hidden.
        androidScheduleMode: exact
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: switch (request.repeat) {
          NoticeRepeat.never => null,
          NoticeRepeat.daily => DateTimeComponents.time,
          NoticeRepeat.weekly => DateTimeComponents.dayOfWeekAndTime,
          NoticeRepeat.monthly => DateTimeComponents.dayOfMonthAndTime,
        },
      );

  @override
  Future<void> showNow({
    required int id,
    required String title,
    required String body,
    required String channelId,
    required String channelName,
  }) async {
    await _plugin.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: notificationDetails(
        channelId: channelId,
        channelName: channelName,
      ),
    );
  }

  @override
  Future<void> cancel(int id) => _plugin.cancel(id: id);

  @override
  Future<void> cancelAll() => _plugin.cancelAll();

  @override
  Future<bool> openSystemSettings() async {
    if (!canOpenSystemSettings) return false;
    try {
      return await system.openAppSettings();
    } catch (_) {
      // A missing plugin or a host that refuses the intent. Reported as "could
      // not open" so the screen falls back to describing the path.
      return false;
    }
  }
}
