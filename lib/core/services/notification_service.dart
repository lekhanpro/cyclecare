import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/reminders/domain/ios_notices.dart';
import '../../features/reminders/domain/reminder.dart';
import '../../features/reminders/domain/reminder_planner.dart';
import '../../features/system/domain/app_look.dart';
import '../../features/tracking/domain/cycle_models.dart';
import '../platform/launch_route_bridge.dart';
import '../platform/launch_routes.dart';
import '../platform/platform_parts.dart';
import 'in_app_notices.dart';
import 'notification_access.dart';
import 'notification_actions.dart';

export '../../features/reminders/domain/reminder.dart';
export '../../features/reminders/domain/reminder_planner.dart'
    show NoticeRepeat, ReminderFacts;

/// What a discreet notification says, whatever it is about: the name under the
/// app's icon, which can be another one, and that there is something.
String get discreetTitle => CurrentLook.value.appName;
const String discreetBody = 'You have a reminder.';

/// A single notice at a chosen moment, such as an appointment.
@immutable
class OneTimeNotice {
  const OneTimeNotice({
    required this.id,
    required this.title,
    required this.body,
    required this.when,
    this.launchKey = 'home',
  });

  /// From [NotificationService.notificationId].
  final int id;
  final String title;
  final String body;
  final DateTime when;

  /// A key of [kLaunchRoutes]: the screen a tap opens.
  final String launchKey;

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'body': body,
    'when': when.toIso8601String(),
    'launch': launchKey,
  };

  static OneTimeNotice? fromJson(Object? json) {
    try {
      final map = json as Map<String, dynamic>;
      return OneTimeNotice(
        id: map['id'] as int,
        title: map['title'] as String,
        body: map['body'] as String,
        when: DateTime.parse(map['when'] as String),
        launchKey: map['launch'] as String,
      );
    } catch (_) {
      return null;
    }
  }
}

/// Local preferences are the desired state; reports describe OS acceptance.
class NotificationService {
  NotificationService({
    FlutterLocalNotificationsPlugin? plugin,
    NotificationGateway? gateway,
    DateTime Function()? clock,
  }) : _gateway =
           gateway ??
           (isWebApp
               ? InAppNotices.instance
               : PluginNotificationGateway(
                   plugin: plugin,
                   onResponse: handleNotificationResponse,
                 )),
       _plugin = plugin,
       _clock = clock ?? DateTime.now;

  final NotificationGateway _gateway;
  final FlutterLocalNotificationsPlugin? _plugin;
  final DateTime Function() _clock;

  static const _remindersKey = 'cyclecare.reminders.v1';
  static const _askedKey = 'cyclecare.notifications.asked.v1';
  static const _stableIdsKey = 'cyclecare.notifications.stable_ids.v1';
  static const _settingsKey = 'cc.reminders.settings.v1';
  static const _oneTimeKey = 'cc.reminders.one_time.v1';

  /// Notification id to the time it fires, 0 for a repeating one. Lets a
  /// reschedule cancel exactly what is no longer wanted.
  static const _scheduledKey = 'cc.reminders.scheduled.v1';

  ReminderScheduleReport lastReport = const ReminderScheduleReport.none();

  Future<void> initialize() => _gateway.initialize();

  Future<NotificationEnvironment> environment() async {
    await initialize();
    final prefs = await SharedPreferences.getInstance();
    final enabled = await _gateway.notificationsEnabled();
    return NotificationEnvironment(
      access: enabled == null
          ? NotificationAccess.unsupported
          : enabled
          ? NotificationAccess.granted
          : prefs.getBool(_askedKey) == true
          ? NotificationAccess.denied
          : NotificationAccess.notRequested,
      exactAlarms: await _gateway.exactAlarmsAllowed() ?? true,
      canOpenSystemSettings: _gateway.canOpenSystemSettings,
    );
  }

