// The movement of the tab bar's lens, and the gestures that drive it. What it
// looks like through the shader can only be seen on a device.

import 'package:cyclecare/widgets/widgets.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

LensMotion _motion(WidgetTester tester, {int selected = 0}) {
  final motion = LensMotion(tester)
    ..layout(
      starts: const [0, 80, 160, 240],
      widths: const [80, 80, 80, 80],
      pillHeight: 56,
      barHeight: 66,
      selected: selected,
    );
  return motion;
}

void _run(LensMotion motion, double seconds, {double frame = 1 / 120}) {
  for (var t = 0.0; t < seconds - 1e-9; t += frame) {
    motion.advance(frame);
  }
}

void main() {
  group('movement', () {
    // Tickers have to be gone before the test body ends.
    testWidgets('at rest it is exactly the slot', (tester) async {
      final motion = _motion(tester, selected: 1);
      expect(motion.pose.rect, const Rect.fromLTWH(80, 0, 80, 56));
      expect(motion.pose.lift, 0);
      motion.dispose();
    });

    testWidgets('held, it stands a little proud of the bar', (tester) async {
      final motion = _motion(tester)..press(1);
      _run(motion, 0.6);
      final pose = motion.pose;
      expect(pose.lift, closeTo(1, 0.02));
      expect(pose.rect.height / 66, inInclusiveRange(1.10, 1.18));
      expect(pose.rect.width, greaterThan(95));
      expect(pose.rect.center.dx, closeTo(120, 0.5));
      expect(pose.rect.center.dy, closeTo(28, 0.01));
      motion.dispose();
    });

    testWidgets('a tap lifts, travels and lands in under half a second', (
      tester,
    ) async {
      final motion = _motion(tester)..press(3);
      _run(motion, 0.06);
      motion.release(3);
      var highest = 0.0;
      for (var i = 0; i < 60; i++) {
        motion.advance(1 / 120);
        highest = motion.pose.lift > highest ? motion.pose.lift : highest;
      }
      expect(highest, greaterThan(0.8));
      expect(motion.pose.lift, lessThan(0.05));
      expect(motion.pose.rect.center.dx, closeTo(280, 1.5));
      _run(motion, 0.8);
      expect(motion.pose.rect.width, closeTo(80, 0.3));
      expect(motion.pose.rect.height, closeTo(56, 0.3));
      motion.dispose();
    });

    testWidgets('the shortest tap still lifts and is seen to travel', (
      tester,
    ) async {
      final motion = _motion(tester)
        ..press(2)
        ..release(2);
      var highest = 0.0;
      for (var i = 0; i < 24; i++) {
        motion.advance(1 / 120);
        highest = motion.pose.lift > highest ? motion.pose.lift : highest;
        if (i == 8) {
          expect(motion.pose.rect.center.dx, inInclusiveRange(55, 150));
        }
      }
      expect(highest, greaterThan(0.85));
      _run(motion, 1);
      expect(motion.pose.rect.center.dx, closeTo(200, 0.5));
      motion.dispose();
    });

    testWidgets('it moves the same at 60 and at 120 frames a second', (
      tester,
    ) async {
      final slow = _motion(tester)..press(3);
      final fast = _motion(tester)..press(3);
      for (var i = 0; i < 9; i++) {
        _run(slow, 1 / 60, frame: 1 / 60);
        _run(fast, 1 / 60);
        expect(
          slow.pose.rect.center.dx,
          closeTo(fast.pose.rect.center.dx, 4),
        );
        expect(slow.pose.lift, closeTo(fast.pose.lift, 0.06));
      }
      slow.dispose();
      fast.dispose();
    });

    testWidgets('it trails a finger and never leaves the bar', (tester) async {
      final motion = _motion(tester)..press(0);
      _run(motion, 0.2);
      motion.drag(280, 3);
      _run(motion, 0.03);
      expect(motion.pose.rect.center.dx, lessThan(200));
      for (var i = 0; i < 120; i++) {
        motion.drag(i.isEven ? 1000 : -1000, i.isEven ? 3 : 0);
        _run(motion, 0.05);
        expect(motion.pose.rect.left, greaterThan(-14));
        expect(motion.pose.rect.right, lessThan(320 + 14));
        expect(motion.pose.rect.height, lessThan(66 * 1.35));
        expect(motion.pose.rect.height, greaterThan(40));
      }
      motion.dispose();
    });

    testWidgets('a second tap in flight carries on from where it is', (
      tester,
    ) async {
      final motion = _motion(tester)
        ..press(3)
        ..release(3);
      _run(motion, 0.08);
      final before = motion.pose.rect.center.dx;
      final speed = motion.speed;
      motion.press(0);
      expect(motion.pose.rect.center.dx, before);
      expect(motion.speed, speed);
      motion.dispose();
    });
  });

  group('track', () {
    Widget host({
      required int selected,
      required ValueChanged<int> onSelected,
      bool reduced = false,
      TextDirection direction = TextDirection.ltr,
      double slot = 100,
      VoidCallback? onBuild,
    }) => MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduced),
        child: Directionality(
          textDirection: direction,
          child: Center(
            child: SizedBox(
              width: slot * 3,
              child: LiquidTrack(
                widths: [slot, slot, slot],
                height: 50,
                selected: selected,
                onSelected: onSelected,
                look: const LensLook(
                  pill: GlassDecoration(fill: Color(0x22000000)),
                  ink: Color(0xFFAA3366),
                ),
                slotBuilder: (context, i, highlighted) {
                  onBuild?.call();
                  return GestureDetector(
                    key: ValueKey(i),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onSelected(i),
                    child: Center(child: Text('$i$highlighted')),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );

    testWidgets('a tap chooses once and comes to rest', (tester) async {
      final chosen = <int>[];
      await tester.pumpWidget(host(selected: 0, onSelected: chosen.add));
      await tester.tap(find.byKey(const ValueKey(2)));
      await tester.pumpWidget(host(selected: 2, onSelected: chosen.add));
      await tester.pumpAndSettle();
      expect(chosen, [2]);
      expect(find.text('2true'), findsOneWidget);
    });

    testWidgets('a drag chooses the slot it ends on, once', (tester) async {
      final chosen = <int>[];
      await tester.pumpWidget(host(selected: 0, onSelected: chosen.add));
      final start = tester.getCenter(find.byKey(const ValueKey(0)));
      final finger = await tester.startGesture(start);
      for (var i = 0; i < 10; i++) {
        await finger.moveBy(const Offset(20, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(chosen, isEmpty);
      await tester.pump(const Duration(milliseconds: 200));
      await finger.up();
      expect(chosen, [2]);
      await tester.pumpAndSettle();
      // The owner never moved, so the lens is back where it belongs.
      expect(find.text('0true'), findsOneWidget);
    });

    testWidgets('scrolling away chooses nothing', (tester) async {
      final chosen = <int>[];
      await tester.pumpWidget(host(selected: 0, onSelected: chosen.add));
      final finger = await tester.startGesture(
        tester.getCenter(find.byKey(const ValueKey(1))),
      );
      await finger.moveBy(const Offset(0, 60));
      await finger.cancel();
      await tester.pumpAndSettle();
      expect(chosen, isEmpty);
      expect(find.text('0true'), findsOneWidget);
    });

    testWidgets('right to left, the first slot is on the right', (
      tester,
    ) async {
      final chosen = <int>[];
      await tester.pumpWidget(
        host(
          selected: 0,
          onSelected: chosen.add,
          direction: TextDirection.rtl,
        ),
      );
      final finger = await tester.startGesture(
        tester.getCenter(find.byKey(const ValueKey(0))),
      );
      await finger.moveBy(const Offset(-30, 0));
      await finger.moveBy(const Offset(-170, 0));
      await tester.pump(const Duration(milliseconds: 300));
      await finger.up();
      expect(chosen, [2]);
      await tester.pumpAndSettle();
    });

    testWidgets('with reduced motion nothing animates', (tester) async {
      await tester.pumpWidget(
        host(selected: 0, onSelected: (_) {}, reduced: true),
      );
      await tester.pumpWidget(
        host(selected: 2, onSelected: (_) {}, reduced: true),
      );
      await tester.pump();
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('on its way it does not rebuild its labels each frame', (tester) async {
      var builds = 0;
      Widget at(int selected) => host(
        selected: selected,
        onSelected: (_) {},
        onBuild: () => builds++,
      );
      await tester.pumpWidget(at(0));
      await tester.pumpWidget(at(2));
      await tester.pump();
      final afterChange = builds;
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 8));
      }
      // Once more where the colour of a label passes on, and no more.
      expect(builds - afterChange, lessThanOrEqualTo(6));
      await tester.pumpAndSettle();
    });

    testWidgets('a new width with the same choice does not slide', (
      tester,
    ) async {
      await tester.pumpWidget(host(selected: 1, onSelected: (_) {}));
      await tester.pumpWidget(host(selected: 1, onSelected: (_) {}, slot: 120));
      await tester.pump();
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('a right click is not a touch', (tester) async {
      await tester.pumpWidget(host(selected: 0, onSelected: (_) {}));
      final mouse = await tester.startGesture(
        tester.getCenter(find.byKey(const ValueKey(1))),
        kind: PointerDeviceKind.mouse,
        buttons: kSecondaryMouseButton,
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('0true'), findsOneWidget);
      await mouse.up();
      await tester.pumpAndSettle();
    });
  });
}
