// Breathing, comfort ideas and the gentle positions.
// Run with --dart-define=SHOTS=true; writes build/shots/self-*.png.
import 'package:cyclecare/features/self_care/presentation/comfort_cards.dart';
import 'package:cyclecare/features/self_care/presentation/movement_screen.dart';
import 'package:cyclecare/features/self_care/presentation/self_care_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'shot_harness.dart';

void main() {
  for (final (mode, dark, width, height, scale) in const [
    ('light', false, 390.0, 1500.0, 1.0),
    ('dark', true, 390.0, 1500.0, 1.0),
    ('320-large', false, 320.0, 2600.0, 2.0),
  ]) {
    Future<void> show(WidgetTester tester, Widget screen) => pumpShotScreen(
      tester,
      screen,
      dark: dark,
      width: width,
      height: height,
      textScale: scale,
      reducedMotion: false,
    );
    testShot('self-care $mode', (tester) async {
      await show(tester, const SelfCareScreen());
      await captureShot(tester, 'self-care-$mode');
      expect(tester.takeException(), isNull);
    });
    testShot('comfort idea $mode', (tester) async {
      await show(tester, const ComfortIdeaScreen(idea: ComfortIdea.warmth));
      await captureShot(tester, 'self-idea-$mode');
      expect(tester.takeException(), isNull);
    });
    testShot('gentle movement $mode', (tester) async {
      await show(tester, const MovementScreen());
      await captureShot(tester, 'self-movement-$mode');
      await tester.tap(find.byKey(const ValueKey('movement-toggle')));
      for (var i = 0; i < 90; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await captureShot(tester, 'self-movement-going-$mode');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
