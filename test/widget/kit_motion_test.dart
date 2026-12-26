// How the controls move under a finger, and what that movement costs.

import 'package:cyclecare/core/services/haptics.dart';
import 'package:cyclecare/core/theme/cyclecare_theme.dart';
import 'package:cyclecare/widgets/spring_press.dart' show RenderPressLayer;
import 'package:cyclecare/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(Widget child, {bool reduced = false}) => MaterialApp(
  theme: AppTheme.light(AppPalette.pinkRose.seed),
  home: MotionScope(
    reduced: reduced,
    child: Scaffold(body: Center(child: child)),
  ),
);

/// Painted width of [finder], transforms included.
double _width(WidgetTester tester, Finder finder) {
  final box = tester.renderObject<RenderBox>(finder);
  return MatrixUtils.transformRect(
    box.getTransformTo(null),
    Offset.zero & box.size,
  ).width;
}

const _box = ValueKey('box');
const _child = SizedBox(key: _box, width: 160, height: 52);

void main() {
  group('press', () {
    testWidgets('answers the touch itself inside a list', (tester) async {
      await tester.pumpWidget(
        _host(
          ListView(
            children: [
              SpringPressable(onTap: () {}, growth: 8, child: _child),
              const SizedBox(height: 2000),
            ],
          ),
        ),
      );
      final rest = _width(tester, find.byKey(_box));
      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(_box)),
      );
      await tester.pump();
      // Well inside the 100 ms a list waits before it calls a touch a tap.
      await tester.pump(const Duration(milliseconds: 48));
      expect(_width(tester, find.byKey(_box)), greaterThan(rest + 2));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(_width(tester, find.byKey(_box)), rest);
    });

    testWidgets('a scroll takes the press away and does not tap', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        _host(
          ListView(
            children: [
              SpringPressable(onTap: () => taps++, growth: 8, child: _child),
              const SizedBox(height: 2000),
            ],
          ),
        ),
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(_box)),
      );
      await tester.pump(const Duration(milliseconds: 120));
      await gesture.moveBy(const Offset(0, -30));
      await gesture.moveBy(const Offset(0, -30));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 600));
      expect(_width(tester, find.byKey(_box)), moreOrLessEquals(800));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(taps, 0);
    });

    testWidgets('a quick tap still shows a full press', (tester) async {
      await tester.pumpWidget(
        _host(SpringPressable(onTap: () {}, growth: 8, child: _child)),
      );
      await tester.tap(find.byKey(_box));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      expect(_width(tester, find.byKey(_box)), greaterThan(165));
      await tester.pumpAndSettle();
      expect(_width(tester, find.byKey(_box)), 160);
    });

    testWidgets('keeps its speed when it is caught in mid flight', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(SpringPressable(onTap: () {}, growth: 8, child: _child)),
      );
      final centre = tester.getCenter(find.byKey(_box));
      final first = await tester.startGesture(centre);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      final before = _width(tester, find.byKey(_box));
      await tester.pump(const Duration(milliseconds: 8));
      final speed = _width(tester, find.byKey(_box)) - before;
      expect(speed, greaterThan(0));
      await first.cancel();
      // Let go while growing: it carries on for a moment before turning.
      await tester.pump(const Duration(milliseconds: 1));
      await tester.pump(const Duration(milliseconds: 4));
      expect(
        _width(tester, find.byKey(_box)),
        greaterThan(before + speed * 0.9),
      );
      await tester.pumpAndSettle();
    });

    testWidgets('a held button follows the finger and still taps', (
      tester,
    ) async {
      var taps = 0;
      await tester.pumpWidget(
        _host(
          SpringPressable(
            onTap: () => taps++,
            growth: 0,
            stretch: 0.2,
            child: _child,
          ),
        ),
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(_box)),
      );
      await tester.pump();
      await gesture.moveBy(const Offset(60, 0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(_width(tester, find.byKey(_box)), greaterThan(163));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(taps, 1);
    });

    testWidgets('letting go outside cancels', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _host(SpringPressable(onTap: () => taps++, child: _child)),
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(_box)),
      );
      await tester.pump();
      await gesture.moveBy(const Offset(0, 140));
      await tester.pumpAndSettle();
      expect(_width(tester, find.byKey(_box)), 160);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(taps, 0);
    });

    testWidgets('a button in a card does not press the card', (tester) async {
      const card = ValueKey('card');
      await tester.pumpWidget(
        _host(
          SpringPressable(
            onTap: () {},
            growth: -4,
            child: SizedBox(
              key: card,
              width: 300,
              height: 120,
              child: Center(
                child: SpringPressable(onTap: () {}, child: _child),
              ),
            ),
          ),
        ),
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(_box)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(_width(tester, find.byKey(card)), 300);
      expect(_width(tester, find.byKey(_box)), isNot(160));
      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('reduced motion changes nothing in size', (tester) async {
      await tester.pumpWidget(
        _host(
          SpringPressable(onTap: () {}, growth: 8, child: _child),
          reduced: true,
        ),
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(_box)),
      );
      await tester.pump(const Duration(milliseconds: 200));
      expect(_width(tester, find.byKey(_box)), 160);
      await gesture.up();
      await tester.pumpAndSettle();
    });

    testWidgets('the keyboard activates it', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        _host(
          SpringPressable(onTap: () => taps++, autofocus: true, child: _child),
        ),
      );
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(taps, 1);
    });

    testWidgets('theme buttons press too', (tester) async {
      const label = ValueKey('label');
      await tester.pumpWidget(
        _host(
          FilledButton(
            onPressed: () {},
            child: const SizedBox(key: label, width: 100, height: 20),
          ),
        ),
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(label)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 160));
      expect(_width(tester, find.byKey(label)), lessThan(99));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(_width(tester, find.byKey(label)), 100);
    });
  });

  group('cost', () {
    testWidgets('a press rebuilds nothing and repaints only itself', (
      tester,
    ) async {
      var builds = 0;
      var pagePaints = 0;
      await tester.pumpWidget(
        _host(
          CustomPaint(
            painter: _CountingPainter(() => pagePaints++),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < 10; i++)
                  SpringPressable(
                    key: ValueKey('p$i'),
                    onTap: () {},
                    growth: 8,
                    child: Builder(
                      builder: (context) {
                        builds++;
                        return const SizedBox(width: 160, height: 48);
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
      List<int> paints() => [
        for (final r in tester.allRenderObjects.whereType<RenderPressLayer>())
          r.debugPaints,
      ];
      final builtBefore = builds;
      final pageBefore = pagePaints;
      final before = paints();

      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(const ValueKey('p3'))),
      );
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 8));
      }
      await gesture.up();
      await tester.pumpAndSettle(const Duration(milliseconds: 8));

      expect(builds, builtBefore);
      expect(pagePaints, pageBefore);
      final after = paints();
      for (var i = 0; i < after.length; i++) {
        if (i == 3) {
          expect(after[i], greaterThan(before[i]));
        } else {
          expect(after[i], before[i], reason: 'control $i repainted');
        }
      }
    });

    testWidgets('a sliding selection rebuilds and repaints no label', (
      tester,
    ) async {
      var selected = 0;
      var builds = 0;
      late StateSetter set;
      await tester.pumpWidget(
        _host(
          StatefulBuilder(
            builder: (context, setState) {
              set = setState;
              return SizedBox(
                width: 300,
                height: 44,
                child: FluidTrack(
                  widths: const [100, 100, 100],
                  selected: selected,
                  onSelected: (_) {},
                  pill: const ColoredBox(color: Color(0xFF000000)),
                  slotBuilder: (context, i, highlighted) {
                    builds++;
                    return const SizedBox(height: 44);
                  },
                ),
              );
            },
          ),
        ),
      );
      set(() => selected = 2);
      await tester.pump();
      final afterChange = builds;
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 8));
      }
      expect(builds, afterChange);
      await tester.pumpAndSettle();
    });

    testWidgets('twenty cards need no backdrop, clip or opacity layer', (
      tester,
    ) async {
      Future<List<Layer>> layersWith(int cards) async {
        await tester.pumpWidget(
          _host(
            SingleChildScrollView(
              child: Column(
                children: [
                  for (var i = 0; i < cards; i++)
                    AppCard(
                      onTap: i.isEven ? () {} : null,
                      child: Text('Card $i'),
                    ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final layers = <Layer>[];
        void walk(Layer layer) {
          layers.add(layer);
          if (layer is ContainerLayer) {
            for (var c = layer.firstChild; c != null; c = c.nextSibling) {
              walk(c);
            }
          }
        }

        walk(tester.binding.renderViews.first.debugLayer!);
        return layers;
      }

      bool isCostly(Layer layer) =>
          layer is BackdropFilterLayer ||
          layer is OpacityLayer ||
          layer is ClipPathLayer ||
          layer is ShaderMaskLayer ||
          layer is ColorFilterLayer ||
          layer is ImageFilterLayer;

      // The empty page has a few of its own, for the route's transition.
      final empty = (await layersWith(0)).where(isCostly).length;
      final full = (await layersWith(20)).where(isCostly).length;
      expect(full, empty);
    });
  });

  group('selection', () {
    Widget track(double start, {double width = 100, Object? index}) => _host(
      SizedBox(
        key: const ValueKey('track'),
        width: 300,
        height: 40,
        child: Stack(
          children: [
            FluidSelection(
              index: index,
              start: start,
              width: width,
              child: const ColoredBox(
                key: ValueKey('lens'),
                color: Color(0xFF000000),
              ),
            ),
          ],
        ),
      ),
    );
    final lens = find.byKey(const ValueKey('lens'));
    double left(WidgetTester tester) =>
        tester.getTopLeft(lens).dx -
        tester.getTopLeft(find.byKey(const ValueKey('track'))).dx;

    testWidgets('stretches in flight and settles exactly', (tester) async {
      await tester.pumpWidget(track(0));
      await tester.pumpWidget(track(200));
      await tester.pump(const Duration(milliseconds: 90));
      expect(tester.getSize(lens).width, greaterThan(110));
      expect(tester.getSize(lens).height, lessThan(40));
      await tester.pumpAndSettle();
      expect(left(tester), 200);
      expect(tester.getSize(lens), const Size(100, 40));
    });

    testWidgets('a new width with the same index does not slide', (
      tester,
    ) async {
      await tester.pumpWidget(track(100, index: 1));
      await tester.pumpWidget(track(140, width: 140, index: 1));
      await tester.pump();
      expect(left(tester), 140);
      expect(tester.getSize(lens).width, 140);
    });

    testWidgets('turning round in mid flight does not jump', (tester) async {
      await tester.pumpWidget(track(0, index: 0));
      await tester.pumpWidget(track(200, index: 2));
      await tester.pump(const Duration(milliseconds: 100));
      final caught = left(tester);
      expect(caught, inExclusiveRange(5, 195));
      await tester.pumpWidget(track(0, index: 0));
      await tester.pump(const Duration(milliseconds: 8));
      expect((left(tester) - caught).abs(), lessThan(25));
      await tester.pumpAndSettle();
      expect(left(tester), 0);
    });
  });

  group('switch', () {
    Widget toggle(void Function(bool) report, {bool accept = true}) {
      var value = false;
      return _host(
        StatefulBuilder(
          builder: (context, setState) => DragSwitch(
            value: value,
            semanticLabel: 'Reminders',
            onChanged: (next) {
              report(next);
              if (accept) setState(() => value = next);
            },
          ),
        ),
      );
    }

    testWidgets('can be dragged across', (tester) async {
      final reported = <bool>[];
      await tester.pumpWidget(toggle(reported.add));
      await tester.timedDrag(
        find.byType(DragSwitch),
        const Offset(40, 0),
        const Duration(milliseconds: 400),
      );
      await tester.pumpAndSettle();
      expect(reported, [true]);
    });

    testWidgets('dragged a little, it goes back and reports nothing', (
      tester,
    ) async {
      final reported = <bool>[];
      await tester.pumpWidget(toggle(reported.add));
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(DragSwitch)),
      );
      await gesture.moveBy(const Offset(20, 0));
      await gesture.moveBy(const Offset(5, 0));
      await tester.pump(const Duration(milliseconds: 300));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(reported, isEmpty);
    });

    testWidgets('haptics follow the setting', (tester) async {
      final calls = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            calls.add(call.arguments as String);
          }
          return null;
        },
      );
      addTearDown(() {
        Haptics.enabled = true;
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        );
      });
      await tester.pumpWidget(toggle((_) {}));
      await tester.tap(find.byType(DragSwitch));
      await tester.pumpAndSettle();
      expect(calls, hasLength(1));
      Haptics.enabled = false;
      await tester.tap(find.byType(DragSwitch));
      await tester.pumpAndSettle();
      expect(calls, hasLength(1));
    });
  });

  group('the knob as a lens', () {
    Widget host({bool reduced = false, bool solid = false}) {
      var value = false;
      return _host(
        GlassPreferences(
          reduceTransparency: solid,
          child: StatefulBuilder(
            builder: (context, setState) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DragSwitch(
                  value: value,
                  onChanged: (next) => setState(() => value = next),
                ),
                SizedBox(
                  width: 300,
                  child: GlassSlider(
                    value: 0.5,
                    semanticLabel: 'Pain',
                    onChanged: (_) {},
                  ),
                ),
              ],
            ),
          ),
        ),
        reduced: reduced,
      );
    }

    final drop = find.byType(LiquidLens);
    LensPose pose(WidgetTester tester) =>
        tester.widget<LiquidLens>(drop).motion.pose;

    testWidgets('is only there while it is held', (tester) async {
      await tester.pumpWidget(host());
      expect(drop, findsNothing);
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(DragSwitch)),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(drop, findsOneWidget);
      final held = pose(tester).rect;
      expect(held.height, greaterThan(DragSwitch.trackHeight));
      expect(pose(tester).lift, closeTo(1, 0.05));

      await gesture.moveBy(const Offset(25, 0));
      await gesture.moveBy(const Offset(10, 0));
      await tester.pump(const Duration(milliseconds: 16));
      expect(pose(tester).rect.center.dx, greaterThan(held.center.dx + 5));

      await gesture.up();
      await tester.pumpAndSettle();
      expect(drop, findsNothing);
    });

    testWidgets('a quick tap carries it across before it lands', (
      tester,
    ) async {
      await tester.pumpWidget(host());
      await tester.tap(find.byType(DragSwitch));
      await tester.pump();
      var highest = 0.0;
      for (var i = 0; i < 60 && drop.evaluate().isNotEmpty; i++) {
        final now = pose(tester);
        if (now.lift > highest) highest = now.lift;
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(highest, greaterThan(0.6));
      await tester.pumpAndSettle();
      expect(drop, findsNothing);
      expect(tester.widget<DragSwitch>(find.byType(DragSwitch)).value, isTrue);
    });

    testWidgets('lifts on a slider too', (tester) async {
      await tester.pumpWidget(host());
      final gesture = await tester.startGesture(
        tester.getCenter(find.byType(GlassSlider)),
      );
      await gesture.moveBy(const Offset(30, 0));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(drop, findsOneWidget);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(drop, findsNothing);
    });

    for (final (name, reduced, solid) in [
      ('reduced motion', true, false),
      ('solid surfaces', false, true),
    ]) {
      testWidgets('stays a white knob with $name', (tester) async {
        await tester.pumpWidget(host(reduced: reduced, solid: solid));
        final gesture = await tester.startGesture(
          tester.getCenter(find.byType(DragSwitch)),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(drop, findsNothing);
        await gesture.up();
        await tester.pumpAndSettle();
        expect(
          tester.widget<DragSwitch>(find.byType(DragSwitch)).value,
          isTrue,
        );
      });
    }
  });

  group('segments', () {
    testWidgets('sliding a finger along selects where it lets go', (
      tester,
    ) async {
      var value = 'a';
      final reported = <String>[];
      await tester.pumpWidget(
        _host(
          StatefulBuilder(
            builder: (context, setState) => SizedBox(
              width: 330,
              child: DragSegmented<String>(
                segments: const [
                  SegmentOption(value: 'a', label: 'Month'),
                  SegmentOption(value: 'b', label: 'Week'),
                  SegmentOption(value: 'c', label: 'Year'),
                ],
                value: value,
                onChanged: (next) {
                  reported.add(next);
                  setState(() => value = next);
                },
              ),
            ),
          ),
        ),
      );
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Month')),
      );
      await gesture.moveBy(const Offset(25, 0));
      await tester.pump(const Duration(milliseconds: 16));
      await gesture.moveTo(tester.getCenter(find.text('Year')));
      await tester.pump(const Duration(milliseconds: 300));
      expect(reported, isEmpty, reason: 'nothing changes until release');
      await gesture.up();
      await tester.pumpAndSettle();
      expect(reported, ['c']);
    });
  });

  group('sheet', () {
    Future<void> open(
      WidgetTester tester, {
      double content = 200,
      bool canPop = true,
      bool startsHalf = false,
      Widget? action,
      VoidCallback? onBlocked,
    }) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _host(
          Builder(
            builder: (context) => TextButton(
              onPressed: () => showAppSheet<void>(
                context: context,
                title: 'Notes',
                startsHalf: startsHalf,
                action: action,
                child: PopScope(
                  canPop: canPop,
                  onPopInvokedWithResult: (didPop, _) {
                    if (!didPop) onBlocked?.call();
                  },
                  child: SizedBox(
                    key: const ValueKey('content'),
                    width: double.infinity,
                    height: content,
                  ),
                ),
              ),
              child: const Text('Open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(find.text('Notes'), findsOneWidget);
    }

    testWidgets('a flick on the title closes it', (tester) async {
      await open(tester);
      await tester.fling(find.text('Notes'), const Offset(0, 120), 1200);
      await tester.pumpAndSettle();
      expect(find.text('Notes'), findsNothing);
    });

    testWidgets('pulled a little and let go, it springs back', (tester) async {
      await open(tester);
      final top = tester.getTopLeft(find.text('Notes')).dy;
      final gesture = await tester.startGesture(
        tester.getCenter(find.text('Notes')),
      );
      await gesture.moveBy(const Offset(0, 25));
      await gesture.moveBy(const Offset(0, 40));
      await tester.pump(const Duration(milliseconds: 300));
      expect(tester.getTopLeft(find.text('Notes')).dy, greaterThan(top + 30));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text('Notes')).dy, top);
    });

    testWidgets('content at its top pulls the sheet', (tester) async {
      await open(tester, content: 2000);
      await tester.fling(
        find.byType(SingleChildScrollView),
        const Offset(0, 300),
        1500,
      );
      await tester.pumpAndSettle();
      expect(find.text('Notes'), findsNothing);
    });

    testWidgets('scrolled content scrolls back before it pulls', (
      tester,
    ) async {
      await open(tester, content: 2000);
      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, -400),
      );
      await tester.pumpAndSettle();
      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, 200),
      );
      await tester.pumpAndSettle();
      expect(find.text('Notes'), findsOneWidget);
    });

    testWidgets('unsaved work can refuse to close', (tester) async {
      var blocked = 0;
      await open(tester, canPop: false, onBlocked: () => blocked++);
      final top = tester.getTopLeft(find.text('Notes')).dy;
      await tester.fling(find.text('Notes'), const Offset(0, 120), 1200);
      await tester.pumpAndSettle();
      expect(blocked, 1);
      expect(tester.getTopLeft(find.text('Notes')).dy, top);
      await tester.tapAt(const Offset(195, 40));
      await tester.pumpAndSettle();
      expect(blocked, 2);
      expect(find.text('Notes'), findsOneWidget);
    });

    double top(WidgetTester tester) =>
        tester.getTopLeft(find.byType(SheetScaffold)).dy;

    testWidgets('long content has a second stop at half the screen', (
      tester,
    ) async {
      await open(tester, content: 2000);
      expect(top(tester), lessThan(844 * 0.2));
      await tester.timedDrag(
        find.text('Notes'),
        const Offset(0, 300),
        const Duration(milliseconds: 600),
      );
      await tester.pumpAndSettle();
      expect(top(tester), closeTo(844 / 2, 2));

      // The first pull up opens the sheet and leaves its list alone.
      await tester.timedDrag(
        find.byType(SingleChildScrollView),
        const Offset(0, -220),
        const Duration(milliseconds: 600),
      );
      await tester.pumpAndSettle();
      expect(top(tester), lessThan(844 * 0.2));
      expect(
        tester
            .state<ScrollableState>(
              find.descendant(
                of: find.byType(SheetScaffold),
                matching: find.byType(Scrollable),
              ),
            )
            .position
            .pixels,
        0,
      );

      // From the lower stop a flick shuts it.
      await tester.tap(find.byKey(const ValueKey('sheet-handle')));
      await tester.pumpAndSettle();
      expect(top(tester), closeTo(844 / 2, 2));
      await tester.fling(find.text('Notes'), const Offset(0, 150), 1500);
      await tester.pumpAndSettle();
      expect(find.text('Notes'), findsNothing);
    });

    testWidgets('can open at the lower stop, with the page bright', (
      tester,
    ) async {
      Color veil() =>
          tester.widget<ModalBarrier>(find.byType(ModalBarrier).last).color!;
      await open(tester, content: 2000, startsHalf: true);
      expect(top(tester), closeTo(844 / 2, 2));
      expect(veil().a, lessThan(0.08));
      await tester.tap(find.byKey(const ValueKey('sheet-handle')));
      await tester.pumpAndSettle();
      expect(veil().a, greaterThan(0.2));
    });

    testWidgets('short content and a pinned action keep one stop', (
      tester,
    ) async {
      await open(tester, startsHalf: true);
      final short = top(tester);
      await tester.tap(find.byKey(const ValueKey('sheet-handle')));
      await tester.pumpAndSettle();
      expect(top(tester), short);
      await tester.tapAt(const Offset(195, 40));
      await tester.pumpAndSettle();

      await open(
        tester,
        content: 2000,
        startsHalf: true,
        action: const Text('Save'),
      );
      expect(top(tester), lessThan(844 * 0.2));
      expect(tester.getBottomLeft(find.text('Save')).dy, lessThan(844));
    });
  });
}

class _CountingPainter extends CustomPainter {
  const _CountingPainter(this.onPaint);
  final VoidCallback onPaint;

  @override
  void paint(Canvas canvas, Size size) => onPaint();

  @override
  bool shouldRepaint(_CountingPainter old) => false;
}
