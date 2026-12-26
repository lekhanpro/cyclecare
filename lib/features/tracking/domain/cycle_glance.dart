import '../../../core/utils/calendar_day.dart';
import 'cycle_deviations.dart';
import 'cycle_models.dart';
import 'cycle_samples.dart';
import 'life_stage.dart';

// ─────────────────────────────────────────────────────────────────────────────
// "My cycles" on Home
//
// Two averages from recorded cycles and the last three cycles day by day. The
// usual range comes from the deviation checks, so no screen can quote another.
// ─────────────────────────────────────────────────────────────────────────────

enum UsualMark {
  usual('In the usual range'),
  shorter('Shorter than usual'),
  longer('Longer than usual');

  const UsualMark(this.label);
  final String label;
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
  const CycleGlance({
    required this.finished,
    required this.averageCycle,
    required this.averagePeriod,
    required this.cycleMark,
    required this.periodMark,
    required this.usualCycle,
    required this.cycles,
  });

  /// Finished cycles behind [averageCycle].
  final int finished;
  final int? averageCycle;
  final int? averagePeriod;

  /// Null where the usual range does not apply, such as on hormones.
  final UsualMark? cycleMark;
  final UsualMark? periodMark;
  final (int, int) usualCycle;

  /// Newest first, the running one included.
  final List<GlanceCycle> cycles;

  bool get hasEnough => finished >= 2;

  static CycleGlance of({
    required List<CycleEvent> periods,
    required DateTime today,
    required EstimatePolicy policy,
    required int lutealLength,
    bool showFertile = true,
    bool showOvulation = true,
    CyclePrediction? prediction,
    int? age,
  }) {
    final samples = CycleSamples(periods, through: today);
    final recent = samples.included.take(12).toList();
    int? mean(Iterable<int> values) => values.isEmpty
        ? null
        : (values.reduce((a, b) => a + b) / values.length).round();
    final cycle = mean(recent.map((s) => s.length));
    final period = mean([
      for (final event in samples.ordered.take(13))
        if (event.endDate case final end?
            when !event.excludeFromPredictions &&
                !end.isAfter(today) &&
                !end.isBefore(event.startDate))
          calendarDaysBetween(event.startDate, end) + 1,
    ]);
    final usual = DeviationThresholds.usualCycleDays(age);
    // Bleeds on hormones and after a pregnancy are not cycles to compare.
    final compare =
        policy.pause != EstimatePause.hormonal &&
        policy.stage != LifeStage.postpartum &&
        policy.stage != LifeStage.pregnant;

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
      final egg = !fertility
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
      finished: recent.length,
      averageCycle: cycle,
      averagePeriod: period,
      cycleMark: !compare || cycle == null
          ? null
          : cycle < usual.$1
          ? UsualMark.shorter
          : cycle > usual.$2
          ? UsualMark.longer
          : UsualMark.usual,
      periodMark: !compare || period == null
          ? null
          : period > DeviationThresholds.notablePeriodDays
          ? UsualMark.longer
          : UsualMark.usual,
      usualCycle: usual,
      cycles: cycles,
    );
  }
}
