// Workstream E screenshots: Log (with jump bar and customise sheet),
// Calendar and Insights in light/dark, normal width and 320dp at 200% text.
// Layout evidence only; behaviour is covered by the widget tests.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'shot_harness.dart';

void main() {
  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';
    for (final route in ['log', 'calendar', 'insights']) {
      testShot('scr $route $mode', (tester) async {
        await pumpShotApp(tester, route: '/$route', dark: dark, height: 2400);
        await captureShot(tester, 'scr-$route-$mode');
        expect(tester.takeException(), isNull);
      });
      testShot('scr $route $mode 320 large', (tester) async {
        await pumpShotApp(
          tester,
          route: '/$route',
          dark: dark,
          width: 320,
          height: 2600,
          textScale: 2,
        );
        await captureShot(tester, 'scr-$route-$mode-320-large');
        expect(tester.takeException(), isNull);
      });
    }
    testShot('scr log customise sheet $mode', (tester) async {
      await pumpShotApp(tester, route: '/log', dark: dark, height: 1600);
      await tester.tap(find.byKey(const ValueKey('log-customise')));
      await settleShot(tester);
      await captureShot(tester, 'scr-log-customise-$mode');
      expect(tester.takeException(), isNull);
    });
  }
}
