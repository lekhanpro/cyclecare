import 'dart:io';

import 'package:cyclecare/core/services/notification_actions.dart';
import 'package:cyclecare/core/services/notification_service.dart';
import 'package:cyclecare/features/birth_control/application/birth_control_controller.dart';
import 'package:cyclecare/features/reminders/application/reminders_controller.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'reminder_scheduling_test.dart' show FakeNotificationGateway;

NotificationResponse tap(String action, NotificationPayload payload, {int id = 7}) =>
    NotificationResponse(
      id: id,
      actionId: action,
      payload: payload.encode(),
      notificationResponseType:
          NotificationResponseType.selectedNotificationAction,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory root;
  late ReminderInbox inbox;

  const payload = NotificationPayload(
    reminderId: 'pill_reminder_default',
    launchUri: 'cyclecare://birth-control',
    channelId: 'c',
    channelName: 'Medicine',
    title: 'CycleCare',
    body: 'You have a reminder.',
    doneLabel: 'Done',
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    root = await Directory.systemTemp.createTemp('cyclecare_inbox');
    inbox = ReminderInbox(root: () async => root);
  });
  tearDown(() => root.delete(recursive: true));

  test('Done is noted without the app, then filed once', () async {
    await runNotificationAction(
      tap(doneActionId, payload),
      inbox: inbox,
      snooze: (_, __, ___) async => fail('not a snooze'),
      now: DateTime(2026, 11, 2, 21, 5),
    );
    final seen = <ReminderDone>[];
    await inbox.drain((done) async => seen.add(done));
    expect(seen.single.reminderId, 'pill_reminder_default');
    expect(seen.single.at, DateTime(2026, 11, 2, 21, 5));
    await inbox.drain((done) async => fail('filed twice'));
  });

  test('the note on disk says nothing about health', () async {
    await inbox.add(ReminderDone('pill_reminder_default', DateTime(2026)));
    final file = Directory('${root.path}/${ReminderInbox.folderName}')
        .listSync()
        .whereType<File>()
        .single;
    expect(file.readAsStringSync(), isNot(contains('take')));
  });

  test('a note that could not be filed is kept', () async {
    await inbox.add(ReminderDone('a', DateTime(2026)));
    await expectLater(
      inbox.drain((_) async => throw StateError('disk full')),
      throwsStateError,
    );
    final seen = <ReminderDone>[];
    await inbox.drain((done) async => seen.add(done));
    expect(seen, hasLength(1));
  });

  test('Snooze posts a copy and never replaces the daily alarm', () async {
    final posted = <(int, NotificationPayload, DateTime)>[];
    Future<void> snooze(int id, NotificationPayload p, DateTime when) async =>
        posted.add((id, p, when));
    final now = DateTime(2026, 11, 2, 21);
    await runNotificationAction(
      tap(snoozeActionId, payload),
      inbox: inbox,
      snooze: snooze,
      now: now,
    );
    expect(posted.single.$1, isNot(7));
    expect(posted.single.$3, now.add(snoozeFor));
    expect(posted.single.$2.body, 'You have a reminder.');

    // Snoozing the copy again must not land on the original id either.
    await runNotificationAction(
      tap(snoozeActionId, posted.first.$2, id: posted.first.$1),
      inbox: inbox,
      snooze: snooze,
      now: now,
    );
    expect(posted.last.$1, posted.first.$1);
  });

  test('foreign payloads are ignored', () async {
    for (final raw in [null, '', 'cyclecare://home', '{"x":1}', '{broken']) {
      expect(NotificationPayload.decode(raw), isNull);
    }
  });

  group('filing', () {
    late ProviderContainer container;
    late NotificationService service;

    setUp(() {
      service = NotificationService(gateway: FakeNotificationGateway());
      container = ProviderContainer(
        overrides: [
          notificationServiceProvider.overrideWithValue(service),
          reminderInboxProvider.overrideWithValue(inbox),
        ],
      );
    });
    tearDown(() => container.dispose());

    test('a pill is recorded in the pill log, keeping earlier days', () async {
      SharedPreferences.setMockInitialValues({
        'cyclecare.birth_control.checkins.v1': '{"2026-01-01":true}',
      });
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final due = DateTime(today.year, today.month, today.day - 1, 21);
      await inbox.add(
        ReminderDone(
          'pill_reminder_default',
          due.add(const Duration(minutes: 5)),
        ),
      );
      await container.read(remindersControllerProvider.future);
      await container.read(remindersControllerProvider.notifier).fileDoneTaps();
      final log = container.read(birthControlCheckInsProvider);
      expect(log[bcDateKey(due)], isTrue);
      final stored = (await SharedPreferences.getInstance()).getString(
        'cyclecare.birth_control.checkins.v1',
      )!;
      expect(stored, contains(bcDateKey(due)));
      expect(stored, contains('2026-01-01'));
    });

    test('a dose ticked off after midnight counts for the day it was due', () async {
      await container.read(remindersControllerProvider.future);
      await container
          .read(remindersControllerProvider.notifier)
          .markDone(
            ReminderDone('pill_reminder_default', DateTime(2026, 11, 3, 0, 10)),
          );
      expect(
        container.read(birthControlCheckInsProvider).keys,
        contains('2026-11-02'),
      );
    });

    test('an injection marked done sets the next due date', () async {
      final injection = builtInReminders.firstWhere(
        (r) => r.type == ReminderType.injectionReminder,
      );
      await service.saveReminders([
        injection.copyWith(enabled: true, startDate: DateTime(2026, 8, 1)),
      ]);
      await container.read(remindersControllerProvider.future);
      await container
          .read(remindersControllerProvider.notifier)
          .markDone(ReminderDone(injection.id, DateTime(2026, 10, 31, 12)));
      final after = (await service.loadReminders()).firstWhere(
        (r) => r.id == injection.id,
      );
      expect(after.startDate, DateTime(2026, 10, 31));
      expect(
        (await container.read(reminderHistoryProvider.future))[injection.id],
        [DateTime(2026, 10, 31)],
      );
    });
  });
}
