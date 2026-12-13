import '../../../core/utils/date_helpers.dart';
import 'cycle_analytics.dart';
import 'cycle_models.dart';
import 'insights_extras.dart' show minCyclesForInsight;
import 'record_summaries.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Cycle story: a "year in review" over the person's own records
//
// Pure and deterministic: no Flutter, no I/O, no clock unless `reference` is
// left out. Everything is descriptive: counts and averages of what was
// recorded, each with the sample it came from. Nothing here predicts,
// diagnoses or turns a gap in logging into a finding.
// ─────────────────────────────────────────────────────────────────────────────

/// A summary of the last [CycleStory.months] months of records.
class CycleStory {
  const CycleStory({
    required this.from,
    required this.to,
    required this.months,
    required this.periodsStarted,
    required this.cyclesRecorded,
    required this.cyclesExcluded,
    required this.averageCycleLength,
    required this.periodLengthSamples,
    required this.averagePeriodLength,
    required this.topSymptoms,
    required this.symptomDays,
    required this.topMoods,
    required this.moodDays,
    required this.loggedDays,
    required this.longestStreak,
    required this.longestStreakStart,
    required this.mostCommonFlow,
    required this.mostCommonFlowDays,
    required this.flowDays,
  });

  /// First day of the window (inclusive, local date).
  final DateTime from;

  /// Last day of the window (inclusive): the reference date.
  final DateTime to;

  /// Length of the window in calendar months (12 by default).
  final int months;

  /// Recorded period starts inside the window, including ones excluded from
  /// forecasts.
  final int periodsStarted;

  /// Completed cycles that began inside the window and count towards
  /// analytics: 15–90 days long and not excluded from predictions. The
  /// in-progress cycle is never counted, because its length is not known.
  final int cyclesRecorded;

  /// Completed cycles that began inside the window but were excluded from
  /// predictions by the person. Not part of [averageCycleLength].
  final int cyclesExcluded;

  /// Mean length of the [cyclesRecorded] cycles, in days. Null when there
  /// are fewer than [minSamples] of them.
  final double? averageCycleLength;

  /// Periods inside the window with a recorded end (1–14 days, not excluded
  /// from predictions, not ending after [to]).
  final int periodLengthSamples;

  /// Mean bleeding days over [periodLengthSamples] periods. Null when there
  /// are fewer than [minSamples] of them.
  final double? averagePeriodLength;

  /// Up to three symptoms (built-in or custom), by the number of days they
  /// were logged. Labels as stored.
  final List<({String symptom, int count})> topSymptoms;

  /// Days with at least one symptom logged: the denominator of [topSymptoms].
  final int symptomDays;

  /// Up to three moods by the number of days they were logged; every mood of
  /// a multi-mood day counts. Labels as stored.
  final List<({String mood, int count})> topMoods;

  /// Days with at least one mood logged: the denominator of [topMoods].
  final int moodDays;

  /// Days in the window with at least one recorded observation.
  final int loggedDays;

  /// The longest run of consecutive [loggedDays] inside the window.
  final int longestStreak;

  /// First day of [longestStreak] (the earliest such run on a tie), or null
  /// when nothing was logged.
  final DateTime? longestStreakStart;

  /// The flow logged on the most days, ignoring explicit "None"; on a tie the
  /// lighter flow. Null when no flow was logged.
  final FlowIntensity? mostCommonFlow;

  /// Days [mostCommonFlow] was logged.
  final int mostCommonFlowDays;

  /// Days with a flow other than "None" logged: the denominator of
  /// [mostCommonFlowDays].
  final int flowDays;

  /// Fewest samples before an average is shown at all. The same threshold as
  /// the other cycle-level insights.
  static const int minSamples = minCyclesForInsight;

  /// How many symptoms and moods the story lists.
  static const int topCount = 3;

  /// False when the window holds no period starts and no logged days, so a
  /// screen can show an empty state instead of a row of zeroes.
  bool get hasData => periodsStarted > 0 || loggedDays > 0;
}

