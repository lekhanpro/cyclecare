// Secondary screens rendered for the Liquid Glass polish pass (workstream G).
// Run with --dart-define=SHOTS=true; writes build/shots/sec-*.png.
import 'package:flutter_test/flutter_test.dart';

import 'shot_harness.dart';

const _typicalRoutes = [
  'settings',
  'reminders',
  'birth-control',
  'health',
  'pregnancy',
  'pet',
  'mode',
  'tour',
  'ai-chat',
  'ai-connection',
  'self-care',
  'journal',
  'contractions',
  'mode-introduction',
];

const _firstRunRoutes = ['landing', 'sign-in', 'onboarding'];

/// The busiest screens also get a 320pt / 200% text pass.
const _largeTextRoutes = [
  'settings',
  'reminders',
  'birth-control',
  'health',
  'pregnancy',
  'pet',
  'ai-connection',
  'onboarding',
];

String _name(String route) => route.replaceAll('/', '-');

void main() {
  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';
    for (final route in _typicalRoutes) {
      testShot('sec $route $mode', (tester) async {
        await pumpShotApp(tester, route: '/$route', dark: dark, height: 2400);
        await captureShot(tester, 'sec-${_name(route)}-$mode');
        expect(tester.takeException(), isNull);
      });
    }
    for (final route in _firstRunRoutes) {
      testShot('sec $route $mode', (tester) async {
        await pumpShotApp(
          tester,
          route: '/$route',
          dark: dark,
          height: 1600,
          prefs: ShotSeed.firstRun(),
        );
        await captureShot(tester, 'sec-${_name(route)}-$mode');
        expect(tester.takeException(), isNull);
      });
    }
  }
  for (final route in _largeTextRoutes) {
    testShot('sec $route large', (tester) async {
      await pumpShotApp(
        tester,
        route: '/$route',
        width: 320,
        height: 2600,
        textScale: 2,
        prefs: route == 'onboarding' ? ShotSeed.firstRun() : null,
      );
      await captureShot(tester, 'sec-${_name(route)}-320-large');
      expect(tester.takeException(), isNull);
    });
  }
}
