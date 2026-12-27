import '../../../core/utils/date_helpers.dart';
import '../application/cycle_tracker_controller.dart';
import '../domain/life_stage.dart';

// ─────────────────────────────────────────────────────────────────────────────
// What Home says
//
// One sentence, worked out in one place, so the ring, its spoken label and the
// buttons under it can never tell different stories. Pure, so every state has a
// test.
// ─────────────────────────────────────────────────────────────────────────────

enum HomeMoment {
  /// No period recorded yet.
  empty,

  /// A period is going on, or ended today.
  period,

  /// The next period, or the next fertile days, are ahead.
  ahead,

  /// The likely days have begun and nothing is recorded.
  due,

  /// Past the last likely day.
  late,

  /// Only the cycle day can be said: estimates are off or make no sense.
  countOnly,
}

class HomeStatus {
  const HomeStatus({
    required this.moment,
    required this.big,
    this.before,
    this.after,
    this.spoken,
    this.detail,
    this.cycleDay,
    this.canExplain = false,
  });

  final HomeMoment moment;

  /// The sentence in three parts; [big] is what the eye lands on.
  final String? before;
  final String big;
  final String? after;

  /// The sentence when joining the parts would not read naturally.
  final String? spoken;

  /// The range, or why there is none.
  final String? detail;
  final int? cycleDay;

  /// Whether there is an estimate behind [detail] to explain.
  final bool canExplain;

  String get sentence => spoken ?? [?before, big, ?after].join(' ');

  /// [fertile] false keeps the sentence to periods for someone who asked not to
  /// see fertile days for now.
  static HomeStatus of(
    CycleTrackerState data,
    EstimatePolicy policy, {
    bool fertile = true,
  }) {
    final today = data.today;
    final starts = [
      for (final period in data.periods)
        if (!calendarDay(period.startDate).isAfter(today)) period.startDate,
    ];
    // Counting days since a pregnancy ended as a "cycle" would be wrong, and
    // after a loss it would hurt. So would asking for a date.
    final paused = policy.stage == LifeStage.postpartum
        ? HomeStatus(
            moment: HomeMoment.countOnly,
            big: 'No estimates for now',
            detail: policy.explanation,
          )
        : null;
    if (starts.isEmpty) {
      return paused ??
          HomeStatus(
            moment: HomeMoment.empty,
            big: 'When did your last period start?',
            detail: policy.period
                ? 'That one date is enough for a first estimate.'
                : policy.explanation,
          );
    }
    final last = starts.reduce((a, b) => a.isAfter(b) ? a : b);
    final cycleDay = calendarDaysBetween(last, today) + 1;
    final forecast = policy.period ? data.prediction : null;
    final known = forecast != null && !forecast.isTimingUnknown;
    final range = known
        ? _range(forecast.periodRangeStart, forecast.periodRangeEnd)
        : null;

    final active = data.activePeriod;
    if (active != null) {
      return HomeStatus(
        moment: HomeMoment.period,
        before: active.endRecorded ? 'Period ended' : 'Period',
        big: active.endRecorded ? 'Today' : 'Day ${active.day}',
        spoken: active.endRecorded
            ? 'Period ended today'
            : 'Period day ${active.day}',
        detail: range == null ? null : 'Next estimated $range',
        cycleDay: cycleDay,
        canExplain: known,
      );
    }

    HomeStatus count(String? why, {bool explain = false}) => HomeStatus(
      moment: HomeMoment.countOnly,
      before: 'Cycle',
      big: 'Day $cycleDay',
      spoken: 'Cycle day $cycleDay',
      detail: why,
      cycleDay: cycleDay,
      canExplain: explain,
    );

    if (paused != null) return paused;
    if (forecast == null) return count(policy.explanation);
    if (!known) return count(forecast.timingUnknownReason, explain: true);

    if (forecast.isLate) {
      if (!policy.late) {
        // Late means nothing while cycles are changing, or follow a pack.
        return count(
          policy.stage == LifeStage.perimenopause
              ? 'Cycles often change length in perimenopause.'
              : null,
          explain: true,
        );
      }
      final days = forecast.daysLate;
      return HomeStatus(
        moment: HomeMoment.late,
        big: _days(days),
        after: 'later than expected',
        detail:
            'First estimated ${shortDate(forecast.originalPeriodStart ?? forecast.nextPeriodStart)}',
        cycleDay: cycleDay,
        canExplain: true,
      );
    }

    if (fertile &&
        policy.stage == LifeStage.tryingToConceive &&
        policy.fertility) {
      final first = forecast.likelyFertileStart ?? forecast.fertileWindowStart;
      final last = forecast.likelyFertileEnd ?? forecast.fertileWindowEnd;
      final possible = !today.isBefore(forecast.fertileWindowStart);
      final until = calendarDaysBetween(today, first);
      if (until > 0) {
        return HomeStatus(
          moment: HomeMoment.ahead,
          before: 'Most fertile days in about',
          big: _days(until),
          detail: possible
              ? 'You could be fertile already'
              : 'Estimated ${_range(first, last)}',
          cycleDay: cycleDay,
          canExplain: true,
        );
      }
      if (!today.isAfter(last)) {
        return HomeStatus(
          moment: HomeMoment.ahead,
          before: 'Estimated',
          big: 'Fertile days',
          spoken: 'You are in your estimated fertile days',
          detail: 'Most likely ${_range(first, last)}',
          cycleDay: cycleDay,
          canExplain: true,
        );
      }
      if (!today.isAfter(forecast.fertileWindowEnd)) {
        return HomeStatus(
          moment: HomeMoment.ahead,
          before: 'Could still be',
          big: 'Fertile',
          detail:
              'Possible until about ${shortDate(forecast.fertileWindowEnd)}',
          cycleDay: cycleDay,
          canExplain: true,
        );
      }
    }

    final until = calendarDaysBetween(today, forecast.nextPeriodStart);
    final original = forecast.originalPeriodStart;
    final due = until <= 0 || (original != null && today.isAfter(original));
    return HomeStatus(
      moment: due ? HomeMoment.due : HomeMoment.ahead,
      before: due ? 'Period likely' : 'Period in about',
      big: due ? 'Any day' : _days(until),
      spoken: due ? 'Period likely any day now' : null,
      detail: 'Estimated $range',
      cycleDay: cycleDay,
      canExplain: true,
    );
  }

  static String _days(int days) => '$days ${days == 1 ? 'day' : 'days'}';
}

/// "Dec 29 to Jan 2", "Jan 19 to 23", or one date when there is no range.
String _range(DateTime from, DateTime to) => isSameDate(from, to)
    ? 'around ${shortDate(from)}'
    : from.month == to.month && from.year == to.year
    ? '${shortDate(from)} to ${to.day}'
    : '${shortDate(from)} to ${shortDate(to)}';

/// The same, for any screen that shows an estimated range.
String estimatedRange(DateTime from, DateTime to) => _range(from, to);
