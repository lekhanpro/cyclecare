import 'package:cyclecare/features/modes/mode_screens.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shots/shot_harness.dart';
import '../support/home_seeds.dart';

// Sweep after review 3.1: the tracking-mode summary gave a date while late
// and when none can be estimated.
void main() {
  Future<void> pump(WidgetTester tester, int cycleDay) async {
    await tester.runAsync(loadShotFonts);
    await pumpShotScreen(
      tester,
      const ModeDashboardScreen(),
      prefs: homeSeed(cycleDay: cycleDay),
      height: 1600,
    );
  }

  Future<void> end(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 5));
  }

  testWidgets('an ordinary day gives the estimate', (tester) async {
    await pump(tester, 10);
    expect(find.textContaining('Estimated '), findsOneWidget);
    await end(tester);
  });

  testWidgets('late: called late, no new date', (tester) async {
    await pump(tester, 36);
    expect(find.text('Later than estimated.'), findsOneWidget);
    expect(find.textContaining('Estimated '), findsNothing);
    await end(tester);
  });

  testWidgets('timing unknown: no date', (tester) async {
    await pump(tester, 61);
    expect(find.textContaining('Estimated '), findsNothing);
    await end(tester);
  });
}
