import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/tracking/domain/cycle_glance.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/cycle_prediction_service.dart';
import 'package:cyclecare/features/tracking/domain/insights_summary.dart';
import 'package:cyclecare/features/tracking/domain/life_stage.dart';
import 'package:flutter_test/flutter_test.dart';

// Review 3.1, finding 6: cycles begun on the pill, and cycles left out of the
// estimates, get no ovulation or fertile marks and are not averaged.
void main() {
  final today = DateTime(2026, 8, 20);
  final policy = resolveEstimatePolicy(
    goal: TrackingGoal.trackPeriods,
    pregnancyActive: false,
    postpartum: false,
    hormonalContraception: false,
    predictPeriods: true,
  );

  /// Newest first: today is day 10 of a cycle after [lengths].
  List<CycleEvent> periods(List<int> lengths, {Set<int> excluded = const {}}) {
    var start = addCalendarDays(today, -9);
    final events = [
      CycleEvent(
        id: 'p0',
        startDate: start,
        endDate: addCalendarDays(start, 4),
      ),
    ];
    for (final (i, length) in lengths.indexed) {
      start = addCalendarDays(start, -length);
      events.add(
        CycleEvent(
          id: 'p${i + 1}',
          startDate: start,
          endDate: addCalendarDays(start, 4),
          excludeFromPredictions: excluded.contains(i + 1),
        ),
      );
    }
    return events;
  }

  // Pill from 120 days ago until 40 days ago: the two cycles before the last
  // one started inside it.
  final events = periods(const [30, 28, 28, 28, 28, 30, 31]);
  final context = PredictionContext(
    hormonesFrom: addCalendarDays(today, -125),
    hormonesUntil: addCalendarDays(today, -45),
  );
  bool onPill(DateTime start) => context.onHormones(start);

  test('the span is read once, as the forecast reads it', () {
    final starts = [for (final e in events) calendarDay(e.startDate)];
    expect(starts.where(onPill), hasLength(3));
    expect(onPill(starts.first), isFalse);
  });

  test('My cycles places nothing in a cycle begun on the pill', () {
    final glance = CycleGlance.of(
      periods: events,
      today: today,
      policy: policy,
      lutealLength: 13,
      context: context,
    );
    for (final cycle in glance.cycles.skip(1)) {
      if (!onPill(cycle.start)) continue;
      expect(cycle.days, isNot(contains(GlanceDay.ovulation)));
      expect(cycle.days, isNot(contains(GlanceDay.fertile)));
    }
    // Only the natural ones are averaged: 30, 28, 30 and 31, not the pill's
    // three 28-day packs (all seven would give 29).
    expect(glance.usual.cycle, 30);
  });

  test('My cycles places nothing in a cycle left out of the estimates', () {
    final glance = CycleGlance.of(
      periods: periods(const [40, 28, 28], excluded: {1}),
      today: today,
      policy: policy,
      lutealLength: 13,
    );
    expect(glance.cycles[1].days, isNot(contains(GlanceDay.ovulation)));
    expect(glance.cycles[1].days, isNot(contains(GlanceDay.fertile)));
  });

  test('Insights counts no pill bleed and estimates no ovulation in it', () {
    final cycles = buildInsightCycles(
      events,
      const [],
      today,
      context: context,
    );
    for (final cycle in cycles.skip(1)) {
      if (!onPill(cycle.start)) continue;
      expect(cycle.hormonal, isTrue);
      expect(cycle.counts, isFalse);
      expect(cycle.estimatedOvulation(13), isNull);
    }
    expect(cycles.where((c) => c.hormonal), hasLength(3));
  });
}
