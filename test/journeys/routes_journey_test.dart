// Every route, in the conditions that break layouts first: a 320 px phone at
// 200% text, dark mode, and with reduced motion on and off. An overflow, a
// thrown build error or an unreachable screen fails the journey.
import 'package:flutter/rendering.dart' show EnginePhase;
import 'package:flutter_test/flutter_test.dart';

import '../shots/shot_harness.dart';
import 'robot.dart';

class _Condition {
  const _Condition(this.name, {this.dark = false, this.width = 390, this.height = 844, this.textScale = 1, this.reducedMotion = true});
  final String name;
  final bool dark;
  final double width;
  final double height;
  final double textScale;
  final bool reducedMotion;
}

const _conditions = [
  _Condition('320px 200% text', width: 320, height: 1400, textScale: 2),
  _Condition('320px 200% text dark', width: 320, height: 1400, textScale: 2, dark: true),
  _Condition('dark', dark: true),
  _Condition('animations on', reducedMotion: false),
];

void main() {
  for (final condition in _conditions) {
    for (final route in allRoutes) {
      journey('$route · ${condition.name}', (tester) async {
        final robot = await Robot.launch(
          tester,
          route: route,
          prefs: ShotSeed.typical(),
          dark: condition.dark,
          width: condition.width,
          height: condition.height,
          textScale: condition.textScale,
          reducedMotion: condition.reducedMotion,
        );
        expect(robot.anyScrollable, findsWidgets, reason: '$route did not render a screen');
        expect(tester.takeException(), isNull);
      });
    }
  }

  for (final dark in [false, true]) {
    for (final route in ['/landing', '/onboarding']) {
      journey('$route first run · 320px 200% text${dark ? ' dark' : ''}', (tester) async {
        await Robot.launch(
          tester,
          route: route,
          prefs: ShotSeed.firstRun(),
          dark: dark,
          width: 320,
          height: 1400,
          textScale: 2,
        );
        expect(tester.takeException(), isNull);
      });
    }
  }

  for (final route in ['/home', '/calendar', '/log', '/insights', '/settings']) {
    journey('$route settles with reduced motion (no endless animation)', (tester) async {
      final robot = await Robot.launch(tester, route: route, prefs: ShotSeed.typical());
      await tester.pumpAndSettle(const Duration(milliseconds: 100), EnginePhase.sendSemanticsUpdate, const Duration(seconds: 20));
      expect(tester.hasRunningAnimations, isFalse);
      expect(robot.stored.preferences.onboardingCompleted, isTrue);
    });
  }
}
