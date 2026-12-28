// Found while trying out the web version: tapping the tab you are on goes back
// to its start, but a page pushed on top of it, such as All cycles, stayed.

import 'package:cyclecare/features/tracking/presentation/insights_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../journeys/robot.dart';
import '../shots/shot_harness.dart';

void main() {
  journey('the open tab closes the page on top of it', (tester) async {
    await Robot.launch(
      tester,
      route: '/insights',
      prefs: ShotSeed.typical(),
    );
    Navigator.of(tester.element(find.byType(InsightsScreen))).push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('On top')),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('On top'), findsOneWidget);
    await tester.tap(find.text('Insights').last);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('On top'), findsNothing);
  });
}
