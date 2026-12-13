import 'dart:ui' as ui;

import 'package:cyclecare/core/theme/app_motion.dart';
import 'package:cyclecare/core/theme/app_theme.dart';
import 'package:cyclecare/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(Widget child, {bool reduced = false}) => MaterialApp(
      theme: AppTheme.light(const Color(0xFF793F58)),
      home: MotionScope(
        reduced: reduced,
        child: Scaffold(body: Center(child: child)),
      ),
    );

void main() {
  testWidgets('the lens shader compiles and loads', (tester) async {
    final program = await tester.runAsync(
      () => ui.FragmentProgram.fromAsset(LiquidGlassProgram.asset),
    );
    expect(program, isNotNull);
    final shader = program!.fragmentShader();
    // 13 float uniforms: size, screen, rect, radius, bevel, strength,
    // dispersion, specular. Setting the last one must not throw.
    shader.setFloat(12, 0.3);
  });

  testWidgets('without shader filters the lens is a pass-through',
      (tester) async {
    // flutter_tester is not Impeller, so lenses cannot run here.
    expect(ui.ImageFilter.isShaderFilterSupported, isFalse);
    await LiquidGlassProgram.ensureLoaded();
    expect(LiquidGlassProgram.available, isFalse);
    await tester.pumpWidget(_host(
      const LiquidLens(child: SizedBox(key: ValueKey('pane'), width: 80)),
    ));
    expect(find.byKey(const ValueKey('pane')), findsOneWidget);
    expect(find.byType(BackdropFilter), findsNothing);
  });

  testWidgets('reduce transparency removes blur and lens', (tester) async {
    await tester.pumpWidget(_host(const GlassPreferences(
      reduceTransparency: true,
      child: GlassSurface(
        tone: GlassTone.chrome,
        child: SizedBox(width: 120, height: 40),
      ),
    )));
    expect(find.byType(BackdropFilter), findsNothing);
  });

  Future<double> lensLeft(WidgetTester tester) async =>
      tester.getTopLeft(find.byKey(const ValueKey('lens'))).dx -
      tester.getTopLeft(find.byKey(const ValueKey('track'))).dx;

  Widget track(double start) => SizedBox(
        key: const ValueKey('track'),
        width: 300,
        height: 40,
        child: Stack(
          children: [
            FluidSelection(
              start: start,
              width: 100,
              child: const ColoredBox(
                key: ValueKey('lens'),
                color: Color(0xFF000000),
              ),
            ),
          ],
        ),
      );

  testWidgets('fluid selection stretches in flight and settles on target',
      (tester) async {
    await tester.pumpWidget(_host(track(0)));
    await tester.pumpWidget(_host(track(200)));
    await tester.pump(const Duration(milliseconds: 120));
    final mid = tester.getSize(find.byKey(const ValueKey('lens'))).width;
    expect(mid, greaterThan(100), reason: 'the lens stretches toward its target');
    await tester.pumpAndSettle();
    expect(await lensLeft(tester), moreOrLessEquals(200, epsilon: 0.5));
    expect(
      tester.getSize(find.byKey(const ValueKey('lens'))).width,
      moreOrLessEquals(100, epsilon: 0.5),
    );
  });

  testWidgets('under reduced motion the selection moves in one frame',
      (tester) async {
    await tester.pumpWidget(_host(track(0), reduced: true));
    await tester.pumpWidget(_host(track(200), reduced: true));
    await tester.pump();
    expect(await lensLeft(tester), moreOrLessEquals(200, epsilon: 0.5));
  });

  testWidgets('a bloom press lights the control while it is held',
      (tester) async {
    await tester.pumpWidget(_host(Pressable(
      onTap: () {},
      bloom: true,
      scale: 1.03,
      borderRadius: BorderRadius.circular(20),
      child: const SizedBox(width: 160, height: 52),
    )));
    bool lit() => tester
        .widgetList<AnimatedContainer>(find.byType(AnimatedContainer))
        .any((c) =>
            c.foregroundDecoration is BoxDecoration &&
            (c.foregroundDecoration! as BoxDecoration).gradient
                is RadialGradient);
    expect(lit(), isFalse);
    final gesture =
        await tester.startGesture(tester.getCenter(find.byType(Pressable)));
    await tester.pump(const Duration(milliseconds: 200));
    expect(lit(), isTrue);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(lit(), isFalse);
  });

  test('the Liquid Glass spring settles exactly and overshoots a little', () {
    expect(AppCurves.liquid.transform(0), 0);
    expect(AppCurves.liquid.transform(1), 1);
    final peak = [
      for (var i = 1; i < 100; i++) AppCurves.liquid.transform(i / 100),
    ].reduce((a, b) => a > b ? a : b);
    expect(peak, greaterThan(1));
    expect(peak, lessThan(1.08));
  });
}