/// Builds the [CycleStory] for the [months] months ending on [reference]
/// (today when omitted). Records after [reference] are ignored, and when a
/// date holds more than one log the last one in [logs] is used.
CycleStory buildCycleStory({
  required List<CycleEvent> periods,
  required List<DailyLog> logs,
  CyclePreferences preferences = const CyclePreferences(),
  DateTime? reference,
  int months = 12,
}) {
  if (months < 1) throw ArgumentError.value(months, 'months', 'must be >= 1');
  final to = dateOnly(reference ?? DateTime.now());
  // The day after the same date [months] months earlier, clamped to that
  // month's length (29 Feb 2028 → from 1 Mar 2027).
  final anchor = DateTime(to.year, to.month - months);
  final anchorDays = DateTime(anchor.year, anchor.month + 1, 0).day;
  final from = DateTime(
    anchor.year,
    anchor.month,
    (to.day < anchorDays ? to.day : anchorDays) + 1,
  );
  bool inWindow(DateTime date) {
    final day = dateOnly(date);
    return !day.isBefore(from) && !day.isAfter(to);
  }

  // ── Cycles ─────────────────────────────────────────────────────────────────
  // Periods after the reference are dropped first so the story for a past
  // date does not depend on the clock.
  final known = [
    for (final period in periods)
      if (!dateOnly(period.startDate).isAfter(to)) period,
  ];
  final analytics = CycleAnalytics(
    periods: known,
    logs: const [],
    preferences: preferences,
  );
  final history = [
    for (final cycle in analytics.cycleHistory(includeExcluded: true))
      if (inWindow(cycle.start)) cycle,
  ];
  final included = [
    for (final cycle in history)
      if (!cycle.excludedFromPredictions) cycle,
  ];

  final periodLengths = <int>[];
  final starts = <DateTime>{};
  for (final period in known) {
    final start = dateOnly(period.startDate);
    // A duplicated start date is one period, counted once.
    if (!inWindow(start) || !starts.add(start)) continue;
    final end = period.endDate;
    if (end == null || period.excludeFromPredictions) continue;
    final last = dateOnly(end);
    if (last.isAfter(to)) continue;
    final length = calendarDays(start, last) + 1;
    if (length >= 1 && length <= 14) periodLengths.add(length);
  }

  double? mean(List<int> values) => values.length < CycleStory.minSamples
      ? null
      : values.reduce((a, b) => a + b) / values.length;

  // ── Daily logs ─────────────────────────────────────────────────────────────
  final byDay = <DateTime, DailyLog>{
    for (final log in logs)
      if (inWindow(log.date)) dateOnly(log.date): log,
  };
  final days = byDay.keys.toList()..sort();
  final dayLogs = [for (final day in days) byDay[day]!];
  final logged = [
    for (final day in days)
      if (byDay[day]!.hasObservations) day,
  ];

  var longest = 0;
  DateTime? longestStart;
  var run = 0;
  DateTime? runStart;
  DateTime? previous;
  for (final day in logged) {
    final continues = previous != null && calendarDays(previous, day) == 1;
    if (continues) {
      run++;
    } else {
      run = 1;
      runStart = day;
    }
    if (run > longest) {
      longest = run;
      longestStart = runStart;
    }
    previous = day;
  }

  final flowCounts = <FlowIntensity, int>{};
  for (final log in dayLogs) {
    final flow = log.flow;
    if (flow == null || flow == FlowIntensity.none) continue;
    flowCounts[flow] = (flowCounts[flow] ?? 0) + 1;
  }
  FlowIntensity? commonFlow;
  for (final flow in FlowIntensity.values) {
    final count = flowCounts[flow] ?? 0;
    if (count > (flowCounts[commonFlow] ?? 0)) commonFlow = flow;
  }

  return CycleStory(
    from: from,
    to: to,
    months: months,
    periodsStarted: starts.length,
    cyclesRecorded: included.length,
    cyclesExcluded: history.length - included.length,
    averageCycleLength: mean([for (final cycle in included) cycle.length]),
    periodLengthSamples: periodLengths.length,
    averagePeriodLength: mean(periodLengths),
    topSymptoms: symptomDayCounts(dayLogs).take(CycleStory.topCount).toList(),
    symptomDays: daysWithSymptoms(dayLogs),
    topMoods: moodDayCounts(dayLogs).take(CycleStory.topCount).toList(),
    moodDays: daysWithMood(dayLogs),
    loggedDays: logged.length,
    longestStreak: longest,
    longestStreakStart: longestStart,
    mostCommonFlow: commonFlow,
    mostCommonFlowDays: flowCounts[commonFlow] ?? 0,
    flowDays: flowCounts.values.fold(0, (sum, n) => sum + n),
  );
}
