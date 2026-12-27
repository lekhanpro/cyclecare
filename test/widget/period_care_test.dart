import 'dart:convert';

import 'package:cyclecare/features/period_care/application/pain_map_controller.dart';
import 'package:cyclecare/features/period_care/application/period_products_controller.dart';
import 'package:cyclecare/features/period_care/period_care.dart';
import 'package:cyclecare/features/period_care/presentation/body_figure.dart';
import 'package:cyclecare/features/period_care/presentation/heaviness_screen.dart';
import 'package:cyclecare/features/period_care/presentation/product_changes.dart';
import 'package:cyclecare/features/pregnancy/data/json_record_store.dart';
import 'package:cyclecare/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shots/shot_harness.dart';
import '../support/period_care_seeds.dart';

void main() {
  setUpAll(loadShotFonts);

  ProviderContainer container(WidgetTester tester, Type screen) =>
      ProviderScope.containerOf(tester.element(find.byType(screen)));
  Finder key(String name) => find.byKey(ValueKey(name));
  Future<void> end(WidgetTester tester) =>
      tester.pumpWidget(const SizedBox.shrink());

  testWidgets('one tap logs a change, and how full it was can follow', (
    tester,
  ) async {
    await pumpShotScreen(
      tester,
      const PeriodProductsScreen(),
      prefs: periodCareSeed(remind: false),
      height: 2600,
    );
    expect(find.text('2 h 10 min'), findsOneWidget);
    expect(find.textContaining('toxic shock'), findsWidgets);
    await tester.tap(key('changed'));
    await settleShot(tester);
    expect(find.text('Just changed'), findsOneWidget);
    await tester.tap(key('fullness-full'));
    await settleShot(tester);
    PeriodProductsState state() => container(
      tester,
      PeriodProductsScreen,
    ).read(periodProductsProvider).requireValue;
    expect(state().lastEnded!.fullness, Fullness.full);
    expect(find.text('Very heavy bleeding can need help'), findsNothing);

    // Feeling faint shows the urgent advice at once.
    await tester.tap(key('wear-faint'));
    await settleShot(tester);
    expect(find.text('Very heavy bleeding can need help'), findsOneWidget);
    await end(tester);
  });

  testWidgets('a tampon past its time says to take it out', (tester) async {
    await pumpShotScreen(
      tester,
      const PeriodProductsScreen(),
      prefs: periodCareSeed(worn: const Duration(hours: 9)),
      height: 2600,
    );
    expect(find.textContaining('longer than 8 hours'), findsOneWidget);
    await tester.tap(find.text('It was out already'));
    await settleShot(tester);
    expect(find.textContaining('longer than 8 hours'), findsNothing);
    expect(find.text('Start with a tampon'), findsOneWidget);
    await end(tester);
  });

  testWidgets('the card for Today shows only when there is a use for it', (
    tester,
  ) async {
    Future<void> show(Map<String, Object> prefs) async {
      await end(tester);
      await pumpShotScreen(
        tester,
        const Scaffold(body: PeriodProductsCard()),
        prefs: prefs,
      );
    }

    await show(ShotSeed.typical());
    expect(key('period-products-card'), findsNothing);
    await show(ShotSeed.typical(cycleDay: 2));
    await tester.tap(key('start-pad'));
    await settleShot(tester);
    expect(find.text('Just changed'), findsOneWidget);
    // Out of a period, but still in.
    await show(periodCareSeed(cycleDay: 20));
    expect(find.text('2 h 10 min'), findsOneWidget);
    await end(tester);
  });

  testWidgets('a heavy period is worth telling a doctor', (tester) async {
    await pumpShotScreen(
      tester,
      const HeavinessScreen(),
      prefs: periodCareSeed(),
      height: 2600,
    );
    expect(find.text('Worth telling a doctor'), findsOneWidget);
    expect(find.text('Mention these too'), findsOneWidget);
    expect(find.textContaining('not a diagnosis'), findsOneWidget);
    await end(tester);
  });

  testWidgets('a change can be corrected and deleted', (tester) async {
    await pumpShotScreen(
      tester,
      const ProductChangesScreen(),
      prefs: periodCareSeed(),
      height: 1600,
    );
    int count() => container(
      tester,
      ProductChangesScreen,
    ).read(periodProductsProvider).requireValue.wears.length;
    final before = count();
    await tester.tap(key('wear0'));
    await settleShot(tester);
    await tester.ensureVisible(find.text('Delete this change'));
    await tester.pump();
    await tester.tap(find.text('Delete this change'));
    await settleShot(tester);
    expect(count(), before - 1);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Undo'));
    await settleShot(tester);
    expect(count(), before);
    await end(tester);
  });

  testWidgets('the report has the table and the picture', (tester) async {
    await pumpShotApp(
      tester,
      route: '/health-report',
      prefs: periodCareSeed(),
      height: 5000,
    );
    await tester.tap(find.text('Preview report'));
    await settleShot(tester);
    expect(find.text('Period products'), findsOneWidget);
    expect(find.text('Where it hurt'), findsOneWidget);
    expect(find.byType(BodyPair), findsOneWidget);
    expect(tester.takeException(), isNull);
    if (shotsEnabled) await captureShot(tester, 'care-report');
    await end(tester);
  });

  group('pain map', () {
    Map<String, PainMark> marks(WidgetTester tester) =>
        container(
          tester,
          PainMapScreen,
        ).read(painMapProvider).requireValue.firstOrNull?.marks ??
        const {};

    Offset at(WidgetTester tester, double x, double y) {
      final box = tester.getRect(key('body-canvas'));
      // The page is 200 wide and 430 tall.
      return box.topCenter +
          Offset((x - 100) * box.height / 430, y * box.height / 430);
    }

    testWidgets('a tap marks, taps make it stronger, then it is gone', (
      tester,
    ) async {
      await pumpShotScreen(tester, const PainMapScreen(), height: 1800);
      await tester.tapAt(at(tester, 100, 190));
      await settleShot(tester);
      expect(marks(tester)['lower_belly']!.strength, 2);
      await tester.tap(key('kind-dull'));
      await settleShot(tester);
      expect(marks(tester)['lower_belly']!.kinds, {PainKind.dull});
      await tester.tapAt(at(tester, 100, 190));
      await settleShot(tester);
      expect(marks(tester)['lower_belly']!.strength, 3);
      await tester.tapAt(at(tester, 100, 190));
      await settleShot(tester);
      expect(marks(tester), isEmpty);
      final stored = await const JsonRecordStore(
        PainMapNotifier.storageKey,
      ).read();
      expect(stored.data['maps'], isEmpty);
      await end(tester);
    });

    testWidgets('a finger held draws; a quick swipe scrolls', (tester) async {
      await pumpShotScreen(tester, const PainMapScreen(), height: 844);
      final top = tester.getTopLeft(key('body-canvas'));
      await tester.flingFrom(at(tester, 80, 250), const Offset(0, -160), 1500);
      await settleShot(tester);
      expect(tester.getTopLeft(key('body-canvas')).dy, lessThan(top.dy));
      expect(marks(tester), isEmpty);

      await end(tester);
      await pumpShotScreen(tester, const PainMapScreen(), height: 1000);
      final finger = await tester.startGesture(at(tester, 80, 250));
      await tester.pump(const Duration(milliseconds: 250));
      for (var y = 260.0; y < 350; y += 10) {
        await finger.moveTo(at(tester, 80, y));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await finger.up();
      await settleShot(tester);
      expect(
        marks(tester).keys,
        containsAll(['thigh_right', 'knee_right', 'shin_right']),
      );
      await end(tester);
    });

    testWidgets('every place is a control for a screen reader', (tester) async {
      final handle = tester.ensureSemantics();
      await pumpShotScreen(
        tester,
        const PainMapScreen(),
        prefs: periodCareSeed(),
        height: 1800,
      );
      expect(
        find.semantics.byPredicate(
          (node) =>
              node.label == 'Lower belly' &&
              node.value.contains('Strong, cramping'),
        ),
        findsOne,
      );
      handle.dispose();
      await end(tester);
    });

    testWidgets('pain in the chest leads to help', (tester) async {
      await pumpShotScreen(tester, const PainMapScreen(), height: 2600);
      await tester.tap(key('place-chest'));
      await settleShot(tester);
      expect(find.text('This needs emergency care'), findsOneWidget);
      await end(tester);
    });

    testWidgets('looks back by phase, and not in pregnancy', (tester) async {
      await pumpShotScreen(
        tester,
        const PainMapScreen(),
        prefs: periodCareSeed(),
        height: 2600,
      );
      await tester.tap(find.text('Look back'));
      await settleShot(tester);
      expect(find.text('Where it hurt most'), findsOneWidget);
      await tester.tap(key('phase-menstrual'));
      await settleShot(tester);
      expect(find.text('Head'), findsNothing);
      expect(find.byType(BodyPair), findsWidgets);
      await end(tester);

      final prefs = periodCareSeed();
      final preferences =
          jsonDecode(prefs['cyclecare.preferences.v1']! as String) as Map;
      preferences['goal'] = 'pregnancy';
      prefs['cyclecare.preferences.v1'] = jsonEncode(preferences);
      await pumpShotScreen(
        tester,
        const PainMapScreen(),
        prefs: prefs,
        height: 2600,
      );
      await tester.tap(find.text('Look back'));
      await settleShot(tester);
      expect(key('phase-menstrual'), findsNothing);
      expect(find.textContaining('stimated'), findsNothing);
      await end(tester);
    });

    testWidgets('the card says what is marked today', (tester) async {
      await pumpShotScreen(
        tester,
        const Scaffold(body: PainMapCard()),
        prefs: periodCareSeed(),
      );
      expect(find.textContaining('Lower belly (strong)'), findsOneWidget);
      expect(find.byType(AppCard), findsOneWidget);
      await end(tester);
    });
  });
}
