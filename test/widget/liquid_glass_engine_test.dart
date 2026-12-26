// The glass system itself: which tier draws what, and what a tier may cost.

import 'dart:ui' as ui;

import 'package:cyclecare/core/theme/cyclecare_theme.dart';
import 'package:cyclecare/widgets/refractive_pane.dart';
import 'package:cyclecare/widgets/soft_shadow.dart';
import 'package:cyclecare/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderContainer;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _host(
  Widget child, {
  GlassTier tier = GlassTier.frosted,
  bool reduceTransparency = false,
  Brightness brightness = Brightness.light,
}) => MaterialApp(
  theme: brightness == Brightness.dark
      ? AppTheme.dark(AppPalette.pinkRose.seed)
      : AppTheme.light(AppPalette.pinkRose.seed),
  home: GlassPreferences(
    reduceTransparency: reduceTransparency,
    tier: tier,
    child: Scaffold(body: Center(child: child)),
  ),
);

void main() {
  const chrome = GlassSurface(
    tone: GlassTone.chrome,
    child: SizedBox(width: 120, height: 40),
  );

  /// How many surfaces read the page behind them right now.
  int reads(WidgetTester tester) => tester
      .widgetList<BackdropFilter>(find.byType(BackdropFilter))
      .where((filter) => filter.enabled)
      .length;

  testWidgets('each tier reads the backdrop as often as it says', (
    tester,
  ) async {
    for (final (tier, expected) in [
      (GlassTier.solid, 0),
      (GlassTier.painted, 0),
      (GlassTier.frosted, 1),
      (GlassTier.refractive, 1),
    ]) {
      await tester.pumpWidget(_host(chrome, tier: tier));
      expect(reads(tester), expected, reason: tier.name);
    }
  });

  testWidgets('reduce transparency wins over every tier', (tester) async {
    for (final tier in GlassTier.values) {
      await tester.pumpWidget(
        _host(chrome, tier: tier, reduceTransparency: true),
      );
      expect(reads(tester), 0, reason: tier.name);
    }
  });

  testWidgets('glass over colour is content and never reads the backdrop', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const GlassSurface(child: SizedBox(width: 48, height: 48)),
        tier: GlassTier.refractive,
      ),
    );
    expect(reads(tester), 0);
  });

  testWidgets('a surface that stops reading keeps the state inside it', (
    tester,
  ) async {
    Widget surface({required bool readsBackdrop}) => _host(
      GlassSurface(
        tone: GlassTone.chrome,
        readsBackdrop: readsBackdrop,
        child: const _Counter(),
      ),
    );
    await tester.pumpWidget(surface(readsBackdrop: true));
    await tester.tap(find.text('0'));
    await tester.pumpWidget(surface(readsBackdrop: false));
    expect(find.text('1'), findsOneWidget);
    expect(reads(tester), 0);
  });

  testWidgets('a cluster shares one capture between its panes', (tester) async {
    await tester.pumpWidget(
      _host(
        GlassCluster(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final icon in [AppIcons.search, AppIcons.close])
                GlassIconButton(
                  icon: icon,
                  semanticLabel: 'Button',
                  blur: true,
                  onTap: () {},
                ),
            ],
          ),
        ),
      ),
    );
    final keys = tester
        .widgetList<BackdropFilter>(find.byType(BackdropFilter))
        .map((w) => tester.element(find.byWidget(w)))
        .map((e) => BackdropGroup.of(e)?.backdropKey)
        .toSet();
    expect(keys, hasLength(1));
    expect(keys.single, isNotNull);
  });

  testWidgets('the lens shader compiles and takes every value it is given', (
    tester,
  ) async {
    final program = await tester.runAsync(
      () => ui.FragmentProgram.fromAsset(LensProgram.asset),
    );
    final shader = program!.fragmentShader();
    addTearDown(shader.dispose);
    // Two floats for the input size, then the 24 the pane sets.
    shader.setFloat(25, 1);
    expect(() => shader.setFloat(26, 1), throwsA(anything));
  });

  testWidgets('cards of every size share a few shadow images', (tester) async {
    await tester.pumpWidget(const SizedBox());
    final before = debugShadowPatchCount;
    await tester.pumpWidget(
      _host(
        SingleChildScrollView(
          child: Column(
            children: [
              for (var i = 0; i < 24; i++)
                AppCard(child: SizedBox(width: 200, height: 150.0 + i * 7)),
            ],
          ),
        ),
      ),
    );
    expect(debugShadowPatchCount - before, lessThanOrEqualTo(1));
  });

  group('the tier policy', () {
    GlassTier resolve(
      GlassQuality choice, {
      GlassTier measured = GlassTier.refractive,
      bool canRefract = true,
      GlassTier? forced,
    }) => GlassQualityState.resolve(
      choice: choice,
      measured: measured,
      canRefract: canRefract,
      forced: forced,
    );

    test('follows the choice, and the renderer has the last word', () {
      expect(resolve(GlassQuality.simple), GlassTier.painted);
      expect(resolve(GlassQuality.frosted), GlassTier.frosted);
      expect(resolve(GlassQuality.clear), GlassTier.refractive);
      expect(resolve(GlassQuality.clear, canRefract: false), GlassTier.frosted);
    });

    test('automatic takes the measured tier; a choice ignores it', () {
      expect(
        resolve(GlassQuality.auto, measured: GlassTier.painted),
        GlassTier.painted,
      );
      expect(
        resolve(GlassQuality.clear, measured: GlassTier.painted),
        GlassTier.refractive,
      );
    });

    test('the testing override wins over the choice', () {
      expect(
        resolve(GlassQuality.simple, forced: GlassTier.frosted),
        GlassTier.frosted,
      );
    });
  });

  group('frame budget', () {
    bool run(FrameBudget budget, int milliseconds, int frames) {
      for (var i = 0; i < frames; i++) {
        if (budget.add(Duration(milliseconds: milliseconds))) return true;
      }
      return false;
    }

    test('a phone that keeps up is left alone', () {
      expect(run(FrameBudget(refreshRate: 60), 8, 5000), isFalse);
    });

    test('two slow windows running step down, one does not', () {
      final budget = FrameBudget(refreshRate: 60);
      expect(run(budget, 5, FrameBudget.warmUp), isFalse);
      expect(run(budget, 24, FrameBudget.windowSize), isFalse);
      expect(run(budget, 5, FrameBudget.windowSize), isFalse);
      expect(run(budget, 24, FrameBudget.windowSize), isFalse);
      expect(run(budget, 24, FrameBudget.windowSize), isTrue);
    });

    test('a phone far behind steps down after one window', () {
      final budget = FrameBudget(refreshRate: 60);
      expect(run(budget, 5, FrameBudget.warmUp), isFalse);
      expect(run(budget, 45, FrameBudget.windowSize), isTrue);
    });

    test('opening frames are not counted', () {
      final budget = FrameBudget(refreshRate: 60);
      expect(run(budget, 200, FrameBudget.warmUp), isFalse);
      expect(run(budget, 5, 1000), isFalse);
    });

    test('a fast screen does not turn smooth glass into paint', () {
      // 12 ms is a missed 120 Hz frame now and then, and still smooth.
      expect(run(FrameBudget(refreshRate: 120), 12, 5000), isFalse);
    });
  });

  test('a slow result is kept for a month and then measured again', () {
    final now = DateTime(2026, 6, 1);
    final stored = GlassQualityNotifier.encodeMeasured(GlassTier.frosted, now);
    GlassTier read(String? value, Duration later) =>
        GlassQualityNotifier.decodeMeasured(value, now.add(later));
    expect(read(stored, const Duration(days: 29)), GlassTier.frosted);
    expect(read(stored, const Duration(days: 31)), GlassTier.refractive);
    expect(read('nonsense', Duration.zero), GlassTier.refractive);
    expect(read(null, Duration.zero), GlassTier.refractive);
    expect(read('0|frosted|1', Duration.zero), GlassTier.refractive);
  });

  test('the glass choice is saved under its own key', () async {
    SharedPreferences.setMockInitialValues({});
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await container
        .read(glassQualityProvider.notifier)
        .choose(GlassQuality.simple);
    expect(container.read(glassQualityProvider).tier, GlassTier.painted);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('cc.glass_quality'), 'simple');
  });
}

class _Counter extends StatefulWidget {
  const _Counter();

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  int _count = 0;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: () => setState(() => _count++),
    child: Text('$_count'),
  );
}
