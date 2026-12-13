// Home reads top to bottom as: today and the next-period range (the dial),
// the quick actions, today's check-in and water, this cycle's phase bar and
// windows, then how the estimate is made. The range and a confidence word are
// visible on the dial, never a bare percentage.
import 'package:cyclecare/core/router/app_router.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shots/shot_harness.dart';

double _top(WidgetTester tester, Finder finder) =>
    tester.getTopLeft(finder.first).dy;

void main() {
  testWidgets('Home sections follow the redesigned hierarchy', (tester) async {
    await pumpShotApp(tester, route: AppRoutes.home, height: 4200);

    final dial = find.byKey(const ValueKey('cycle-dial-forecast'));
    final logToday = find.text('Log today');
    final today = find.text('Today').hitTestable();
    final checkIn = find.byKey(const ValueKey('home-checkin-done')).evaluate().isEmpty
        ? find.byKey(const ValueKey('home-checkin-open'))
        : find.byKey(const ValueKey('home-checkin-done'));
    final water = find.byKey(const ValueKey('home-water-card'));
    final thisCycle = find.text('This cycle');
    final howMade = find.text('How this estimate is made');
    final week = find.text('Your week');

    for (final f in [dial, logToday, checkIn, water, thisCycle, howMade, week]) {
      expect(f, findsWidgets);
    }
    expect(today, findsWidgets);
    final order = [dial, logToday, checkIn, water, thisCycle, howMade, week]
        .map((f) => _top(tester, f))
        .toList();
    for (var i = 1; i < order.length; i++) {
      expect(order[i], greaterThan(order[i - 1]),
          reason: 'section $i should sit below section ${i - 1}');
    }
  });

  testWidgets('the dial shows the start range, most likely day and confidence',
      (tester) async {
    await pumpShotApp(tester, route: AppRoutes.home, height: 1600);
    expect(find.text('Next period likely starts'), findsOneWidget);
    expect(find.textContaining('Most likely'), findsOneWidget);
    expect(find.byKey(const ValueKey('cycle-dial-confidence')), findsOneWidget);
    expect(find.textContaining('%'), findsNothing);
  });
}