  Future<NotificationEnvironment> requestPermission() async {
    await initialize();
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setBool(_askedKey, true)) {
      throw StateError('Could not save notification permission choice.');
    }
    await _gateway.requestNotificationPermission();
    return environment();
  }

  Future<void> requestExactAlarms() async {
    await initialize();
    await _gateway.requestExactAlarms();
  }

  Future<bool> openSystemSettings() => _gateway.openSystemSettings();

  // ── Stored choices ─────────────────────────────────────────────────────────

  /// Every reminder, stored or built in. Built-in reminders a person has never
  /// touched are listed switched off, so they can be found and turned on.
  Future<List<Reminder>> loadReminders({CyclePreferences? preferences}) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_remindersKey);
    if (raw == null) {
      return [
        for (final reminder in builtInReminders)
          reminder.copyWith(
            enabled: switch (reminder.type) {
              ReminderType.periodReminder => preferences?.periodReminderEnabled,
              ReminderType.ovulationReminder =>
                preferences?.ovulationReminderEnabled,
              ReminderType.dailyLogReminder =>
                preferences?.dailyLogReminderEnabled,
              ReminderType.pillReminder => preferences?.pillReminderEnabled,
              _ => null,
            },
          ),
      ];
    }
    final stored = [
      for (final e in jsonDecode(raw) as List<dynamic>)
        Reminder.fromJson(e as Map<String, dynamic>),
    ];
    final types = {for (final r in stored) r.type};
    return [
      ...stored,
      for (final builtIn in builtInReminders)
        if (!types.contains(builtIn.type)) builtIn.copyWith(enabled: false),
    ];
  }

  Future<ReminderScheduleReport> saveReminders(
    List<Reminder> reminders, {
    ReminderFacts facts = const ReminderFacts(),
  }) async {
    for (final reminder in reminders) {
      final problem = reminder.problem;
      if (problem != null) throw ArgumentError(problem);
    }
    await _write(
      _remindersKey,
      jsonEncode([for (final r in reminders) r.toJson()]),
    );
    return reschedule(reminders, facts: facts);
  }

  Future<ReminderSettings> loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_settingsKey);
    if (raw == null) return const ReminderSettings();
    try {
      return ReminderSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const ReminderSettings();
    }
  }

  Future<void> saveSettings(ReminderSettings settings) =>
      _write(_settingsKey, jsonEncode(settings.toJson()));

  Future<List<OneTimeNotice>> _loadOneTime() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      final raw = jsonDecode(prefs.getString(_oneTimeKey) ?? '[]');
      return [
        for (final entry in raw as List<dynamic>)
          if (OneTimeNotice.fromJson(entry) case final notice?)
            if (notice.when.isAfter(_clock())) notice,
      ];
    } catch (_) {
      return const [];
    }
  }

  Future<void> _write(String key, String value) async {
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(key, value)) {
      throw StateError('Could not save reminders. Please try again.');
    }
  }

  // ── Scheduling ─────────────────────────────────────────────────────────────

  Future<ReminderScheduleReport> reschedule(
    List<Reminder> reminders, {
    ReminderFacts facts = const ReminderFacts(),
  }) async {
    final enabled = reminders.where((r) => r.enabled).toList();
    NotificationEnvironment env;
    try {
      env = await environment();
    } catch (_) {
      return lastReport = ReminderScheduleReport(
        environment: const NotificationEnvironment.unknown(),
        requested: enabled.length,
        accepted: 0,
        failures: const [
          ScheduleFailure(
            reminderId: 'system',
            reminderTitle: 'Reminders',
            reason:
                'Reminders are saved, but the phone’s scheduler is not '
                'answering. Try again.',
          ),
        ],
        skipped: const [],
      );
    }

    final stored = await loadSettings();
    // Under another name nothing may say what the app is about.
    final settings = CurrentLook.value.discreet &&
            stored.privacy == ReminderPrivacy.full
        ? stored.copyWith(privacy: ReminderPrivacy.discreet)
        : stored;
    final now = _clock();
    final failures = <ScheduleFailure>[];
    final skipped = <ScheduleSkip>[];
    final wanted = <(Reminder?, List<ScheduleRequest>)>[];

    for (final reminder in enabled) {
      final plan = planReminder(
        reminder,
        facts: facts,
        now: now,
        settings: settings,
      );
      final waiting = env.blocked || env.canRequest
          ? 'Notifications are off for CycleCare on this phone.'
          : plan.waiting;
      if (waiting != null) {
        skipped.add(
          ScheduleSkip(
            reminderId: reminder.id,
            reminderTitle: reminder.name,
            reason: waiting,
          ),
        );
        continue;
      }
      wanted.add((
        reminder,
        [
          for (final (index, notice)
              in (isIphone ? iosNotices(plan.notices, now) : plan.notices)
                  .indexed)
            _request(reminder, notice, index, settings.privacy),
        ],
      ));
    }
    if (!env.blocked && !env.canRequest) {
      // Set again with everything else, so they follow a time zone change.
      for (final notice in await _loadOneTime()) {
        wanted.add((null, [_oneTimeRequest(notice, settings.privacy)]));
      }
    }

    if (isIphone) {
      final fitting = iosFitting(
        [for (final (_, requests) in wanted) ...requests],
        repeats: (r) => r.repeat != NoticeRepeat.never,
        when: (r) => r.when,
      );
      for (final (_, requests) in wanted) {
        // The next one of each always goes in: it is what the page promises.
        final first = requests.first;
        requests.removeWhere((r) => r != first && !fitting.contains(r));
      }
    }

    final scheduled = await _cancelStale(
      keep: {
        for (final (_, requests) in wanted)
          for (final request in requests) request.id,
      },
      reminders: reminders,
      now: now,
      failures: failures,
    );

    var accepted = 0;
    final next = <String, DateTime>{};
    for (final (reminder, requests) in wanted) {
      try {
        for (final request in requests) {
          // Recorded first: a refused id may still have an older alarm.
          scheduled[request.id] = request.repeat == NoticeRepeat.never
              ? request.when.millisecondsSinceEpoch
              : 0;
          // Scheduling an id again replaces its alarm and leaves a notice the
          // person has not read yet on screen. Cancelling first would not.
          await _gateway.schedule(request, exact: env.exactAlarms);
        }
        if (reminder != null) {
          accepted++;
          next[reminder.id] = requests.first.when;
        }
      } catch (_) {
        failures.add(
          ScheduleFailure(
            reminderId: reminder?.id ?? 'one-time',
            reminderTitle: reminder?.name ?? 'A dated reminder',
            reason: 'Your phone did not accept this reminder. Try again.',
          ),
        );
      }
    }
    await _write(
      _scheduledKey,
      jsonEncode({for (final e in scheduled.entries) '${e.key}': e.value}),
    );
    return lastReport = ReminderScheduleReport(
      environment: env,
      requested: enabled.length,
      accepted: accepted,
      failures: failures,
      skipped: skipped,
      next: next,
    );
  }

  /// Cancels what is scheduled but no longer wanted, and returns the rest.
  Future<Map<int, int>> _cancelStale({
    required Set<int> keep,
    required List<Reminder> reminders,
    required DateTime now,
    required List<ScheduleFailure> failures,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    var scheduled = <int, int>{};
    final raw = prefs.getString(_scheduledKey);
    if (raw == null) {
      // Alarms from versions that kept no record.
      scheduled = {for (final r in reminders) notificationId(r.id): 0};
    } else {
      try {
        scheduled = (jsonDecode(raw) as Map<String, dynamic>).map(
          (id, when) => MapEntry(int.parse(id), when as int),
        );
      } catch (_) {
        scheduled = {for (final r in reminders) notificationId(r.id): 0};
      }
    }

    Future<bool> cancel(int id) async {
      try {
        await _gateway.cancel(id);
        return true;
      } catch (_) {
        failures.add(
          const ScheduleFailure(
            reminderId: 'system',
            reminderTitle: 'Reminders',
            reason: 'An old reminder could not be cancelled. Try again.',
          ),
        );
        return false;
      }
    }

    // Retire alarms created by the former hashCode-based scheduler once.
    if (prefs.getBool(_stableIdsKey) != true) {
      var clean = true;
      for (final reminder in reminders) {
        clean = await cancel(reminder.id.hashCode) && clean;
      }
      if (clean) await prefs.setBool(_stableIdsKey, true);
    }

    final remaining = <int, int>{};
    for (final MapEntry(key: id, value: firesAt) in scheduled.entries) {
      if (keep.contains(id)) continue;
      // Already delivered: cancelling would only wipe it off the screen.
      if (firesAt != 0 && firesAt <= now.millisecondsSinceEpoch) continue;
      if (await cancel(id)) {
        await cancel(snoozeIdFor(id));
      } else {
        remaining[id] = firesAt;
      }
    }
    return remaining;
  }

  static ScheduleRequest _request(
    Reminder reminder,
    PlannedNotice notice,
    int index,
    ReminderPrivacy privacy,
  ) {
    final plain = privacy == ReminderPrivacy.full || reminder.hasOwnWords;
    final channel = _channel(reminder.type);
    final title = plain ? notice.title : discreetTitle;
    final body = plain ? notice.body : discreetBody;
    final doneLabel = !reminder.type.isDose
        ? null
        : plain &&
              (reminder.type == ReminderType.pillReminder ||
                  reminder.type == ReminderType.medicationReminder)
        ? 'Taken'
        : 'Done';
    return ScheduleRequest(
      id: notificationId(index == 0 ? reminder.id : '${reminder.id}#$index'),
      title: title,
      body: body,
      when: notice.when,
      channelId: channel.id,
      channelName: channel.name,
      channelDescription: channel.description,
      repeat: notice.repeat,
      privacy: privacy,
      doneLabel: doneLabel,
      payload: NotificationPayload(
        reminderId: reminder.id,
        launchUri: launchUriForType(reminder.type),
        channelId: channel.id,
        channelName: channel.name,
        title: title,
        body: body,
        privacy: privacy,
        doneLabel: doneLabel,
      ),
    );
  }

  static ScheduleRequest _oneTimeRequest(
    OneTimeNotice notice,
    ReminderPrivacy privacy,
  ) {
    // The words are kept as they were given and decided here, so a notice set
    // before the look changed follows it, there and back.
    final hidden = CurrentLook.value.discreet;
    return ScheduleRequest(
      id: notice.id,
      title: hidden ? discreetTitle : notice.title,
      body: hidden ? discreetBody : notice.body,
      when: notice.when,
      channelId: 'cyclecare_appointments',
      channelName: 'Appointments',
      channelDescription: 'Dates you asked to be reminded about',
      privacy: hidden && privacy == ReminderPrivacy.full
          ? ReminderPrivacy.discreet
          : privacy,
      payload: NotificationPayload(
        reminderId: 'one-time',
        launchUri: launchUriFor(notice.launchKey),
      ),
    );
  }

  /// Sets one notice at [scheduledDate]. [title] and [body] are shown as they
  /// are, so the caller keeps them fit for a lock screen; under another name
  /// the notice says only that name. Quiet hours do not apply. Setting the same
  /// [id] again replaces it.
  Future<void> scheduleOneTimeNotification({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledDate,
    String launchKey = 'home',
  }) async {
    final notice = OneTimeNotice(
      id: id,
      title: title,
      body: body,
      when: scheduledDate,
      launchKey: launchKey,
    );
    final env = await environment();
    final settings = await loadSettings();
    await _gateway.schedule(
      _oneTimeRequest(notice, settings.privacy),
      exact: env.exactAlarms,
    );
    await _saveOneTime([
      for (final other in await _loadOneTime())
        if (other.id != id) other,
      notice,
    ]);
  }

  /// Cancels a one-time notice, or the next notice of a reminder.
  Future<void> cancelReminder(String id) async {
    final notification = notificationId(id);
    await _gateway.cancel(notification);
    await _saveOneTime([
      for (final other in await _loadOneTime())
        if (other.id != notification) other,
    ]);
  }

  Future<void> _saveOneTime(List<OneTimeNotice> notices) =>
      _write(_oneTimeKey, jsonEncode([for (final n in notices) n.toJson()]));

  /// Clears every alarm and visible notification. Used when erasing the app.
  Future<void> cancelAll() async {
    await initialize();
    await _gateway.cancelAll();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_scheduledKey);
    await prefs.remove(_oneTimeKey);
  }

  /// Stable positive 31-bit FNV-1a ID, independent of Dart runtime hash seeds.
  static int notificationId(String id) {
    var hash = 0x811c9dc5;
    for (final byte in utf8.encode('cyclecare.reminder.$id')) {
      hash = ((hash ^ byte) * 0x01000193) & 0xffffffff;
    }
    return hash & 0x7fffffff;
  }

  // ── Notification taps ──────────────────────────────────────────────────────
  //
  // A tapped reminder opens the screen it is about. The payload names one of
  // the allow-listed `cyclecare://` launch links; alarms set by older versions
  // carry none, so theirs is recovered from the notification id. Either way
  // the result goes through [LaunchRouteBridge], which waits for unlock and
  // onboarding.

  /// The launch URI a reminder of [type] opens.
  static String launchUriForType(ReminderType type) => launchUriFor(
    switch (type) {
      ReminderType.latePeriodReminder => 'period-start',
      ReminderType.periodEndReminder => 'calendar',
      ReminderType.dailyLogReminder ||
      ReminderType.temperatureReminder ||
      ReminderType.ovulationTestReminder ||
      ReminderType.waterReminder => 'log',
      ReminderType.pillReminder ||
      ReminderType.patchReminder ||
      ReminderType.ringReminder ||
      ReminderType.injectionReminder => 'birth-control',
      ReminderType.breastCheckReminder => 'breast-check',
      ReminderType.medicationReminder ||
      ReminderType.customReminder => 'reminders',
      _ => 'home',
    },
  );

  /// The launch URI for a tapped notification, or null to just open the app.
  Future<String?> launchUriForNotification({int? id, String? payload}) async {
    final link = NotificationPayload.decode(payload)?.launchUri ?? payload;
    if (parseLaunchRouteString(link) != null) return link!.trim();
    if (id == null) return null;
    try {
      for (final reminder in await loadReminders()) {
        if (notificationId(reminder.id) == id) {
          return launchUriForType(reminder.type);
        }
      }
    } catch (_) {
      // Unreadable reminders: open the app where it was.
    }
    return null;
  }

  /// The route of the notification that launched the app, if one did.
  Future<String?> launchUriFromAppLaunch() async {
    if (isWebApp) return null;
    try {
      final details = await (_plugin ?? FlutterLocalNotificationsPlugin())
          .getNotificationAppLaunchDetails();
      final response = details?.notificationResponse;
      if (details?.didNotificationLaunchApp != true || response == null) {
        return null;
      }
      return launchUriForNotification(
        id: response.id,
        payload: response.payload,
      );
    } catch (_) {
      // No plugin (tests) or a platform without launch details.
      return null;
    }
  }

  /// Tap handler registered with the plugin.
  static void handleNotificationResponse(NotificationResponse response) {
    unawaited(
      NotificationService()
          .launchUriForNotification(
            id: response.id,
            payload: response.payload,
          )
          .then(LaunchRouteBridge.instance.offerUri),
    );
  }

  Future<TestNotificationReport> sendTest() async {
    final env = await environment();
    if (env.blocked || env.canRequest) {
      return TestNotificationReport(
        handedToSystem: false,
        environment: env,
        failureReason: 'Allow notifications first, then send another test.',
      );
    }
    try {
      await _gateway.showNow(
        id: 2147483646,
        title: discreetTitle,
        body: 'Test reminder. Yours will arrive like this.',
        channelId: 'cyclecare_test',
        channelName: 'Test',
      );
      return TestNotificationReport(handedToSystem: true, environment: env);
    } catch (_) {
      return TestNotificationReport(
        handedToSystem: false,
        environment: env,
        failureReason: 'Your phone did not accept the test. Try again.',
      );
    }
  }

  /// Channels are listed in the phone's own settings, where someone else may
  /// look, so their names stay plain. Ids from earlier versions are kept:
  /// changing one would reset choices made there.
  static ({String id, String name, String description}) _channel(
    ReminderType type,
  ) => switch (type) {
    ReminderType.periodReminder ||
    ReminderType.latePeriodReminder ||
    ReminderType.periodEndReminder ||
    ReminderType.pmsReminder => (
      id: 'cyclecare_periodReminder',
      name: 'Dates',
      description: 'Upcoming dates',
    ),
    ReminderType.ovulationReminder => (
      id: 'cyclecare_ovulationReminder',
      name: 'Estimated days',
      description: 'Estimated days',
    ),
    ReminderType.fertileWindowReminder ||
    ReminderType.ovulationTestReminder => (
      id: 'cyclecare_fertileWindowReminder',
      name: 'Estimated windows',
      description: 'Estimated windows and tests',
    ),
    ReminderType.dailyLogReminder ||
    ReminderType.temperatureReminder ||
    ReminderType.waterReminder ||
    ReminderType.breastCheckReminder => (
      id: 'cyclecare_dailyLogReminder',
      name: 'Daily care',
      description: 'Check-ins and habits',
    ),
    ReminderType.pillReminder ||
    ReminderType.patchReminder ||
    ReminderType.ringReminder ||
    ReminderType.injectionReminder ||
    ReminderType.medicationReminder => (
      id: 'cyclecare_pillReminder',
      name: 'Medicine',
      description: 'Doses and changes',
    ),
    ReminderType.customReminder => (
      id: 'cyclecare_customReminder',
      name: 'Your own reminders',
      description: 'Reminders you created',
    ),
  };
}
