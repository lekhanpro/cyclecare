import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/tracking/domain/cycle_deviations.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/insights_extras.dart';
import 'package:cyclecare/features/tracking/domain/insights_summary.dart';
import 'package:cyclecare/features/tracking/presentation/insights_cycles.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shots/shot_harness.dart';

// Review 3.1, finding 12: the band and its judgement follow the checks.
void main() {
  final today = DateTime(2026, 9, 1);

  /// Finished cycles of [lengths], newest first, and the report on them.
  (List<CycleEvent>, List<InsightCycle>) history(List<int> lengths) {
    var start = addCalendarDays(today, -5);
    final periods = [
      CycleEvent(
        id: 'p0',
        startDate: start,
        endDate: addCalendarDays(start, 4),
      ),
    ];
    for (final (i, length) in lengths.indexed) {
      start = addCalendarDays(start, -length);
      periods.add(
        CycleEvent(
          id: 'p${i + 1}',
          startDate: start,
          endDate: addCalendarDays(start, 4),
        ),
      );
    }
    return (
      periods,
      [
        for (final c in buildInsightCycles(periods, const [], today))
          if (c.counts) c,
      ],
    );
  }

  Future<void> pump(
    WidgetTester tester,
    List<int> lengths, {
    int? age,
    DeviationSuppression suppression = DeviationSuppression.none,
  }) async {
    final (periods, cycles) = history(lengths);
    final sorted = [...lengths]..sort();
    await tester.runAsync(loadShotFonts);
    await pumpShotScreen(
      tester,
      Scaffold(
        body: SingleChildScrollView(
          child: RegularitySection(
            regularity: RegularityScore(
              bucket: Regularity.irregular,
              spreadDays: 5,
              shortest: sorted.first,
              longest: sorted.last,
              cycles: lengths.length,
            ),
            cycles: cycles,
            age: age,
            report: detectCycleDeviations(
              periods: periods,
              referenceDate: today,
              suppression: suppression,
              age: age,
            ),
          ),
        ),
      ),
      height: 1200,
    );
  }

  Future<void> end(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 5));
  }

  testWidgets('on a hormonal method: no band and no judgement', (tester) async {
    await pump(tester, const [
      25,
      40,
      28,
      33,
      26,
      38,
    ], suppression: DeviationSuppression.hormonalContraception);
    expect(find.textContaining('Usual range'), findsNothing);
    expect(find.textContaining('worth mentioning'), findsNothing);
    expect(find.textContaining('Cycle checks are paused'), findsOneWidget);
    await end(tester);
  });

  testWidgets('at 15: the 21 to 45 day wording, not the adult spread', (
    tester,
  ) async {
    await pump(tester, const [25, 40, 28, 33, 26, 38], age: 15);
    expect(find.text('Usual range at your age, 21 to 45 days'), findsOneWidget);
    expect(find.textContaining('7 to 9 days'), findsNothing);
    expect(find.textContaining('worth mentioning'), findsNothing);
    expect(find.textContaining('21 to 45 days is usual'), findsOneWidget);
    await end(tester);
  });

  testWidgets('an adult with a wide spread is still told', (tester) async {
    await pump(tester, const [25, 40, 28, 33, 26, 38]);
    expect(find.text('Usual range, 24 to 38 days'), findsOneWidget);
    expect(find.textContaining('worth mentioning'), findsOneWidget);
    await end(tester);
  });
}
