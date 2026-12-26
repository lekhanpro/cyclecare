import 'dart:math' as math;

import '../../../core/utils/calendar_day.dart';
import 'cycle_deviations.dart';
import 'cycle_models.dart';
import 'cycle_prediction_service.dart' show PredictionContext;
import 'cycle_samples.dart';
import 'life_stage.dart';

// ─────────────────────────────────────────────────────────────────────────────
// "My cycles" on Home
//
// Two averages from recorded cycles and the last three cycles day by day.
//
// [UsualLengths] is the one place that says how long cycles and periods are and
// whether that is usual. Today and Insights both read it, so they cannot
// disagree. The usual range comes from the deviation checks.
// ─────────────────────────────────────────────────────────────────────────────

enum UsualMark {
  usual('In the usual range'),
  shorter('Shorter than usual'),
  longer('Longer than usual'),

  /// The average is in the range, but the lengths behind it are far apart.
  varies('Varies more than usual'),

  /// The average is in the range, but too few cycles say how much they vary.
  notYet('Not enough cycles yet to say more');

  const UsualMark(this.label);
  final String label;

  /// With the [range] it was compared with, except where that is not the point.
  String within(String range) =>
      this == varies || this == notYet ? label : '$label, $range';
}

/// Average lengths from recorded cycles, and where they stand.
class UsualLengths {
  const UsualLengths({
    required this.finished,
    required this.cycle,
    required this.period,
    required this.cycleMark,
    required this.periodMark,
    required this.range,
  });

  /// [marks] is false when the person hid the pattern checks.
  factory UsualLengths.of({
    required List<CycleEvent> periods,
    required DateTime today,
    required EstimatePolicy policy,
    bool marks = true,
    int? age,
    PredictionContext context = const PredictionContext(),
  }) {
    final samples = CycleSamples(periods, through: today);
    // Bleeds on hormonal contraception are not cycles or periods to average.
    bool natural(CycleEvent event) =>
        !context.onHormones(calendarDay(event.startDate));
    final lengths = [
      for (final s in samples.included.where((s) => natural(s.event)).take(12))
        s.length,
    ];
    int? mean(List<int> values) => values.isEmpty
        ? null
        : (values.reduce((a, b) => a + b) / values.length).round();
    final cycle = mean(lengths);
    final period = mean([
      for (final event in samples.ordered.take(13))
        if (event.endDate case final end?
            when !event.excludeFromPredictions &&
                natural(event) &&
                !end.isAfter(today) &&
                !end.isBefore(event.startDate))
          calendarDaysBetween(event.startDate, end) + 1,
    ]);
    // Bleeds on hormones and after a pregnancy are not cycles to compare.
    final compare =
        marks &&
        policy.pause != EstimatePause.hormonal &&
        policy.stage != LifeStage.postpartum &&
        policy.stage != LifeStage.pregnant;
    final range = DeviationThresholds.usualCycleDays(age);
    return UsualLengths(
      finished: lengths.length,
      cycle: cycle,
      period: period,
      range: range,
      cycleMark: !compare || cycle == null || lengths.length < enough
          ? null
          : cycle < range.$1
          ? UsualMark.shorter
          : cycle > range.$2
          ? UsualMark.longer
          : _spreadMark(samples, natural, lengths, age),
      periodMark: !compare || period == null
          ? null
          : period > DeviationThresholds.notablePeriodDays
          ? UsualMark.longer
          : UsualMark.usual,
    );
  }

  /// Finished cycles an average needs before it is compared with anything.
  static const enough = 2;

  /// Cycles behind [cycle].
  final int finished;

  /// In days. Null until one is known.
  final int? cycle;
  final int? period;

  /// Null where the usual range does not apply, such as on hormones.
  final UsualMark? cycleMark;
  final UsualMark? periodMark;
  final (int, int) range;

  String? get cycleWords =>
      cycleMark?.within('${range.$1} to ${range.$2} days');
  String? get periodWords =>
      periodMark?.within('up to ${DeviationThresholds.notablePeriodDays} days');

