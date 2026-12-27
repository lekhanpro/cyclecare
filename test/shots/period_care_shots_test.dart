// Period products, how heavy a period was, and the pain map.
// Run with --dart-define=SHOTS=true; writes build/shots/care-*.png.
import 'package:cyclecare/features/period_care/period_care.dart';
import 'package:cyclecare/features/period_care/presentation/heaviness_screen.dart';
import 'package:cyclecare/features/period_care/presentation/product_changes.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/period_care_seeds.dart';
import 'shot_harness.dart';

const _cards = Scaffold(
  backgroundColor: Colors.transparent,
  body: SingleChildScrollView(
    padding: EdgeInsets.fromLTRB(20, 60, 20, 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [PeriodProductsCard(bottomGap: 16), PainMapCard()],
    ),
  ),
);

void main() {
  Future<void> all(
    WidgetTester tester,
    String mode, {
    bool dark = false,
    double width = 390,
    double textScale = 1,
    double stretch = 1,
  }) async {
    Future<void> shot(
      Widget screen,
      String name,
      double height, {
      Map<String, Object>? prefs,
    }) async {
      // A fresh app each time, or the first records stay.
      await tester.pumpWidget(const SizedBox.shrink());
      await pumpShotScreen(
        tester,
        screen,
        prefs: prefs ?? periodCareSeed(),
        dark: dark,
        width: width,
        height: height * stretch,
        textScale: textScale,
      );
      expect(tester.takeException(), isNull);
      await captureShot(tester, 'care-$name-$mode');
    }

    await shot(const PeriodProductsScreen(), 'products', 1900);
    await shot(
      const PeriodProductsScreen(),
      'products-over',
      700,
      prefs: periodCareSeed(worn: const Duration(hours: 9)),
    );
    await shot(const HeavinessScreen(), 'heavy', 1500);
    await shot(const ProductChangesScreen(), 'changes', 900);
    await shot(_cards, 'cards', 620);
    await shot(_cards, 'cards-new', 620, prefs: ShotSeed.typical(cycleDay: 2));
    await shot(const PainMapScreen(), 'pain', 1500);
    await tester.tap(find.byKey(const ValueKey('place-lower_belly')));
    await settleShot(tester);
    await captureShot(tester, 'care-pain-chosen-$mode');
    await tester.tap(find.text('Look back'));
    await settleShot(tester);
    await captureShot(tester, 'care-pain-history-$mode');
  }

  testShot('light', (tester) => all(tester, 'light'));
  testShot('dark', (tester) => all(tester, 'dark', dark: true));
  testShot(
    '320 at 200%',
    (tester) => all(tester, '320', width: 320, textScale: 2, stretch: 2.2),
  );
}
