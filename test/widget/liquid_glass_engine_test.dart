// The glass system itself: which tier draws what, and what a tier may cost.

import 'package:cyclecare/core/theme/cyclecare_theme.dart';
import 'package:cyclecare/widgets/refractive_pane.dart';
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

  testWidgets('each tier reads the backdrop as often as it says', (
    tester,
  ) async {
    await tester.pumpWidget(_host(chrome, tier: GlassTier.solid));
    expect(find.byType(BackdropFilter), findsNothing);

    await tester.pumpWidget(_host(chrome, tier: GlassTier.painted));
    expect(find.byType(BackdropFilter), findsNothing);

    await tester.pumpWidget(_host(chrome));
    expect(find.byType(BackdropFilter), findsOneWidget);
    expect(find.byType(RefractivePane), findsNothing);

    await tester.pumpWidget(_host(chrome, tier: GlassTier.refractive));
    expect(find.byType(RefractivePane), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('reduce transparency wins over every tier', (tester) async {
    for (final tier in GlassTier.values) {
      await tester.pumpWidget(
        _host(chrome, tier: tier, reduceTransparency: true),
      );
      expect(find.byType(BackdropFilter), findsNothing, reason: tier.name);
      expect(find.byType(RefractivePane), findsNothing, reason: tier.name);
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
    expect(find.byType(BackdropFilter), findsNothing);
    expect(find.byType(RefractivePane), findsNothing);
  });

  testWidgets('a toast stays frosted on a phone that can refract', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showAppToast(context, message: 'Saved'),
            child: const Text('Save'),
          ),
        ),
        tier: GlassTier.refractive,
      ),
    );
    await tester.tap(find.text('Save'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Saved'), findsOneWidget);
    expect(find.byType(RefractivePane), findsNothing);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
  });

  testWidgets('a cluster shares one capture between its panes', (tester) async {
    Widget pair(GlassTier tier) => _host(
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
      tier: tier,
    );
    await tester.pumpWidget(pair(GlassTier.frosted));
    final keys = tester
        .widgetList<BackdropFilter>(find.byType(BackdropFilter))
        .map((w) => tester.element(find.byWidget(w)))
        .map((e) => BackdropGroup.of(e)?.backdropKey)
        .toSet();
    expect(keys, hasLength(1));
    expect(keys.single, isNotNull);

    await tester.pumpWidget(pair(GlassTier.refractive));
    expect(find.byType(RefractiveCluster), findsOneWidget);
    expect(find.byType(RefractivePane), findsNWidgets(2));
    expect(tester.takeException(), isNull);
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
      expect(resolve(GlassQuality.solid), GlassTier.solid);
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
        resolve(GlassQuality.solid, forced: GlassTier.frosted),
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

    test('opening frames are not counted', () {
      final budget = FrameBudget(refreshRate: 60);
      expect(run(budget, 200, FrameBudget.warmUp), isFalse);
      expect(run(budget, 5, 1000), isFalse);
    });

    test('a faster screen asks for faster frames', () {
      expect(
        FrameBudget(refreshRate: 120).limit,
        lessThan(FrameBudget(refreshRate: 60).limit),
      );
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
        .choose(GlassQuality.solid);
    expect(container.read(glassQualityProvider).tier, GlassTier.solid);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('cc.glass_quality'), 'solid');
  });
}
