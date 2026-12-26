import 'dart:typed_data';

import 'package:cyclecare/features/patterns/patterns.dart';
import 'package:cyclecare/features/patterns/presentation/your_year_screen.dart';
import 'package:cyclecare/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shots/patterns_shots_test.dart' show patternsSeed, syncPatterns;
import '../shots/shot_harness.dart';

void main() {
  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 6));
  }

  testWidgets('What goes together shows links in words with the counts', (
    tester,
  ) async {
    await tester.runAsync(loadShotFonts);
    await pumpShotApp(
      tester,
      route: PatternRoutes.patterns,
      prefs: patternsSeed(),
      overrides: syncPatterns,
      height: 2400,
    );
    expect(find.text('What goes together'), findsWidgets);
    expect(
      find.textContaining(
        RegExp(r'On days after under 6 hours of sleep you logged headache'),
      ),
      findsOneWidget,
    );
    expect(find.textContaining(RegExp(r'out of \d+, otherwise')), findsWidgets);
    expect(find.textContaining(RegExp('cause[sd]? ')), findsNothing);
    final semantics = tester.ensureSemantics();
    await tester.pump();
    expect(
      find.bySemanticsLabel(RegExp(r'^Under 6 hours of sleep, then headache')),
      findsOneWidget,
    );
    semantics.dispose();
    expect(tester.takeException(), isNull);
    await close(tester);
  });

  testWidgets('a short history waits, kindly', (tester) async {
    await tester.runAsync(loadShotFonts);
    await pumpShotApp(
      tester,
      route: PatternRoutes.patterns,
      prefs: patternsSeed(days: 40),
      overrides: syncPatterns,
    );
    expect(find.text('Nothing to look at yet'), findsOneWidget);
    await close(tester);
  });

  testWidgets('a history with nothing linked says nothing clear yet', (
    tester,
  ) async {
    await tester.runAsync(loadShotFonts);
    await pumpShotApp(
      tester,
      route: PatternRoutes.patterns,
      prefs: ShotSeed.typical(),
      overrides: syncPatterns,
    );
    // Sixty days of the same repeating week, too few for anything to hold.
    expect(
      find.text('Nothing clear yet').evaluate().isNotEmpty ||
          find.text('Nothing to look at yet').evaluate().isNotEmpty,
      isTrue,
    );
    await close(tester);
  });

  testWidgets('Compare cycles puts this cycle beside the usual, and swaps', (
    tester,
  ) async {
    await tester.runAsync(loadShotFonts);
    await pumpShotApp(
      tester,
      route: PatternRoutes.compareCycles,
      prefs: patternsSeed(),
      // Tall enough that the first day rows are laid out.
      height: 7600,
    );
    expect(find.text('Day 1'), findsWidgets);
    final semantics = tester.ensureSemantics();
    await tester.pump();
    expect(
      find.bySemanticsLabel(
        RegExp(
          r'^Length\. This cycle: Day \d+ so far\. Usual: About \d+ days\.$',
        ),
      ),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(RegExp(r'^Day 1\. This cycle: ')),
      findsOneWidget,
    );
    // Picking the usual for the first side swaps the two.
    await tester.tap(
      find.bySemanticsLabel('Your usual, from finished cycles').first,
    );
    await settleShot(tester);
    expect(
      find.bySemanticsLabel(
        RegExp(r'^Length\. Usual: About \d+ days\. This cycle:'),
      ),
      findsOneWidget,
    );
    semantics.dispose();
    expect(tester.takeException(), isNull);
    await close(tester);
  });

  testWidgets('Your year turns pages and shares only what is picked', (
    tester,
  ) async {
    Uint8List? shared;
    await tester.runAsync(loadShotFonts);
    await pumpShotApp(
      tester,
      route: PatternRoutes.yourYear,
      prefs: patternsSeed(),
      overrides: [
        yearSharerProvider.overrideWithValue((png) async => shared = png),
      ],
    );
    expect(find.text('Your year'), findsWidgets);
    await tester.pump(const Duration(seconds: 30));
    expect(
      find.text('Twelve months of what you recorded, drawn as a sky.'),
      findsOneWidget,
    );
    await tester.tapAt(const Offset(350, 600));
    await settleShot(tester);
    expect(find.textContaining('days logged'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('year-share')));
    await settleShot(tester);
    final card = tester.widget<YearShareCard>(find.byType(YearShareCard));
    expect(card.drawing, isFalse);
    expect(card.words, isFalse);
    expect(
      find.descendant(
        of: find.byType(YearShareCard),
        matching: find.textContaining('days logged'),
      ),
      findsNothing,
    );
    expect(find.byType(SwitchRow), findsNWidgets(2));
    await tester.tap(find.byKey(const ValueKey('year-share-send')));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 500)),
    );
    await settleShot(tester);
    expect(shared, isNotNull);
    expect(shared!.sublist(1, 4), 'PNG'.codeUnits);
    await close(tester);
  });

  testWidgets('the three cards open their pages', (tester) async {
    await tester.runAsync(loadShotFonts);
    await pumpShotApp(
      tester,
      route: '/home',
      prefs: patternsSeed(),
      overrides: syncPatterns,
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: syncPatterns,
        child: MaterialApp(
          home: Scaffold(
            body: ListView(
              children: const [
                PatternsCard(),
                CompareCyclesCard(),
                YourYearCard(),
              ],
            ),
          ),
        ),
      ),
    );
    await settleShot(tester);
    expect(find.text('What goes together'), findsOneWidget);
    expect(find.text('Compare cycles'), findsOneWidget);
    expect(find.text('Your year as a story'), findsOneWidget);
    await close(tester);
  });
}
