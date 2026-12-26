// Life stage tools as whole pages. Runs only with --dart-define=SHOTS=true.
import 'dart:convert';

import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/stages/stage_routes.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';

import 'shot_harness.dart';

void main() {
  final today = ShotSeed.today;
  DateTime ago(int days) => addCalendarDays(today, -days);

  Map<String, Object> mode(
    TrackingGoal goal, {
    int cycleDay = 13,
    List<DailyLog> logs = const [],
    Map<String, Object> extra = const {},
  }) {
    var start = ago(cycleDay - 1);
    final periods = [CycleEvent(id: 'p0', startDate: start)];
    for (final (i, length) in const [28, 29, 27, 28].indexed) {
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
    extra: {
      'cc.preg.active': true,
      'cc.preg.dueDate': addCalendarDays(today, 280 - days).toIso8601String(),
      'cc.stages.movements.v1': jsonEncode({
        'version': 1,
        'sessions': [
          for (var i = 0; i < 6; i++)
            {
              'id': 's$i',
              'at': ago(i).add(Duration(hours: i.isEven ? 20 : 9)).toIso8601String(),
              'feel': 'usual',
              'kinds': i.isEven ? ['kicks', 'rolls'] : ['hiccups'],
            },
        ],
      }),
      'cc.stages.antenatal.v1': jsonEncode({
        'version': 1,
        'region': 'uk',
        'done': ['uk.booking.notes', 'uk.dating.scan'],
      }),
    },
  );

  final ttcLogs = [
    for (var d = 1; d <= 22; d++)
      DailyLog(
        date: ago(22 - d),
        temperatureCelsius: d == 4
            ? null
            : (d > 14 ? 36.75 : 36.4) + (d % 3) * 0.03,
        temperatureContext: d == 7 ? const [] : const ['Usual conditions'],
        cervicalMucus: d < 6
            ? null
            : d < 9
            ? 'Sticky'
            : d < 11
            ? 'Creamy'
            : d < 15
            ? 'Egg-white'
            : 'Dry',
        ovulationTest: d < 10 || d > 14 ? null : d == 13 ? 'Positive' : 'Negative',
        intimacy: d == 11 || d == 13 ? 'Partnered' : null,
      ),
  ];

  final birth = ago(8);
  final screens = <(String, String, Map<String, Object>, double)>[
    ('movements', StageRoutes.babyMovements, pregnant(210), 1700),
    ('checklist', StageRoutes.pregnancyChecklist, pregnant(150), 3200),
    ('foods', StageRoutes.pregnancyFoods, pregnant(150), 1600),
    (
      'chart',
      StageRoutes.fertilityChart,
      mode(TrackingGoal.tryingToConceive, cycleDay: 22, logs: ttcLogs),
      2200,
    ),
    (
      'wait',
      StageRoutes.twoWeekWait,
      mode(TrackingGoal.tryingToConceive, cycleDay: 22, logs: ttcLogs),
      1700,
    ),
    (
      'first-period',
      StageRoutes.firstPeriod,
      {
        ...ShotSeed.encode(
          periods: const [],
          logs: const [],
          preferences: const CyclePreferences(onboardingCompleted: true),
        ),
        'cc.stages.first_period.v1': jsonEncode({'version': 1, 'on': true}),
      },
      3600,
    ),
    (
      'after-birth',
      StageRoutes.afterBirth,
      mode(
        TrackingGoal.trackPeriods,
        cycleDay: 300,
        extra: {
          'cc.life.postpartum_since': birth.toIso8601String(),
          'cc.life.postpartum_birth': true,
          'cc.postpartum.records.v1': jsonEncode({
            'version': 1,
            'birth': birth.toIso8601String(),
            'notes': <Object>[],
          }),
          'cc.stages.nappies.v1': jsonEncode({
            'version': 1,
            'nappies': [
              {
                'id': 'n1',
                'at': today.add(const Duration(hours: 2)).toIso8601String(),
                'kind': 'wet',
              },
            ],
          }),
          'cc.stages.recovery.v1': jsonEncode({
            'version': 1,
            'checks': [
              {
                'id': 'r1',
                'at': today.add(const Duration(hours: 1)).toIso8601String(),
                'answers': {'legs': 'worse', 'bleeding': 'settling'},
              },
            ],
          }),
        },
      ),
      2400,
    ),
  ];

  for (final (name, route, prefs, height) in screens) {
    for (final dark in [false, true]) {
      final shot = 'stages-$name-${dark ? 'dark' : 'light'}';
      testShot(shot, (tester) async {
        await pumpShotApp(
          tester,
          route: route,
          prefs: prefs,
          dark: dark,
          height: height,
        );
        await captureShot(tester, shot);
      });
    }
    testShot('stages-$name-large', (tester) async {
      await pumpShotApp(
        tester,
        route: route,
        prefs: prefs,
        width: 320,
        textScale: 2,
        height: height * 1.8,
      );
      await captureShot(tester, 'stages-$name-large');
    });
  }
}
