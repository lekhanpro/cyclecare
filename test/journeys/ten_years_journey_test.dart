import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shots/shot_harness.dart';
import 'robot.dart';

/// Ten years, one log a day and a period every 28 days: 3,650 logs and 130
/// periods, written the way the app stores them.
Map<String, Object> tenYears() {
  final t = ShotSeed.today;
  const days = 3650;
  final periods = <CycleEvent>[];
  for (var start = 2; start < days; start += 28) {
    final s = t.subtract(Duration(days: start));
    periods.add(CycleEvent(
      id: 'ten-$start',
      startDate: s.subtract(const Duration(days: 4)),
      endDate: s,
      flow: FlowIntensity.medium,
    ));
  }
  final logs = <DailyLog>[
    for (var ago = 0; ago < days; ago++)
      DailyLog(
        date: t.subtract(Duration(days: ago)),
        mood: ago.isEven ? 'Calm' : 'Happy',
        symptoms: ago % 5 == 0 ? const ['Cramps'] : const [],
        sleepHours: 7,
        waterMl: 1500,
      ),
  ];
  return ShotSeed.encode(
    periods: periods,
    logs: logs,
    preferences: const CyclePreferences(
      averageCycleLength: 28,
      averagePeriodLength: 5,
      profileName: 'Ava',
      onboardingCompleted: true,
    ),
  );
}

void main() {
  journey('ten years of data loads and the main screens open quickly', (tester) async {
    final seed = tenYears();
    final clock = Stopwatch()..start();
    final robot = await Robot.launch(tester, route: '/home', prefs: seed);
    final loadMs = clock.elapsedMilliseconds;

    expect(robot.stored.logs, hasLength(3650));
    expect(robot.stored.periods.length, greaterThan(120));
    expect(robot.stored.prediction, isNotNull);

    final screens = <String, int>{};
    for (final route in ['/calendar', '/insights', '/log', '/home']) {
      clock
        ..reset()
        ..start();
      await robot.goTo(route);
      screens[route] = clock.elapsedMilliseconds;
    }
    // ignore: avoid_print
    print('ten-years: first Home ${loadMs}ms, then $screens');

    // Generous: this guards against a quadratic scan, not against a slow CI box.
    expect(loadMs, lessThan(15000));
    for (final entry in screens.entries) {
      expect(entry.value, lessThan(8000), reason: '${entry.key} took ${entry.value}ms');
    }
    expect(tester.takeException(), isNull);
  });
}
