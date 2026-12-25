import 'dart:math';

import '../../../core/utils/date_helpers.dart';
import 'cycle_analytics.dart';
import 'prediction_evaluation.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Extra insights
//
// Pure functions over CycleAnalytics, kept out of that file so each one can be
// read and tested on its own. Every result carries enough of its own inputs
// (sample sizes, the number behind a label) for the screen to explain itself
// rather than present a bare verdict.
// ─────────────────────────────────────────────────────────────────────────────

/// Minimum completed cycles before a cycle-level insight is shown at all.
const minCyclesForInsight = 3;

enum Regularity { veryRegular, regular, somewhatIrregular, irregular }

extension RegularityLabel on Regularity {
  String get label => switch (this) {
    Regularity.veryRegular => 'Very regular',
    Regularity.regular => 'Regular',
    Regularity.somewhatIrregular => 'Somewhat variable',
    Regularity.irregular => 'Variable',
  };
}

class RegularityScore {
  const RegularityScore({
    required this.bucket,
    required this.spreadDays,
    required this.shortest,
    required this.longest,
    required this.cycles,
  });

  final Regularity bucket;

  /// Standard deviation of cycle length, in days.
  final double spreadDays;
  final int shortest;
  final int longest;
  final int cycles;
}

/// Null below [minCyclesForInsight]. FIGO describes cycles as regular when the
/// shortest and longest differ by up to 7 days (ages 26 to 41) or up to 9 (18
/// to 25 and 42 to 45): Munro et al. 2018, doi.org/10.1002/ijgo.12666. The
/// labels stay soft because this is a pattern, not a finding.
///
/// [last] looks at the most recent cycles only, which is how someone is now.
RegularityScore? regularityScore(CycleAnalytics a, {int? last}) {
  final history = a.cycleHistory();
  final lengths = [
    for (final cycle in history.take(last ?? history.length)) cycle.length,
  ];
  if (lengths.length < minCyclesForInsight) return null;
  final mean = lengths.reduce((x, y) => x + y) / lengths.length;
  final sd = sqrt(
    lengths.map((l) => pow(l - mean, 2)).reduce((x, y) => x + y) /
        lengths.length,
  );
  final range = lengths.reduce(max) - lengths.reduce(min);
  final bucket = range <= 3
      ? Regularity.veryRegular
      : range <= 7
      ? Regularity.regular
      : range <= 9
      ? Regularity.somewhatIrregular
      : Regularity.irregular;
  return RegularityScore(
    bucket: bucket,
    spreadDays: sd,
    shortest: lengths.reduce(min),
    longest: lengths.reduce(max),
    cycles: lengths.length,
  );
}

class PredictionCheck {
  const PredictionCheck({
    required this.cycleStart,
    required this.predictedNext,
    required this.actualNext,
    this.withinRange,
  });

  final DateTime cycleStart;
  final DateTime predictedNext;
  final DateTime actualNext;

  /// Whether the period came inside the range shown. Null without a range.
  final bool? withinRange;

  /// Positive when the period came later than predicted.
  int get errorDays => calendarDaysBetween(predictedNext, actualNext);
}

class PredictionAccuracy {
  const PredictionAccuracy(this.checks);

  /// Oldest first.
  final List<PredictionCheck> checks;

  double get averageAbsoluteError => checks.isEmpty
      ? 0
      : checks.map((c) => c.errorDays.abs()).reduce((a, b) => a + b) /
            checks.length;

  int get insideRange => checks.where((c) => c.withinRange ?? false).length;
  int get withinTwoDays => checks.where((c) => c.errorDays.abs() <= 2).length;
}

/// Replays the actual on-device predictor with only earlier available starts.
/// Current preferences/exclusions are used because their edit history is not
/// stored; this is a retrospective check, not a saved historical forecast.
///
/// With [last], only that many recent periods are checked. A forecast learns
/// from recent cycles, so two years before the first check is enough history.
PredictionAccuracy? predictionAccuracy(CycleAnalytics a, {int? last}) {
  final periods = [...a.periods]
    ..sort((x, y) => y.startDate.compareTo(x.startDate));
  final kept = last == null ? periods : periods.take(last + 25).toList();
  final from = kept.isEmpty ? null : dateOnly(kept.last.startDate);
  final replay = PredictionEvaluation.run(
    periods: kept,
    preferences: a.preferences,
    logs: [
      for (final log in a.logs)
        if (from != null && !log.date.isBefore(from)) log,
    ],
  );
  final checks = [
    for (final point in replay.points)
      if (point.trainingCycles >= 2)
        PredictionCheck(
          cycleStart: point.cycleStart,
          predictedNext: point.predictedStart,
          actualNext: point.actualStart,
          withinRange: point.withinRange,
        ),
  ];
  if (checks.isEmpty) return null;
  return PredictionAccuracy(
    last == null || checks.length <= last
        ? checks
        : checks.sublist(checks.length - last),
  );
}
