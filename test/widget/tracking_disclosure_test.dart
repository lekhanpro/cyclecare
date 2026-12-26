import 'package:cyclecare/features/tracking/presentation/home_hormone_chart.dart';
import 'package:cyclecare/features/tracking/presentation/home_screen.dart';
import 'package:cyclecare/features/tracking/presentation/insights_screen.dart';
import 'package:cyclecare/widgets/phase_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shots/shot_harness.dart';

void main() {
  testWidgets('Home shows the cycle, its phases and hormones with nothing to '
      'open', (tester) async {
    await pumpShotScreen(tester, const HomeScreen(), height: 5200);
    expect(find.text('Logged today'), findsOneWidget);
    expect(find.byType(PhaseBar), findsOneWidget);
    expect(find.byKey(const ValueKey('home-window-Luteal')), findsOneWidget);
    expect(find.byType(HormoneChart), findsOneWidget);
    expect(find.byKey(const ValueKey('hormone-range')), findsOneWidget);
    expect(find.text('A general picture, not your levels'), findsOneWidget);
    expect(find.byType(ExpansionTile), findsNothing);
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
      expect(find.text(title), findsAtLeast(1), reason: title);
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
