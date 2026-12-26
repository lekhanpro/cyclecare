// The switch and the slider with a finger on them. Without Impeller the drop is
// painted; run with --enable-impeller to see it refract.
import 'package:cyclecare/core/theme/cyclecare_theme.dart';
import 'package:cyclecare/widgets/refractive_pane.dart';
import 'package:cyclecare/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'shot_harness.dart';

class _Knobs extends StatefulWidget {
  const _Knobs();
  @override
  State<_Knobs> createState() => _KnobsState();
}

class _KnobsState extends State<_Knobs> {
  bool a = true, b = false;
  double v = .5;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          children: [
            GlassGroup(
              children: [
                SwitchRow(
                  key: const ValueKey('on'),
                  title: 'Period reminder',
                  description: 'Two days before the estimate',
                  value: a,
                  onChanged: (x) => setState(() => a = x),
                ),
                SwitchRow(
                  key: const ValueKey('off'),
                  title: 'Daily check-in',
                  value: b,
                  onChanged: (x) => setState(() => b = x),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xl),
            AppCard(
              child: GlassSlider(
                value: v,
                semanticLabel: 'Pain',
                onChanged: (x) => setState(() => v = x),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

void main() {
  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';
    testShot('knobs $mode', (tester) async {
      await tester.runAsync(() async {
        LensProgram.ensureLoaded();
        await Future<void>.delayed(const Duration(milliseconds: 400));
      });
      await pumpShotScreen(
        tester,
        const GlassPreferences(
          reduceTransparency: false,
          tier: GlassTier.refractive,
          child: _Knobs(),
        ),
        dark: dark,
        height: 420,
        reducedMotion: false,
      );
      await captureShot(tester, 'knobs-0-rest-$mode');
      Finder knob(String key) => find.descendant(
        of: find.byKey(ValueKey(key)),
        matching: find.byType(DragSwitch),
      );
      final on = await tester.startGesture(tester.getCenter(knob('on')));
      final off = await tester.startGesture(
        tester.getCenter(knob('off')),
        pointer: 7,
      );
      final slide = await tester.startGesture(
        tester.getCenter(find.byType(GlassSlider)),
        pointer: 8,
      );
      for (var i = 0; i < 4; i++) {
        await slide.moveBy(const Offset(12, 0));
        await tester.pump(const Duration(milliseconds: 40));
      }
      await tester.pump(const Duration(milliseconds: 300));
      await captureShot(tester, 'knobs-1-held-$mode');
      for (var i = 0; i < 4; i++) {
        await on.moveBy(const Offset(-9, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await captureShot(tester, 'knobs-2-dragged-$mode');
      await on.up();
      await off.up();
      await slide.up();
      await tester.pump(const Duration(milliseconds: 90));
      await captureShot(tester, 'knobs-3-travelling-$mode');
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
    });
  }
}
