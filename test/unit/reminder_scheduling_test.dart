import 'package:cyclecare/core/services/notification_access.dart';
import 'package:cyclecare/core/services/notification_actions.dart';
import 'package:cyclecare/core/services/notification_service.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/cycle_prediction_service.dart';
import 'package:cyclecare/features/tracking/domain/life_stage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cyclecare/features/reminders/application/reminders_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeNotificationGateway implements NotificationGateway {
  bool enabled = true;
  bool exact = true;
  bool rejectSchedule = false;
  bool rejectTest = false;
  int permissionRequests = 0;
  int testRequests = 0;
  final scheduled = <ScheduleRequest>[];
  final cancelled = <int>[];
  final exactModes = <bool>[];
  @override
  bool get canOpenSystemSettings => true;
  @override
  Future<void> initialize() async {}
  @override
  Future<bool?> notificationsEnabled() async => enabled;
  @override
  Future<bool?> exactAlarmsAllowed() async => exact;
  @override
  Future<bool?> requestNotificationPermission() async {
    permissionRequests++;
    if (grantOnRequest) enabled = true;
    return enabled;
  }

  @override
  Future<bool> openSystemSettings() async => true;
  @override
  Future<void> cancel(int id) async {
    cancelled.add(id);
  }

  int exactRequests = 0;
  int clears = 0;
  bool grantOnRequest = false;

  @override
  Future<void> cancelAll() async => clears++;

  @override
  Future<bool?> requestExactAlarms() async {
    exactRequests++;
    return exact;
  }

  @override
  Future<void> schedule(ScheduleRequest request, {required bool exact}) async {
    if (rejectSchedule) throw StateError('scheduler refused');
    scheduled.add(request);
    exactModes.add(exact);
  }

  @override
  Future<void> showNow({
    required int id,
    required String title,
    required String body,
    required String channelId,
    required String channelName,
  }) async {
    if (rejectTest) throw StateError('posting refused');
    testRequests++;
  }
}

const daily = Reminder(
  id: 'daily',
  type: ReminderType.dailyLogReminder,
  title: 'Daily',
  body: 'Check in',
  hour: 20,
  minute: 15,
);
const period = Reminder(
  id: 'period',
  type: ReminderType.periodReminder,
  title: 'Period',
  body: 'Estimated period',
  hour: 8,
  minute: 30,
  daysBefore: 3,
);

