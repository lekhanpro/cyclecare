import 'package:flutter_test/flutter_test.dart';

import 'shot_harness.dart';

/// The two things that stand under a page: a first-visit tip and the tour.
void main() {
  for (final (name, dark, width, scale) in [
    ('light', false, 390.0, 1.0),
    ('dark', true, 390.0, 1.0),
    ('large', false, 320.0, 2.0),
  ]) {
    testShot('tips and tour $name', (tester) async {
      for (final page in ['home', 'calendar', 'insights']) {
        await pumpShotApp(
          tester,
          route: '/$page',
          dark: dark,
          width: width,
          height: 844,
          textScale: scale,
          prefs: {...ShotSeed.typical(), 'cc.tips.v1': '{"on":true,"seen":[]}'},
        );
        await captureShot(tester, 'tip-$page-$name');
      }
      await pumpShotApp(
        tester,
        route: '/tour',
        dark: dark,
        width: width,
        height: 844,
        textScale: scale,
      );
      await captureShot(tester, 'tour-$name');
      await tester.tap(find.text('Start'));
      await settleShot(tester);
      await captureShot(tester, 'tour-stop-1-$name');
      await tester.tap(find.text('Next'));
      await settleShot(tester);
      await captureShot(tester, 'tour-stop-2-$name');
      expect(tester.takeException(), isNull);
    });
  }
}
