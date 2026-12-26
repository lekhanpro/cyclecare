// What goes together, Compare cycles and Your year.
// Run with --dart-define=SHOTS=true; writes build/shots/patterns-*.png.
import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/patterns/application/patterns_provider.dart';
import 'package:cyclecare/features/patterns/domain/pattern_finder.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../unit/patterns/simulated_people.dart';
import 'shot_harness.dart';

/// A year of steady records ending yesterday, with two links planted: a
/// headache more often after a short night, and bloating on days with less
/// water.
Map<String, Object> patternsSeed({int days = 400, int seed = 20007}) {
  final person = SimulatedPerson(
    seed,
    days: days,
    steady: true,
    plantSleepHeadache: 0.35,
    plantWaterBloating: 0.3,
    from: addCalendarDays(ShotSeed.today, -days),
  )..build();
  return ShotSeed.encode(
    periods: person.periods,
    logs: person.logs,
    preferences: const CyclePreferences(
      profileName: 'Ava',
      onboardingCompleted: true,
    ),
  );
}

/// The finder without an isolate, which a test's fake clock never lets
/// answer.
final syncPatterns = [
  patternsRunnerProvider.overrideWithValue(
    (input) async => findPatternsFor(input),
  ),
];

void main() {
  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';
    testShot('patterns $mode', (tester) async {
      await pumpShotApp(
        tester,
        route: '/patterns',
        dark: dark,
        prefs: patternsSeed(),
        overrides: syncPatterns,
        height: 2600,
      );
      await captureShot(tester, 'patterns-links-$mode');
      expect(tester.takeException(), isNull);
    });
    testShot('compare $mode', (tester) async {
      await pumpShotApp(
        tester,
        route: '/compare-cycles',
        dark: dark,
        prefs: patternsSeed(),
        height: 3400,
      );
      await captureShot(tester, 'patterns-compare-$mode');
      expect(tester.takeException(), isNull);
    });
    testShot('your year $mode', (tester) async {
      await pumpShotApp(
        tester,
        route: '/your-year',
        dark: dark,
        prefs: patternsSeed(),
      );
      for (var i = 0; i < 8; i++) {
        await captureShot(tester, 'patterns-year-$i-$mode');
        await tester.tapAt(const Offset(350, 600));
        await settleShot(tester);
      }
      expect(tester.takeException(), isNull);
    });
  }
  testShot('narrow and large text', (tester) async {
    await pumpShotApp(
      tester,
      route: '/patterns',
      prefs: patternsSeed(),
      overrides: syncPatterns,
      width: 320,
      textScale: 2,
      height: 4200,
    );
    await captureShot(tester, 'patterns-links-320');
    expect(tester.takeException(), isNull);
  });
  testShot('compare narrow and large text', (tester) async {
    await pumpShotApp(
      tester,
      route: '/compare-cycles',
      prefs: patternsSeed(),
      width: 320,
      textScale: 2,
      height: 4200,
    );
    await captureShot(tester, 'patterns-compare-320');
    expect(tester.takeException(), isNull);
  });
  testShot('year narrow and large text', (tester) async {
    await pumpShotApp(
      tester,
      route: '/your-year',
      prefs: patternsSeed(),
      width: 320,
      textScale: 2,
    );
    await captureShot(tester, 'patterns-year-0-320');
    await tester.tapAt(const Offset(300, 500));
    await settleShot(tester);
    await tester.tapAt(const Offset(300, 500));
    await settleShot(tester);
    await captureShot(tester, 'patterns-year-2-320');
    await tester.tap(find.byKey(const ValueKey('year-share')));
    await settleShot(tester);
    await captureShot(tester, 'patterns-year-share-320');
    expect(tester.takeException(), isNull);
  });
  testShot('empty states', (tester) async {
    await pumpShotApp(
      tester,
      route: '/patterns',
      prefs: patternsSeed(days: 40),
      overrides: syncPatterns,
    );
    await captureShot(tester, 'patterns-empty-few');
    await pumpShotApp(
      tester,
      route: '/patterns',
      prefs: ShotSeed.typical(),
      overrides: syncPatterns,
      height: 1400,
    );
    await captureShot(tester, 'patterns-empty-typical');
  });
  testShot('year share', (tester) async {
    await pumpShotApp(
      tester,
      route: '/your-year',
      prefs: patternsSeed(),
      height: 1100,
    );
    for (var i = 0; i < 4; i++) {
      await tester.tapAt(const Offset(350, 600));
      await settleShot(tester);
    }
    await tester.tap(find.byKey(const ValueKey('year-share')));
    await settleShot(tester);
    await captureShot(tester, 'patterns-year-share');
  });
}
