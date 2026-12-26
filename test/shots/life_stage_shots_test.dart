// Pregnancy, after birth, trying to conceive, perimenopause and birth control
// as whole pages. Runs only with --dart-define=SHOTS=true.
import 'dart:convert';

import 'package:cyclecare/core/router/app_router.dart';
import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/birth_control/application/birth_control_controller.dart';
import 'package:cyclecare/features/birth_control/application/method_schedule_controller.dart';
import 'package:cyclecare/features/birth_control/domain/birth_control_method.dart';
import 'package:cyclecare/features/birth_control/domain/method_schedule.dart';
import 'package:cyclecare/features/health/application/medicine_controller.dart';
import 'package:cyclecare/features/modes/application/hot_flush_controller.dart';
import 'package:cyclecare/core/services/notification_service.dart';
import 'package:cyclecare/features/reminders/application/reminders_controller.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';

import '../unit/reminder_scheduling_test.dart' show FakeNotificationGateway;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'shot_harness.dart';

/// A phone that allows notifications, so a reminder that is on looks on.
List<Override> phone() => [
  notificationServiceProvider.overrideWithValue(
    NotificationService(gateway: FakeNotificationGateway()),
  ),
];

void main() {
  final today = ShotSeed.today;
  DateTime ago(int days) => addCalendarDays(today, -days);

  Map<String, Object> mode(
    TrackingGoal goal, {
    int cycleDay = 13,
    List<int> lengths = const [28, 29, 27, 28],
    List<DailyLog> logs = const [],
    Map<String, Object> extra = const {},
  }) {
    var start = ago(cycleDay - 1);
    final periods = [CycleEvent(id: 'p0', startDate: start)];
    for (final (i, length) in lengths.indexed) {
      start = addCalendarDays(start, -length);
      periods.add(CycleEvent(id: 'p${i + 1}', startDate: start));
    }
    return {
      ...ShotSeed.encode(
        periods: periods,
        logs: logs,
        preferences: CyclePreferences(
          goal: goal,
          profileBirthYear: 1990,
          onboardingCompleted: true,
        ),
      ),
      ...extra,
    };
  }

  Map<String, Object> pregnant(int days) => mode(
    TrackingGoal.pregnancy,
    cycleDay: days + 1,
    logs: [
      DailyLog(
        date: ago(1),
        symptoms: const ['Heartburn', 'Back pain'],
        weightKg: 64.2,
      ),
    ],
    extra: {
      'cc.preg.active': true,
      'cc.preg.dueDate': addCalendarDays(today, 280 - days).toIso8601String(),
      'cc.preg.dating': 'lastPeriod',
      'cc.preg.datingDate': ago(days).toIso8601String(),
    },
  );

  final medicines = <String, Object>{
    MedicinesNotifier.storageKey: jsonEncode({
      'version': 1,
      'medicines': [
        const Medicine(id: 'a', name: 'Iron', dose: '14 mg').toJson(),
        const Medicine(
          id: 'b',
          name: 'Vitamin D',
          dose: '1 capsule',
          days: {1, 3, 6},
        ).toJson(),
        const Medicine(id: 'c', name: 'Ibuprofen', days: {}).toJson(),
      ],
    }),
    MedicineDaysNotifier.storageKey: jsonEncode(
      [0, 1, 2, 4, 5]
          .fold(
            const MedicineDays(),
            (days, i) => days.mark(
              const Medicine(id: 'a', name: 'Iron', dose: '14 mg'),
              ago(i),
              taken: true,
            ),
          )
          .toJson(),
    ),
  };

  final screens = <(String, String, Map<String, Object>, double)>[
    ('pregnancy', AppRoutes.pregnancy, pregnant(24 * 7 + 3), 3000),
    ('pregnancy-week-38', AppRoutes.pregnancy, pregnant(38 * 7 + 1), 1500),
    ('pregnancy-help', AppRoutes.pregnancyHelp, pregnant(200), 1900),
    (
      'after-birth',
      AppRoutes.home,
      mode(
        TrackingGoal.trackPeriods,
        cycleDay: 300,
        extra: {
          'cc.life.postpartum_since': ago(20).toIso8601String(),
          'cc.life.postpartum_birth': true,
        },
      ),
      2900,
    ),
    (
      'pregnancy-ended',
      AppRoutes.pregnancy,
      mode(
        TrackingGoal.trackPeriods,
        cycleDay: 60,
        extra: {
          'cc.life.postpartum_since': ago(1).toIso8601String(),
          'cc.life.postpartum_birth': false,
        },
      ),
      1000,
    ),
    (
      'conceive',
      AppRoutes.home,
      mode(
        TrackingGoal.tryingToConceive,
        cycleDay: 18,
        logs: [
          for (var d = 1; d <= 18; d++)
            DailyLog(
              date: ago(18 - d),
              temperatureCelsius: d == 4
                  ? null
                  : (d > 14 ? 36.75 : 36.4) + (d % 3) * 0.03,
              temperatureContext: d == 7
                  ? const []
                  : const ['Usual conditions'],
              cervicalMucus: d < 6
                  ? null
                  : d < 9
                  ? 'Sticky'
                  : d < 11
                  ? 'Creamy'
                  : d < 15
                  ? 'Egg-white'
                  : 'Dry',
              ovulationTest: d < 10 || d > 14
                  ? null
                  : d == 13
                  ? 'Positive'
                  : 'Negative',
              intimacy: d == 11 || d == 13 ? 'Partnered' : null,
            ),
        ],
      ),
      2700,
    ),
    (
      'conceive-page',
      AppRoutes.mode,
      mode(TrackingGoal.tryingToConceive, cycleDay: 11),
      1200,
    ),
    (
      'perimenopause',
      AppRoutes.home,
      mode(
        TrackingGoal.perimenopause,
        cycleDay: 70,
        lengths: const [26, 38, 24, 61, 30],
        logs: [
          for (var i = 0; i < 9; i++)
            DailyLog(
              date: ago(i),
              sleepHours: 5.5 + i % 3 * 0.5,
              symptoms: i % 3 == 0 ? const ['Night sweats'] : const [],
            ),
          for (var i = 12; i < 170; i += 4)
            DailyLog(
              date: ago(i),
              sleepHours: 6 + i % 5 * 0.4,
              symptoms: i % 5 < 2 ? const ['Night sweats'] : const ['Fatigue'],
            ),
        ],
        extra: {
          HotFlushNotifier.storageKey: jsonEncode({
            'version': 1,
            'flushes': [
              for (var i = 0; i < 26; i++)
                HotFlush(
                  id: 'f$i',
                  at: ago(i * i % 13).add(const Duration(hours: 9)),
                  severity: FlushSeverity.values[i % 3],
                ).toJson(),
              for (var i = 20; i < 170; i += 3 + i % 7)
                HotFlush(
                  id: 'e$i',
                  at: ago(i),
                  severity: FlushSeverity.mild,
                ).toJson(),
            ],
          }),
        },
      ),
      2900,
    ),
    (
      'birth-control-pill',
      AppRoutes.birthControl,
      mode(
        TrackingGoal.trackPeriods,
        extra: {
          'cc.bc.method': 'pill',
          PillPackNotifier.startKey: ago(9).toIso8601String(),
          BirthControlCheckInsNotifier.storageKey: jsonEncode({
            for (var i = 1; i < 10; i++) bcDateKey(ago(i)): i != 4,
          }),
        },
      ),
      1750,
    ),
    (
      'medicines',
      AppRoutes.medicines,
      mode(TrackingGoal.trackPeriods, extra: medicines),
      900,
    ),
    (
      'medicines-empty',
      AppRoutes.medicines,
      mode(TrackingGoal.trackPeriods),
      844,
    ),
    (
      'today-care',
      AppRoutes.home,
      mode(
        TrackingGoal.trackPeriods,
        extra: {...medicines, 'cc.bc.method': 'pill'},
      ),
      1500,
    ),
    (
      'reminders',
      AppRoutes.reminders,
      mode(
        TrackingGoal.trackPeriods,
        extra: {
          ...medicines,
          'cyclecare.reminders.v1': jsonEncode([
            for (final r in builtInReminders)
              r
                  .copyWith(
                    enabled: const {
                      'period_reminder_default',
                      'water_default',
                      'daily_log_reminder_default',
                    }.contains(r.id),
                  )
                  .toJson(),
            Reminder(
              id: 'custom_1',
              type: ReminderType.medicationReminder,
              title: 'Vitamin D',
              body: 'It’s time.',
              hour: 8,
              minute: 30,
              weekdays: const [1, 3, 6],
              createdAt: today,
            ).toJson(),
          ]),
        },
      ),
      1750,
    ),
    (
      'birth-control-none',
      AppRoutes.birthControl,
      mode(TrackingGoal.trackPeriods),
      1000,
    ),
    (
      'birth-control-patch',
      AppRoutes.birthControl,
      mode(
        TrackingGoal.trackPeriods,
        extra: {
          'cc.bc.method': 'patch',
          MethodSchedulesNotifier.storageKey: jsonEncode({
            'version': 1,
            'methods': {
              'patch': MethodSchedule(
                method: BirthControlMethod.patch,
                start: ago(5),
                interval: const MethodInterval.weeks(1),
                history: [ago(5)],
              ).toJson(),
            },
          }),
        },
      ),
      900,
    ),
  ];

  for (final (name, route, prefs, height) in screens) {
    for (final dark in [false, true]) {
      final shot = 'life-$name-${dark ? 'dark' : 'light'}';
      testShot(shot, (tester) async {
        await pumpShotApp(
          tester,
          route: route,
          prefs: prefs,
          dark: dark,
          height: height,
          overrides: phone(),
        );
        await captureShot(tester, shot);
      });
    }
    // The narrowest phone at twice the text size.
    testShot('life-$name-large', (tester) async {
      await pumpShotApp(
        tester,
        route: route,
        prefs: prefs,
        width: 320,
        textScale: 2,
        height: height * 1.7,
        overrides: phone(),
      );
      await captureShot(tester, 'life-$name-large');
    });
  }

  for (final (name, dark, width, scale) in const [
    ('light', false, 390.0, 1.0),
    ('dark', true, 390.0, 1.0),
    ('large', false, 320.0, 2.0),
  ]) {
    testShot('life-medicine-sheet-$name', (tester) async {
      await pumpShotApp(
        tester,
        route: AppRoutes.medicines,
        prefs: mode(TrackingGoal.trackPeriods, extra: medicines),
        dark: dark,
        width: width,
        textScale: scale,
        overrides: phone(),
      );
      await tester.tap(find.text('Vitamin D'));
      await settleShot(tester);
      await tester.tap(find.text('Remind me'));
      await settleShot(tester);
      await captureShot(tester, 'life-medicine-sheet-$name');
    });
  }
}