final pregnancyPolicy = resolveEstimatePolicy(
  goal: TrackingGoal.pregnancy,
  pregnancyActive: true,
  postpartum: false,
  hormonalContraception: false,
  predictPeriods: true,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final now = DateTime(2026, 11, 2, 10);
  late FakeNotificationGateway gateway;
  late NotificationService service;
  late CyclePrediction prediction;

  Future<Reminder> saved(String id) async =>
      (await service.loadReminders()).firstWhere((r) => r.id == id);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    gateway = FakeNotificationGateway();
    service = NotificationService(gateway: gateway, clock: () => now);
    prediction = const CyclePredictionService().buildPrediction(
      periods: [CycleEvent(id: 'p', startDate: DateTime(2026, 10, 20))],
      preferences: const CyclePreferences(),
      referenceDate: now,
    )!;
  });

  test(
    'cycle dates use their own anchor and notice, without daily repetition',
    () async {
      final reminders = [
        period,
        period.copyWith(
          id: 'ovulation',
          type: ReminderType.ovulationReminder,
          daysBefore: 2,
        ),
        period.copyWith(
          id: 'fertile',
          type: ReminderType.fertileWindowReminder,
          daysBefore: 1,
        ),
      ];
      final earlier = NotificationService(
        gateway: gateway,
        clock: () => DateTime(2026, 10, 21),
      );
      final report = await earlier.saveReminders(
        reminders,
        facts: ReminderFacts(prediction: prediction),
      );
      expect(report.accepted, 3);
      expect(gateway.scheduled.every((r) => !r.repeatDaily), isTrue);
      final anchors = [
        prediction.nextPeriodStart,
        prediction.ovulationDate,
        prediction.fertileWindowStart,
      ];
      for (var i = 0; i < reminders.length; i++) {
        final anchor = anchors[i];
        // The first of several: later cycles are scheduled too.
        expect(
          gateway.scheduled
              .firstWhere(
                (r) =>
                    r.id == NotificationService.notificationId(reminders[i].id),
              )
              .when,
          DateTime(
            anchor.year,
            anchor.month,
            anchor.day - reminders[i].daysBefore!,
            8,
            30,
          ),
        );
      }
    },
  );

  test(
    'daily clock reminders repeat; elapsed clock rolls to tomorrow',
    () async {
      await service.saveReminders([
        daily,
        daily.copyWith(id: 'morning', hour: 8),
      ]);
      expect(gateway.scheduled[0].when, DateTime(2026, 11, 2, 20, 15));
      expect(gateway.scheduled[1].when, DateTime(2026, 11, 3, 8, 15));
      expect(gateway.scheduled.every((r) => r.repeatDaily), isTrue);
    },
  );

  test(
    'missing history and elapsed cycle notice are skipped instead of repeating daily',
    () async {
      expect((await service.saveReminders([period])).skipped, hasLength(1));
      final lateService = NotificationService(
        gateway: gateway,
        clock: () => DateTime(2027, 3, 1),
      );
      expect(
        (await lateService.saveReminders([
          period,
        ], facts: ReminderFacts(prediction: prediction))).skipped,
        hasLength(1),
      );
      expect(gateway.scheduled, isEmpty);
    },
  );

  test(
    'permission is contextual and denied state is distinct from not requested',
    () async {
      gateway.enabled = false;
      await service.initialize();
      expect(gateway.permissionRequests, 0);
      expect(
        (await service.environment()).access,
        NotificationAccess.notRequested,
      );
      await service.requestPermission();
      expect(gateway.permissionRequests, 1);
      expect((await service.environment()).access, NotificationAccess.denied);
      final report = await service.saveReminders([daily]);
      expect(report.accepted, 0);
      expect(report.skipped, hasLength(1));
      expect(gateway.scheduled, isEmpty);
      expect((await saved('daily')).enabled, isTrue);
    },
  );

  test(
    'no exact alarm permission uses approximate scheduling and reports it',
    () async {
      gateway.exact = false;
      final report = await service.saveReminders([daily]);
      expect(report.accepted, 1);
      expect(report.approximate, isTrue);
      expect(gateway.exactModes, [false]);
    },
  );

  test(
    'scheduler failure preserves saved choices and supports retry',
    () async {
      gateway.rejectSchedule = true;
      final report = await service.saveReminders([daily]);
      expect(report.accepted, 0);
      expect(report.failures, hasLength(1));
      expect((await saved('daily')).enabled, isTrue);
      gateway.rejectSchedule = false;
      expect(
        (await service.reschedule(await service.loadReminders())).accepted,
        1,
      );
    },
  );

  test(
    'deleting cancels previous owned IDs and preserves unrelated notifications',
    () async {
      await service.saveReminders([daily]);
      gateway.cancelled.clear();
      await service.saveReminders([]);
      final id = NotificationService.notificationId('daily');
      // The alarm and the copy a snooze may have left, and nothing else.
      expect(gateway.cancelled, [id, snoozeIdFor(id)]);
    },
  );

  test('IDs are positive and remain the same across service instances', () {
    expect(NotificationService.notificationId('daily'), 47788555);
    expect(
      NotificationService.notificationId('daily'),
      inInclusiveRange(0, 0x7fffffff),
    );
    expect(
      NotificationService.notificationId('daily'),
      NotificationService.notificationId('daily'),
    );
    expect(
      NotificationService.notificationId('daily'),
      isNot(NotificationService.notificationId('pill')),
    );
  });

  test(
    'test reports system acceptance or denial without claiming delivery',
    () async {
      expect((await service.sendTest()).handedToSystem, isTrue);
      expect(gateway.testRequests, 1);
      gateway.rejectTest = true;
      expect((await service.sendTest()).failureReason, isNotNull);
      gateway.enabled = false;
      await service.requestPermission();
      expect((await service.sendTest()).handedToSystem, isFalse);
    },
  );

  test('first sync retires legacy reminder alarms once', () async {
    await service.reschedule([daily]);
    expect(gateway.cancelled, contains('daily'.hashCode));
    gateway.cancelled.clear();
    await service.reschedule([daily]);
    expect(gateway.cancelled, isEmpty);
  });

  test('opening the app does not wipe a reminder that was not read yet', () async {
    await service.reschedule([daily]);
    gateway.cancelled.clear();
    // Android removes the visible notification when its id is cancelled.
    await service.reschedule([daily]);
    expect(
      gateway.cancelled,
      isNot(contains(NotificationService.notificationId('daily'))),
    );
    expect(gateway.scheduled, hasLength(2), reason: 'the alarm is renewed');
  });

  test('a notice already delivered is left on screen when it is replaced', () async {
    final facts = ReminderFacts(prediction: prediction);
    var clock = DateTime(2026, 11, 2, 10);
    final moving = NotificationService(gateway: gateway, clock: () => clock);
    await moving.reschedule([period], facts: facts);
    gateway.cancelled.clear();
    clock = DateTime(2027, 3, 1);
    await moving.reschedule([period], facts: facts);
    expect(gateway.cancelled, isEmpty);
  });

  test('alarms from a version that kept no record are cancelled when paused', () async {
    await service.reschedule(
      [period],
      facts: ReminderFacts(
        prediction: prediction,
        policy: pregnancyPolicy,
      ),
    );
    expect(
      gateway.cancelled,
      contains(NotificationService.notificationId('period')),
    );
    expect(gateway.scheduled, isEmpty);
  });

  test('invalid times are rejected before replacing saved reminders', () async {
    await service.saveReminders([daily]);
    await expectLater(
      service.saveReminders([daily.copyWith(hour: 25)]),
      throwsArgumentError,
    );
    expect((await saved('daily')).hour, 20);
  });

  test('rapid concurrent edits preserve both changes', () async {
    await service.saveReminders([daily.copyWith(enabled: false)]);
    final container = ProviderContainer(
      overrides: [notificationServiceProvider.overrideWithValue(service)],
    );
    addTearDown(container.dispose);
    await container.read(remindersControllerProvider.future);
    final controller = container.read(remindersControllerProvider.notifier);
    await Future.wait([
      controller.setEnabled('daily', true),
      controller.setTime('daily', 6, 45),
    ]);
    final after = await saved('daily');
    expect(after.enabled, isTrue);
    expect(after.hour, 6);
    expect(after.minute, 45);
  });

  test('first-run defaults honor onboarding reminder choices', () async {
    final reminders = await service.loadReminders(
      preferences: const CyclePreferences(
        periodReminderEnabled: false,
        dailyLogReminderEnabled: true,
      ),
    );
    expect(
      reminders
          .firstWhere((r) => r.type == ReminderType.periodReminder)
          .enabled,
      isFalse,
    );
    expect(
      reminders
          .firstWhere((r) => r.type == ReminderType.dailyLogReminder)
          .enabled,
      isTrue,
    );
  });

  group('what a notification says', () {
    const pill = Reminder(
      id: 'pill',
      type: ReminderType.pillReminder,
      title: 'Pill',
      body: 'Time to take your pill.',
      hour: 21,
      minute: 0,
    );

    test('is discreet by default and never names a pill or a period', () async {
      await service.saveReminders([
        pill,
        period,
      ], facts: ReminderFacts(prediction: prediction));
      expect(gateway.scheduled, isNotEmpty);
      for (final request in gateway.scheduled) {
        expect(request.title, discreetTitle);
        expect(request.body, discreetBody);
        expect(request.privacy, ReminderPrivacy.discreet);
        final carried = request.payload!.encode().toLowerCase();
        expect(carried, isNot(contains('time to take')));
        expect(carried, isNot(contains('period may')));
      }
    });

    test('full text is an explicit choice', () async {
      await service.saveSettings(
        const ReminderSettings(privacy: ReminderPrivacy.full),
      );
      await service.saveReminders([
        pill,
        period,
      ], facts: ReminderFacts(prediction: prediction));
      expect(gateway.scheduled.first.title, 'Pill time');
      expect(gateway.scheduled.first.doneLabel, 'Taken');
      expect(gateway.scheduled.last.title, startsWith('Your period may start'));
      expect(gateway.scheduled.last.body, contains('between'));
    });

    test('words the person wrote are kept even when discreet', () async {
      await service.saveReminders([
        pill.copyWith(title: 'Vitamins', body: 'You know', textEdited: true),
      ]);
      expect(gateway.scheduled.single.title, 'Vitamins');
      expect(gateway.scheduled.single.body, 'You know');
    });

    test('an unreadable setting falls back to discreet, never to full', () {
      expect(
        ReminderSettings.fromJson({'privacy': 'everything'}).privacy,
        ReminderPrivacy.discreet,
      );
    });

    test('only doses carry buttons', () async {
      await service.saveReminders([pill, daily]);
      expect(gateway.scheduled.first.doneLabel, 'Done');
      expect(gateway.scheduled.last.doneLabel, isNull);
    });
  });

  test('a tap opens the screen the reminder is about', () async {
    await service.saveReminders([
      daily,
      period.copyWith(type: ReminderType.latePeriodReminder),
    ], facts: ReminderFacts(prediction: prediction));
    for (final request in gateway.scheduled) {
      final link = await service.launchUriForNotification(
        id: request.id,
        payload: request.payload!.encode(),
      );
      expect(
        link,
        request.payload!.reminderId == 'daily'
            ? 'cyclecare://log'
            : 'cyclecare://period-start',
      );
    }
    // Alarms set by 2.4 carry no payload.
    expect(
      await service.launchUriForNotification(
        id: NotificationService.notificationId('daily'),
      ),
      'cyclecare://log',
    );
    expect(
      await service.launchUriForNotification(id: 1, payload: 'https://x.test'),
      isNull,
    );
  });

  group('one-time notices', () {
    final id = NotificationService.notificationId('visit.1');

    Future<void> book() => service.scheduleOneTimeNotification(
      id: id,
      title: 'A date you saved is coming up',
      body: 'Open CycleCare to see it.',
      scheduledDate: DateTime(2026, 11, 5, 9, 30),
      launchKey: 'pregnancy',
    );

    test('are set at once and again with every reschedule', () async {
      await book();
      expect(gateway.scheduled.single.when, DateTime(2026, 11, 5, 9, 30));
      expect(gateway.scheduled.single.privacy, ReminderPrivacy.discreet);
      await service.reschedule([daily]);
      expect(gateway.scheduled.where((r) => r.id == id), hasLength(2));
      expect(gateway.cancelled, isNot(contains(id)));
    });

    test('stop when cancelled', () async {
      await book();
      await service.cancelReminder('visit.1');
      expect(gateway.cancelled, contains(id));
      gateway.scheduled.clear();
      await service.reschedule([daily]);
      expect(gateway.scheduled.where((r) => r.id == id), isEmpty);
    });
  });

  test('erasing the app clears every alarm', () async {
    await service.saveReminders([daily]);
    await service.cancelAll();
    expect(gateway.clears, 1);
    expect(
      (await SharedPreferences.getInstance()).containsKey(
        'cc.reminders.scheduled.v1',
      ),
      isFalse,
    );
  });

  test('reminders saved by 2.4 load, and new kinds appear switched off', () async {
    SharedPreferences.setMockInitialValues({
      'cyclecare.reminders.v1':
          '[{"id":"pill_reminder_default","type":"pillReminder",'
          '"title":"Pill Reminder","body":"Time to take your pill.",'
          '"hour":22,"minute":15,"daysBefore":null,"enabled":true,'
          '"createdAt":null}]',
    });
    final loaded = await service.loadReminders();
    final pill = loaded.firstWhere((r) => r.id == 'pill_reminder_default');
    expect((pill.hour, pill.minute, pill.enabled), (22, 15, true));
    final others = loaded.where((r) => r.id != pill.id);
    expect(others, isNotEmpty);
    expect(others.every((r) => !r.enabled), isTrue);
    expect({for (final r in loaded) r.type}, {
      for (final r in builtInReminders) r.type,
    });
  });
}