  /// How much the cycles vary, from the irregular-cycles check itself, so
  /// Home, Insights and the pattern checks agree: "usual" only once that
  /// check has enough cycles and found nothing, "not yet" before.
  static UsualMark _spreadMark(
    CycleSamples samples,
    bool Function(CycleEvent) natural,
    List<int> newestFirst,
    int? age,
  ) {
    final check = checkIrregularCycles(
      CycleSamples([
        for (final event in samples.ordered)
          natural(event) ? event : event.copyWith(excludeFromPredictions: true),
      ]),
      age: age,
    );
    return switch (check.status) {
      DeviationStatus.notDetected => UsualMark.usual,
      DeviationStatus.detected ||
      DeviationStatus.worthNoting => UsualMark.varies,
      // Too few for the check, but lengths already far apart are said so.
      _ => _vary(newestFirst, age) ? UsualMark.varies : UsualMark.notYet,
    };
  }

  /// Three or more recent lengths further apart than is usually described as
  /// regular. In the first years of periods cycles are expected to vary.
  static bool _vary(List<int> newestFirst, int? age) {
    if (age != null && age < DeviationThresholds.teenAge) return false;
    final recent = newestFirst
        .take(DeviationThresholds.irregularCycles)
        .toList();
    return recent.length >= 3 &&
        recent.reduce(math.max) - recent.reduce(math.min) >
            DeviationThresholds.notableSpreadDays(age);
  }
}

/// What one day of a past or running cycle was.
enum GlanceDay {
  /// Recorded.
  period,
  plain,

  /// Estimated, and drawn as an outline.
  fertile,
  ovulation,
}

class GlanceCycle {
  const GlanceCycle({
    required this.start,
    required this.days,
    required this.running,
  });

  final DateTime start;
  final List<GlanceDay> days;

  /// Still going: [days] stops at today.
  final bool running;

  int get length => days.length;
}

class CycleGlance {
  const CycleGlance({required this.usual, required this.cycles});

  final UsualLengths usual;

  /// Newest first, the running one included.
  final List<GlanceCycle> cycles;

  bool get hasEnough => usual.finished >= UsualLengths.enough;

  static CycleGlance of({
    required List<CycleEvent> periods,
    required DateTime today,
    required EstimatePolicy policy,
    required int lutealLength,
    bool showFertile = true,
    bool showOvulation = true,
    bool marks = true,
    CyclePrediction? prediction,
    int? age,
    PredictionContext context = const PredictionContext(),
  }) {
    final samples = CycleSamples(periods, through: today);
    final fertility = policy.fertility && policy.phases;
    final cycles = <GlanceCycle>[];
    for (final (i, event) in samples.ordered.take(3).indexed) {
      final start = calendarDay(event.startDate);
      final running = i == 0;
      final length = running
          ? calendarDaysBetween(start, today) + 1
          : calendarDaysBetween(start, samples.ordered[i - 1].startDate);
      final bled = calendarDaysBetween(start, event.lastRecordedDay) + 1;
      // A past cycle is counted back from the period that ended it. A gap this
      // long probably hides a period, so nothing is placed in it.
      // Nothing is placed in a cycle left out of the estimates, or begun on
      // hormonal contraception, which stops or changes ovulation. The cycle
      // going on is the forecast's, which knows both.
      final egg =
          !fertility ||
              (!running &&
                  (event.excludeFromPredictions || context.onHormones(start)))
          ? null
          : running
          ? prediction == null ||
                    prediction.isTimingUnknown ||
                    prediction.isLate
                ? null
                : calendarDaysBetween(start, prediction.ovulationDate) + 1
          : length < 18 || length > 45
          ? null
          : length - lutealLength + 1;
      cycles.add(
        GlanceCycle(
          start: start,
          running: running,
          days: [
            for (var day = 1; day <= length; day++)
              if (day <= bled)
                GlanceDay.period
              else if (egg != null && day == egg && showOvulation)
                GlanceDay.ovulation
              else if (egg != null &&
                  showFertile &&
                  day <= egg &&
                  day >= egg - 5)
                GlanceDay.fertile
              else
                GlanceDay.plain,
          ],
        ),
      );
    }
    return CycleGlance(
      usual: UsualLengths.of(
        periods: periods,
        today: today,
        policy: policy,
        marks: marks,
        age: age,
        context: context,
      ),
      cycles: cycles,
    );
  }
}
