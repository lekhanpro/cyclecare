import 'package:cyclecare/features/tracking/presentation/home_hormone_chart.dart';
import 'package:cyclecare/features/tracking/presentation/home_screen.dart';
import 'package:cyclecare/features/tracking/presentation/insights_screen.dart';
import 'package:cyclecare/widgets/phase_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shots/shot_harness.dart';

void main() {
  testWidgets('Home leads with cycle and actions; explorer remains available', (
    tester,
  ) async {
    await pumpShotScreen(tester, const HomeScreen(), height: 5200);
    expect(find.text('How is today?'), findsOneWidget);
    expect(find.byType(PhaseBar), findsOneWidget);
    expect(find.byType(HormoneChart), findsNothing);
    expect(find.text('A general picture, not your levels'), findsOneWidget);
    await tester.tap(find.text('How hormones usually change'));
    await settleShot(tester);
    expect(find.byType(HormoneChart), findsOneWidget);
    expect(find.byKey(const ValueKey('hormone-range')), findsOneWidget);
    await tester.tap(find.text('Phases and dates'));
    await settleShot(tester);
    expect(
      find.byKey(const ValueKey('home-window-PMS window')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Insights answers every question on one page', (tester) async {
    await pumpShotScreen(tester, const InsightsScreen(), height: 9000);
    for (final title in [
      'Your cycles',
      'How regular they are',
      'How close estimates came',
      'Symptoms by cycle day',
      'Across your cycle',
      'Basal temperature',
      'Pain',
      'Your year in review',
      'Report for an appointment',
    ]) {
      // Some names are also in the row on top.
      expect(find.text(title), findsWidgets, reason: title);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('Insights wraps at 200% text', (tester) async {
    await pumpShotScreen(
      tester,
      const InsightsScreen(),
      width: 320,
      height: 14000,
      textScale: 2,
    );
    expect(tester.takeException(), isNull);
  });
}
