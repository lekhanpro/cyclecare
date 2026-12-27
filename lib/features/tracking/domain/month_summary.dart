import 'cycle_models.dart';
import 'record_summaries.dart';

/// Counts for one calendar month, shown in the strip above the grid.
///
/// Takes the same `statusFor` / `hasLogFor` the grid paints with, so the
/// numbers always match the cells on screen.
class MonthSummary {
  const MonthSummary({
    required this.periodDays,
    required this.predictedPeriodDays,
    required this.fertileDays,
    required this.loggedDays,
    required this.daysInMonth,
    this.moodDays = 0,
    this.topMoods = const [],
  });

  /// Recorded period days.
  final int periodDays;

  /// Forecast period days, kept apart from [periodDays] so an estimate is
  /// never counted as a record.
  final int predictedPeriodDays;

  /// Fertile window days, including the ovulation day inside it.
  final int fertileDays;
  final int loggedDays;
  final int daysInMonth;

  /// Days of the month with at least one mood recorded. 0 unless `logFor`
  /// was passed to [of].
  final int moodDays;

  /// Moods recorded this month, most days first, counting every mood of a
  /// multi-mood day once. Empty unless `logFor` was passed to [of].
  final List<({String mood, int count})> topMoods;

  /// [logFor] is optional: pass the day's log lookup to also get [moodDays]
  /// and [topMoods]. Without it the counts are exactly as before.
  static MonthSummary of(
    DateTime month, {
    required DayStatus Function(DateTime) statusFor,
    required bool Function(DateTime) hasLogFor,
    DailyLog? Function(DateTime)? logFor,
  }) {
    final days = DateTime(month.year, month.month + 1, 0).day;
    var period = 0, predicted = 0, fertile = 0, logged = 0;
    final monthLogs = <DailyLog>[];
    for (var d = 1; d <= days; d++) {
      final day = DateTime(month.year, month.month, d);
      final log = logFor?.call(day);
      if (log != null) monthLogs.add(log);
      switch (statusFor(day)) {
        case DayStatus.period:
          period++;
        case DayStatus.predictedPeriod:
          predicted++;
        case DayStatus.fertile:
        case DayStatus.fertilePossible:
        case DayStatus.ovulation:
          fertile++;
        case DayStatus.spotting:
        case DayStatus.pms:
        case DayStatus.normal:
          break;
      }
      if (hasLogFor(day)) logged++;
    }
    return MonthSummary(
      periodDays: period,
      predictedPeriodDays: predicted,
      fertileDays: fertile,
      loggedDays: logged,
      daysInMonth: days,
      moodDays: daysWithMood(monthLogs),
      topMoods: moodDayCounts(monthLogs),
    );
  }
}
