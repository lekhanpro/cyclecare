// The website's screenshots: real screens, sample records, a phone's shape.
// Written to build/shots/site-<slot>-<mode>.png; docs/site/encode_shots.py
// turns them into the sizes the pages use.
import 'package:flutter_test/flutter_test.dart';

import 'shot_harness.dart';

void main() {
  const slots = {
    'home': '/home',
    'calendar': '/calendar',
    'log': '/log',
    'insights': '/insights',
    'garden': '/pet',
    'report': '/health-report',
    'pregnancy': '/pregnancy',
  };
  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';
    for (final MapEntry(key: slot, value: route) in slots.entries) {
      testShot('site $slot $mode', (tester) async {
        await pumpShotApp(tester, route: route, dark: dark);
        await captureShot(tester, 'site-$slot-$mode');
        expect(tester.takeException(), isNull);
      });
    }
  }
}
