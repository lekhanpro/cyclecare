// Review 3.1, findings 24 and 26:
// 24: after a drag the switch's (and slider's) lens stays up until the knob
//     has travelled, as after a tap.
// 26: a control taken out of the tree under a finger ignores the rest of the
//     touch instead of driving disposed animations.

import 'package:cyclecare/core/theme/cyclecare_theme.dart';
import 'package:cyclecare/widgets/spring_press.dart' show PressEffect;
import 'package:cyclecare/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(Widget child) => MaterialApp(
  theme: AppTheme.light(AppPalette.pinkRose.seed),
  home: MotionScope(
    reduced: false,
    child: Scaffold(
      body: Center(
        child: GlassPreferences(reduceTransparency: false, child: child),
      ),
    ),
  ),
);

void main() {
  final drop = find.byType(LiquidLens);
  LensPose pose(WidgetTester tester) =>
      tester.widget<LiquidLens>(drop).motion.pose;

  group('24: the lens lands after the knob travels', () {
    testWidgets('switch, dragged partly across and let go', (tester) async {
      var value = false;
      await tester.pumpWidget(
        _host(
          StatefulBuilder(
            builder: (context, setState) => DragSwitch(
              value: value,
              onChanged: (next) => setState(() => value = next),
            ),
          ),
        ),
      );
      final finger = await tester.startGesture(
        tester.getCenter(find.byType(DragSwitch)) - const Offset(8, 0),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await finger.moveBy(const Offset(20, 0));
      await tester.pump(const Duration(milliseconds: 16));
      await finger.moveBy(const Offset(12, 0));
      await tester.pump(const Duration(milliseconds: 300));
      expect(pose(tester).lift, closeTo(1, 0.05));
      final start = pose(tester).rect.center.dx;
      await finger.up();
      // While the knob is still on its way the drop stays up.
      final lifts = <double>[];
      final places = <double>[];
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        lifts.add(pose(tester).lift);
        places.add(pose(tester).rect.center.dx);
      }
      expect(value, isTrue);
      expect(places.last, greaterThan(start + 2), reason: 'it travelled');
      final moving = [
        for (var i = 1; i < places.length; i++)
          if ((places[i] - places[i - 1]).abs() > 0.5) lifts[i],
      ];
      expect(moving, isNotEmpty);
      expect(moving.every((l) => l > 0.85), isTrue, reason: '$lifts');
      await tester.pumpAndSettle();
      expect(drop, findsNothing);
    });
  });

  testWidgets('24: slider, let go between two steps', (tester) async {
    var value = 0.0;
    await tester.pumpWidget(
      _host(
        SizedBox(
          width: 300,
          child: StatefulBuilder(
            builder: (context, setState) => GlassSlider(
              value: value,
              divisions: 2,
              semanticLabel: 'Pain',
              onChanged: (next) => setState(() => value = next),
            ),
          ),
        ),
      ),
    );
    final left = tester.getTopLeft(find.byType(GlassSlider));
    final finger = await tester.startGesture(left + const Offset(16, 24));
    await tester.pump(const Duration(milliseconds: 300));
    for (var i = 0; i < 6; i++) {
      await finger.moveBy(const Offset(14, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pump(const Duration(milliseconds: 300));
    expect(pose(tester).lift, closeTo(1, 0.05));
    final start = pose(tester).rect.center.dx;
    await finger.up();
    final lifts = <double>[];
    final places = <double>[];
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      lifts.add(pose(tester).lift);
      places.add(pose(tester).rect.center.dx);
    }
    // Let go nearer the first step: the thumb goes back to it.
    expect((places.last - start).abs(), greaterThan(2), reason: 'it travelled');
    final moving = [
      for (var i = 1; i < places.length; i++)
        if ((places[i] - places[i - 1]).abs() > 0.5) lifts[i],
    ];
    expect(moving, isNotEmpty);
    expect(moving.every((l) => l > 0.85), isTrue, reason: '$lifts');
    await tester.pumpAndSettle();
    expect(drop, findsNothing);
  });

  group('26: a control removed under the finger', () {
    Future<void> removeMidTouch(
      WidgetTester tester,
      Widget control,
      Finder target,
    ) async {
      final shown = ValueNotifier(true);
      await tester.pumpWidget(
        _host(
          ValueListenableBuilder<bool>(
            valueListenable: shown,
            builder: (_, on, __) => on ? control : const SizedBox(),
          ),
        ),
      );
      final finger = await tester.startGesture(tester.getCenter(target));
      await tester.pump(const Duration(milliseconds: 50));
      await finger.moveBy(const Offset(3, 0));
      shown.value = false;
      await tester.pump();
      await finger.moveBy(const Offset(3, 0));
      await finger.up();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // The same with the touch taken away by the system.
      shown.value = true;
      await tester.pumpAndSettle();
      final again = await tester.startGesture(tester.getCenter(target));
      await tester.pump(const Duration(milliseconds: 50));
      shown.value = false;
      await tester.pump();
      await again.cancel();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    testWidgets('switch', (tester) async {
      await removeMidTouch(
        tester,
        DragSwitch(value: false, onChanged: (_) {}),
        find.byType(DragSwitch),
      );
    });

    testWidgets('tabs on a liquid track', (tester) async {
      await removeMidTouch(
        tester,
        SizedBox(
          width: 300,
          child: SegmentedTabs<int>(
            semanticLabel: 'View',
            segments: const [
              SegmentOption(value: 0, label: 'One'),
              SegmentOption(value: 1, label: 'Two'),
            ],
            value: 0,
            onChanged: (_) {},
          ),
        ),
        find.text('Two'),
      );
    });

    testWidgets('a pressable', (tester) async {
      await removeMidTouch(
        tester,
        const PressEffect(
          enabled: true,
          child: SizedBox(width: 120, height: 48),
        ),
        find.byType(PressEffect),
      );
    });
  });
}
