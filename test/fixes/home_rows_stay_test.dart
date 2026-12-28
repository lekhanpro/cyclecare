// Found while trying out the web version: scrolling far down on Today and back
// left the week strip months away and "For you today" at its last card. The
// rows had taken the page's own stored position for theirs.

import 'package:cyclecare/widgets/week_strip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../journeys/robot.dart';
import '../shots/shot_harness.dart';

void main() {
  journey('the week strip is still on today after a long scroll', (
    tester,
  ) async {
    await Robot.launch(tester, prefs: ShotSeed.typical());
    final today = find.descendant(
      of: find.byType(WeekStrip),
      matching: find.text('Today'),
    );
    final before = tester.getCenter(today);
    final page = find.byKey(const PageStorageKey('home'));
    for (var i = 0; i < 8; i++) {
      await tester.drag(page, const Offset(0, -600));
      await tester.pump(const Duration(milliseconds: 600));
    }
    expect(find.byType(WeekStrip), findsNothing);
    for (var i = 0; i < 9; i++) {
      await tester.drag(page, const Offset(0, 600));
      await tester.pump(const Duration(milliseconds: 600));
    }
    await tester.pump(const Duration(seconds: 1));
    expect(tester.getCenter(today).dx, closeTo(before.dx, 1));
  });
}
