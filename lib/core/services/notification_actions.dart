import 'dart:convert';
import 'dart:io';
import 'dart:ui' show DartPluginRegistrant;

import 'package:flutter/foundation.dart' show immutable, visibleForTesting;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:path_provider/path_provider.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../features/reminders/domain/reminder.dart' show ReminderPrivacy;
import '../../features/system/domain/app_look.dart' show CurrentLook;

// ─────────────────────────────────────────────────────────────────────────────
// Taken and Snooze, without opening the app
//
// Android runs a notification button in its own Dart isolate while the app may
// be closed or locked. That isolate must not touch the health store: it is
// encrypted and cached by the running app, and two writers would lose data.
// So "Taken" leaves a small note in a private folder, one file per tap, and
// the app files it the next time it runs. "Snooze" only asks the system for
// one more notification.
//
// The notes and payloads carry a reminder id and a time. No name, dose, method
// or cycle detail is ever written outside the encrypted store by this file.
// ─────────────────────────────────────────────────────────────────────────────

/// Drawn white on transparent, as Android requires for the status bar.
/// Follows the app's own icon.
String get notificationIcon => CurrentLook.value.statusIcon;

const String doneActionId = 'done';
const String snoozeActionId = 'snooze';
const Duration snoozeFor = Duration(minutes: 15);

/// What travels with a scheduled notification.
@immutable
class NotificationPayload {
  const NotificationPayload({
    required this.reminderId,
    required this.launchUri,
    this.channelId = '',
    this.channelName = '',
    this.title = '',
    this.body = '',
    this.privacy = ReminderPrivacy.discreet,
    this.doneLabel,
    this.snoozed = false,
  });

  final String reminderId;

  /// The allow-listed `cyclecare://` link a tap opens.
  final String launchUri;

  /// Enough to post the same notification again after a snooze. [title] and
  /// [body] are the words already shown, so already discreet when they must be.
  final String channelId;
  final String channelName;
  final String title;
  final String body;
  final ReminderPrivacy privacy;
  final String? doneLabel;

  /// Set on the copy a snooze posts, which can itself be snoozed again.
  final bool snoozed;

  NotificationPayload get asSnoozed => NotificationPayload(
    reminderId: reminderId,
    launchUri: launchUri,
    channelId: channelId,
    channelName: channelName,
    title: title,
    body: body,
    privacy: privacy,
    doneLabel: doneLabel,
    snoozed: true,
  );

  String encode() => jsonEncode({
    'r': reminderId,
    'u': launchUri,
    if (doneLabel != null) ...{
      'c': channelId,
      'n': channelName,
      't': title,
      'b': body,
      'p': privacy.name,
      'd': doneLabel,
    },
    if (snoozed) 's': true,
  });

  /// Null for anything CycleCare did not write.
  static NotificationPayload? decode(String? raw) {
    if (raw == null || !raw.startsWith('{')) return null;
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      return NotificationPayload(
        reminderId: json['r'] as String,
        launchUri: json['u'] as String,
        channelId: json['c'] as String? ?? '',
        channelName: json['n'] as String? ?? '',
        title: json['t'] as String? ?? '',
        body: json['b'] as String? ?? '',
        privacy:
            ReminderPrivacy.values
                .where((p) => p.name == json['p'])
                .firstOrNull ??
            ReminderPrivacy.discreet,
        doneLabel: json['d'] as String?,
        snoozed: json['s'] == true,
      );
    } catch (_) {
      return null;
    }
  }
}

/// Id of the snoozed copy of notification [id], apart from the original so a
/// snooze can never replace a repeating alarm.
int snoozeIdFor(int id) => (id ^ 0x2a5a5a5a) & 0x7fffffff;

final String _snoozeLabel = 'Snooze ${snoozeFor.inMinutes} min';

/// The iOS set of buttons whose first one says [doneLabel].
String iosCategory(String doneLabel) =>
    'cyclecare_${doneLabel.toLowerCase()}';

InitializationSettings notificationSettings(String icon) =>
    InitializationSettings(
      android: AndroidInitializationSettings(icon),
      // Every request flag is false on purpose. When true, iOS asks at start
      // and spends its only prompt before anyone has seen a reminder.
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
        // iOS wants the buttons named in advance, one set for each label.
        notificationCategories: [
          for (final label in const ['Taken', 'Done'])
            DarwinNotificationCategory(
              iosCategory(label),
              actions: [
                DarwinNotificationAction.plain(doneActionId, label),
                DarwinNotificationAction.plain(snoozeActionId, _snoozeLabel),
              ],
            ),
        ],
      ),
    );

