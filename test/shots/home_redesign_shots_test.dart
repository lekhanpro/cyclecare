// Home redesign review shots: light, dark and a 320dp phone at 200% text,
// with the fictional local history from ShotSeed. Layout evidence only.
import 'package:flutter_test/flutter_test.dart';

import 'shot_harness.dart';

void main() {
  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';
    testShot('home2 $mode', (tester) async {
      await pumpShotApp(tester, route: '/home', dark: dark, height: 3600);
      await captureShot(tester, 'home2-$mode');
      expect(tester.takeException(), isNull);
    });
    testShot('home2 $mode 320 large text', (tester) async {
      await pumpShotApp(
        tester,
        route: '/home',
        dark: dark,
        width: 320,
        height: 6400,
        textScale: 2,
      );
      await captureShot(tester, 'home2-$mode-320-large');
      expect(tester.takeException(), isNull);
    });
  }
}
