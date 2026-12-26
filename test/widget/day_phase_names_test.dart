import 'package:cyclecare/core/router/app_router.dart';
import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/presentation/calendar_day_sheet.dart';
import 'package:cyclecare/features/tracking/presentation/log_header.dart';
import 'package:cyclecare/widgets/week_strip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shots/shot_harness.dart';
import '../support/home_seeds.dart';
import '../support/seeded_container.dart';

// Review 3.1, finding 9: the day panel and the ring name a phase only where
// Home would.
void main() {
  final today = ShotSeed.today;

  /// Every day of the cycle going on, from its first day to [ahead] days on.
  List<DateTime> cycleDays(int cycleDay, {int ahead = 10}) => [
    for (var d = 1 - cycleDay; d <= ahead; d++) addCalendarDays(today, d),
  ];

  group('phase names in the day panel', () {
    testWidgets('with everything on, ovulation is named somewhere', (
      tester,
    ) async {
      final container = await seededContainer(tester, homeSeed(cycleDay: 8));
      final place = container.read(dayPlaceProvider);
      expect(
        cycleDays(8).map((d) => place(d)?.phase),
        contains(CyclePhase.ovulation),
      );
    });

    for (final (name, extra) in [
      ('the fertile window is off', {'cc.show_fertile': false}),
      ('the ovulation day is hidden', {'cc.show_ovulation': false}),
    ]) {
      testWidgets('no ovulation when $name', (tester) async {
        final container = await seededContainer(
          tester,
          homeSeed(cycleDay: 8, extra: extra),
        );
        final place = container.read(dayPlaceProvider);
        final phases = cycleDays(8).map((d) => place(d)?.phase).toList();
        expect(phases, isNot(contains(CyclePhase.ovulation)));
        expect(phases, contains(CyclePhase.follicular));
        final marked = container.read(markedStatusProvider);
        expect(cycleDays(8).map(marked), isNot(contains(DayStatus.ovulation)));
      });
    }

    testWidgets('no phase in the current cycle while the period is late', (
      tester,
    ) async {
      final container = await seededContainer(tester, homeSeed(cycleDay: 35));
      final place = container.read(dayPlaceProvider);
      for (final day in cycleDays(35, ahead: 0)) {
        expect(place(day)?.phase, isNull, reason: '$day');
        expect(place(day)?.cycleDay, isNotNull);
      }
      // A finished cycle still has its phases.
      expect(place(addCalendarDays(today, -40))?.phase, isNotNull);
    });

    testWidgets('the panel says so in words', (tester) async {
      await tester.runAsync(loadShotFonts);
      await pumpShotScreen(
        tester,
        Scaffold(
          body: DayPanel(day: today, onAction: (_) {}),
        ),
        prefs: homeSeed(cycleDay: 35),
      );
      expect(find.text('Cycle day 35'), findsOneWidget);
      expect(find.textContaining('(estimated)'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 5));
    });
  });

  testWidgets('the Home ring does not name a hidden ovulation day', (
    tester,
  ) async {
    await tester.runAsync(loadShotFonts);
    final prefs = homeSeed(cycleDay: 8, extra: {'cc.show_ovulation': false});
    final container = await seededContainer(tester, prefs);
    final withOvulation = await seededContainer(tester, homeSeed(cycleDay: 8));
    final place = withOvulation.read(dayPlaceProvider);
    final egg = cycleDays(
      8,
    ).firstWhere((d) => place(d)?.phase == CyclePhase.ovulation);

    await pumpShotApp(tester, route: AppRoutes.home, prefs: prefs);
    tester.widget<WeekStrip>(find.byType(WeekStrip)).onSelected(egg);
    await settleShot(tester);
    expect(find.text('Estimated ovulation'), findsNothing);
    expect(find.text('Estimated fertile day'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 7));
  });

  // Sweep after review 3.1: the log's week strip used the raw statuses.
  testWidgets('the log week strip marks no fertile day while late', (
    tester,
  ) async {
    await tester.runAsync(loadShotFonts);
    await pumpShotApp(
      tester,
      route: AppRoutes.log,
      prefs: homeSeed(cycleDay: 36, extra: {'cc.show_ovulation': false}),
    );
    final statusFor = tester
        .widget<LogWeekStrip>(find.byType(LogWeekStrip))
        .statusFor;
    for (final day in cycleDays(36, ahead: 0)) {
      expect(statusFor(day), isNot(DayStatus.ovulation), reason: '$day');
      expect(statusFor(day), isNot(DayStatus.fertile), reason: '$day');
    }
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 7));
  });
}