NotificationDetails notificationDetails({
  required String channelId,
  required String channelName,
  String? channelDescription,
  ReminderPrivacy privacy = ReminderPrivacy.discreet,
  String? doneLabel,
}) => NotificationDetails(
  android: AndroidNotificationDetails(
    channelId,
    channelName,
    channelDescription: channelDescription,
    importance: Importance.high,
    priority: Priority.high,
    category: AndroidNotificationCategory.reminder,
    visibility: switch (privacy) {
      ReminderPrivacy.discreet => NotificationVisibility.private,
      ReminderPrivacy.hidden => NotificationVisibility.secret,
      ReminderPrivacy.full => NotificationVisibility.public,
    },
    actions: doneLabel == null
        ? null
        : [
            AndroidNotificationAction(doneActionId, doneLabel),
            AndroidNotificationAction(snoozeActionId, _snoozeLabel),
          ],
  ),
  iOS: DarwinNotificationDetails(
    categoryIdentifier: doneLabel == null ? null : iosCategory(doneLabel),
  ),
);

/// A "done" tap that the app has not filed yet.
@immutable
class ReminderDone {
  const ReminderDone(this.reminderId, this.at);
  final String reminderId;
  final DateTime at;
}

/// One file per tap, so the background isolate and the app never edit the
/// same bytes.
class ReminderInbox {
  ReminderInbox({Future<Directory> Function()? root})
    : _root = root ?? getApplicationSupportDirectory;

  static const String folderName = 'reminder_inbox';
  final Future<Directory> Function() _root;

  Future<Directory> _folder() async =>
      Directory('${(await _root()).path}/$folderName');

  Future<void> add(ReminderDone done) async {
    final folder = await _folder();
    await folder.create(recursive: true);
    final name = '${folder.path}/${DateTime.now().microsecondsSinceEpoch}';
    // Renamed into place, so a half-written note is never read.
    final draft = File('$name.tmp');
    await draft.writeAsString(
      jsonEncode({
        'id': done.reminderId,
        'at': done.at.toIso8601String(),
      }),
      flush: true,
    );
    await draft.rename('$name.json');
  }

  /// Hands every waiting tap to [file] in order. A note is deleted only after
  /// it was filed, so a failure keeps it for the next start.
  Future<void> drain(Future<void> Function(ReminderDone done) file) async {
    final folder = await _folder();
    if (!folder.existsSync()) return;
    final notes = [
      await for (final entry in folder.list())
        if (entry is File && entry.path.endsWith('.json')) entry,
    ]..sort((a, b) => a.path.compareTo(b.path));
    for (final note in notes) {
      ReminderDone? done;
      try {
        final json =
            jsonDecode(await note.readAsString()) as Map<String, dynamic>;
        done = ReminderDone(
          json['id'] as String,
          DateTime.parse(json['at'] as String),
        );
      } catch (_) {
        // Unreadable, so there is nothing to file.
      }
      if (done != null) await file(done);
      await note.delete();
    }
  }
}

/// Runs in a background isolate when a notification button is tapped.
@pragma('vm:entry-point')
Future<void> handleNotificationAction(NotificationResponse response) async {
  DartPluginRegistrant.ensureInitialized();
  await runNotificationAction(
    response,
    inbox: ReminderInbox(),
    snooze: _postAgain,
    now: DateTime.now(),
  );
}

typedef SnoozeNotification =
    Future<void> Function(int id, NotificationPayload payload, DateTime when);

@visibleForTesting
Future<void> runNotificationAction(
  NotificationResponse response, {
  required ReminderInbox inbox,
  required SnoozeNotification snooze,
  required DateTime now,
}) async {
  final payload = NotificationPayload.decode(response.payload);
  final id = response.id;
  if (payload == null || id == null) return;
  switch (response.actionId) {
    case doneActionId:
      await inbox.add(ReminderDone(payload.reminderId, now));
    case snoozeActionId:
      await snooze(
        payload.snoozed ? id : snoozeIdFor(id),
        payload.asSnoozed,
        now.add(snoozeFor),
      );
  }
}

Future<void> _postAgain(
  int id,
  NotificationPayload payload,
  DateTime when,
) async {
  final plugin = FlutterLocalNotificationsPlugin();
  final exact =
      await plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.canScheduleExactNotifications() ??
      false;
  await plugin.zonedSchedule(
    id: id,
    title: payload.title,
    body: payload.body,
    // An instant, not a wall-clock time, so no time zone is needed here.
    scheduledDate: tz.TZDateTime.from(when, tz.UTC),
    notificationDetails: notificationDetails(
      channelId: payload.channelId,
      channelName: payload.channelName,
      privacy: payload.privacy,
      doneLabel: payload.doneLabel,
    ),
    payload: payload.encode(),
    androidScheduleMode: exact
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle,
  );
}
