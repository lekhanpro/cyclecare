import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'log_insights_seeds.dart';
import 'shot_harness.dart';

void main() {
  Future<void> insights(
    WidgetTester tester,
    String name, {
    required Map<String, Object> prefs,
    bool dark = false,
    double width = 390,
    double height = 844,
    double textScale = 1,
    Future<void> Function()? act,
  }) async {
    await pumpShotApp(
      tester,
      route: '/insights',
      prefs: prefs,
      dark: dark,
      width: width,
      height: height,
      textScale: textScale,
    );
    await act?.call();
    await settleShot(tester);
    await captureShot(tester, 'insights-$name');
    expect(tester.takeException(), isNull);
  }

  testShot('empty', (t) => insights(t, 'empty', prefs: ShotSeed.empty()));
  testShot(
    'one cycle',
    (t) => insights(t, 'one', prefs: cyclesSeed(const [29]), height: 1500),
  );
  testShot(
    'six cycles',
    (t) => insights(t, 'six', prefs: cyclesSeed(regular), height: 5600),
  );
  testShot(
    'irregular',
    (t) => insights(
      t,
      'irregular',
      prefs: cyclesSeed(irregular, logEvery: 3),
      height: 3400,
    ),
  );
  testShot(
    'ten years, dark',
    (t) => insights(
      t,
      'ten-dark',
      prefs: cyclesSeed(tenYearsOfCycles),
      dark: true,
      height: 5400,
    ),
  );
  testShot(
    'narrow 200%',
    (t) => insights(
      t,
      '320',
      prefs: cyclesSeed(regular),
      width: 320,
      height: 11000,
      textScale: 2,
    ),
  );
  testShot('top of the page, both looks', (t) async {
    for (final dark in [false, true]) {
      final theme = dark ? 'dark' : 'light';
      await insights(t, 'top-$theme', prefs: cyclesSeed(regular), dark: dark);
      final chip = find.byKey(const ValueKey('insights-part-Temperature'));
      await t.ensureVisible(chip);
      await t.pump();
      await t.tap(chip);
      await settleShot(t);
      await captureShot(t, 'insights-temperature-$theme');
      await t.pumpWidget(const SizedBox.shrink());
    }
  });
  testShot(
    'all cycles',
    (t) => insights(
      t,
      'all',
      prefs: cyclesSeed(tenYearsOfCycles),
      act: () async {
        final link = find.byKey(const ValueKey('insights-all-cycles'));
        await t.tap(find.byKey(const ValueKey('insights-part-Trend')));
        await settleShot(t);
        await captureShot(t, 'insights-trend');
        await Scrollable.ensureVisible(t.element(link), alignment: 0.5);
        await t.pump();
        await t.tap(link);
        await settleShot(t);
      },
    ),
  );
  testShot('review and report', (t) async {
    for (final (route, name, height) in [
      ('/cycle-review', 'review', 1700.0),
      ('/health-report', 'report', 1500.0),
    ]) {
      for (final dark in [false, true]) {
        await pumpShotApp(
          t,
          route: route,
          prefs: cyclesSeed(irregular),
          dark: dark,
          height: height,
        );
        await captureShot(t, 'insights-$name-${dark ? 'dark' : 'light'}');
        await t.pumpWidget(const SizedBox.shrink());
      }
    }
    expect(t.takeException(), isNull);
  });
  testShot(
    'cycle details',
    (t) => insights(
      t,
      'details',
      prefs: cyclesSeed(regular),
      act: () async {
        await Scrollable.ensureVisible(
          t.element(find.byKey(const ValueKey('insights-cycle-p2'))),
          alignment: 0.5,
        );
        await t.pump();
        await t.tap(find.byKey(const ValueKey('insights-cycle-p2')));
        await settleShot(t);
      },
    ),
  );
}
