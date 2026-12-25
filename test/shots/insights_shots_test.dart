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
    (t) => insights(t, 'six', prefs: cyclesSeed(regular), height: 4600),
  );
  testShot(
    'irregular',
    (t) => insights(
      t,
      'irregular',
      prefs: cyclesSeed(irregular, logEvery: 3),
      height: 2600,
    ),
  );
  testShot(
    'ten years, dark',
    (t) => insights(
      t,
      'ten-dark',
      prefs: cyclesSeed(tenYearsOfCycles),
      dark: true,
      height: 4400,
    ),
  );
  testShot(
    'narrow 200%',
    (t) => insights(
      t,
      '320',
      prefs: cyclesSeed(regular),
      width: 320,
      height: 9000,
      textScale: 2,
    ),
  );
  testShot(
    'cycle details',
    (t) => insights(
      t,
      'details',
      prefs: cyclesSeed(regular),
      act: () async {
        await t.tap(find.byKey(const ValueKey('insights-cycle-p2')));
        await settleShot(t);
      },
    ),
  );
}
