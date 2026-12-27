import 'dart:convert';

import 'package:cyclecare/features/self_care/domain/gentle_positions.dart';
import 'package:cyclecare/features/self_care/presentation/comfort_cards.dart';
import 'package:cyclecare/features/self_care/presentation/movement_screen.dart';
import 'package:cyclecare/features/self_care/presentation/self_care_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shots/shot_harness.dart';

void main() {
  setUpAll(loadShotFonts);

  Future<void> run(WidgetTester tester, double seconds) async {
    for (var i = 0; i < seconds * 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  String breath(WidgetTester tester) =>
      tester.widget<Text>(find.byKey(const ValueKey('movement-breath'))).data!;

  testWidgets('the positions follow each other on slow breaths', (
    tester,
  ) async {
    await pumpShotScreen(
      tester,
      const MovementScreen(),
      height: 1600,
      reducedMotion: false,
    );
    for (final position in GentlePosition.values) {
      expect(find.text(position.title), findsWidgets);
    }
    expect(find.textContaining('can help some people'), findsOneWidget);
    final toggle = find.byKey(const ValueKey('movement-toggle'));
    await tester.tap(toggle);
    await run(tester, 1);
    expect(breath(tester), 'Get comfortable');
    await run(tester, 6.5);
    expect(breath(tester), 'Breathe in');
    await run(tester, 4);
    expect(breath(tester), 'Breathe out');

    // Paused, the breath waits where it was.
    await tester.tap(toggle);
    await run(tester, 5);
    expect(find.text('Carry on'), findsOneWidget);
    await tester.tap(toggle);
    await run(tester, 1);
    expect(breath(tester), 'Breathe out');

    // The next one starts by itself.
    await run(tester, 57);
    expect(find.text(GentlePosition.childsPose.how), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('position-sideRest')));
    await run(tester, 68);
    expect(find.text('That is all four'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('breathing changes the words, not the page', (tester) async {
    await pumpShotScreen(
      tester,
      const SelfCareScreen(),
      height: 1600,
      reducedMotion: false,
    );
    await tester.tap(find.text('Box'));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('breathing-toggle')));
    await run(tester, 1);
    final card = tester.widget(find.byType(ComfortCard).first);
    await run(tester, 4);
    expect(find.text('Hold'), findsOneWidget);
    expect(
      identical(card, tester.widget(find.byType(ComfortCard).first)),
      isTrue,
      reason: 'the page was rebuilt while breathing',
    );
    await tester.tap(find.byKey(const ValueKey('breathing-toggle')));
    await run(tester, 1);
    expect(find.text('Start breathing'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('the positions are not offered after a pregnancy', (
    tester,
  ) async {
    final past = ShotSeed.today.subtract(const Duration(days: 10));
    for (final (prefs, offered) in [
      (ShotSeed.typical(), true),
      (
        {
          ...ShotSeed.empty(),
          'cc.life.postpartum_since': past.toIso8601String(),
          'cc.life.postpartum_birth': false,
        },
        false,
      ),
    ]) {
      await pumpShotScreen(
        tester,
        const SelfCareScreen(),
        prefs: prefs,
        height: 1600,
      );
      expect(
        find.byKey(const ValueKey('comfort-positions')),
        offered ? findsOneWidget : findsNothing,
        reason: jsonEncode(offered),
      );
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });
}
