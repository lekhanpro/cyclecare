import '../../../core/utils/date_helpers.dart';
import 'cycle_models.dart';
import 'cycle_prediction_service.dart';
import 'cycle_samples.dart';

class PredictionEvaluationPoint {
  const PredictionEvaluationPoint({
    required this.actualStart,
    required this.predictedStart,
    required this.trainingCycles,
    required this.cycleStart,
    this.predictedEarliest,
    this.predictedLatest,
  });
  final DateTime actualStart;

  /// The forecast's range, when it carried one.
  final DateTime? predictedEarliest;
  final DateTime? predictedLatest;

  /// True when the actual start fell inside the forecast range.
  bool? get withinRange =>
      predictedEarliest == null || predictedLatest == null
          ? null
          : !actualStart.isBefore(predictedEarliest!) &&
              !actualStart.isAfter(predictedLatest!);
  final DateTime predictedStart;
  final int trainingCycles;
  final DateTime cycleStart;
  int get errorDays => calendarDaysBetween(actualStart, predictedStart);
  int get absoluteErrorDays => errorDays.abs();
}

/// Walk-forward replay: forecast the next start at each prior recorded start,
/// using no later starts or later bleeding end dates. Current user exclusions
/// are retrospective annotations; this cannot reconstruct when they were set.
/// With `last`, only that many of the latest starts are forecast.
class PredictionEvaluation {
  const PredictionEvaluation(this.points);
  final List<PredictionEvaluationPoint> points;

  static PredictionEvaluation run({
    required List<CycleEvent> periods,
    required CyclePreferences preferences,
    DateTime? through,
    List<DailyLog> logs = const [],
    PredictionMethod method = PredictionMethod.skipAware,
    int? last,
  }) {
    final ordered = CycleSamples(
      periods,
      through: through,
    ).ordered.reversed.toList();
    final points = <PredictionEvaluationPoint>[];
    // Newest first, so asking for the last few stops there.
    for (var i = ordered.length - 1; i > 0; i--) {
      if (points.length == last) break;
      final origin = dateOnly(ordered[i - 1].startDate);
      // Exclusion describes the cycle being evaluated, not the target period.
      if (ordered[i - 1].excludeFromPredictions) continue;
      final history = ordered
          .take(i)
          .map(
            (event) => CycleEvent(
              id: event.id,
              startDate: event.startDate,
              endDate:
                  event.endDate != null &&
                      !dateOnly(event.endDate!).isAfter(origin)
                  ? event.endDate
                  : null,
              excludeFromPredictions: event.excludeFromPredictions,
              predictionExclusionReason: event.predictionExclusionReason,
            ),
          )
          .toList();
      final prediction = CyclePredictionService(method: method).buildPrediction(
        periods: history,
        preferences: preferences,
        referenceDate: origin,
        nextOnly: true,
        // Only logs available on the forecast day.
        logs: [
          for (final log in logs)
            if (!dateOnly(log.date).isAfter(origin)) log,
        ],
      );
      if (prediction == null) continue;
      points.add(
        PredictionEvaluationPoint(
          actualStart: dateOnly(ordered[i].startDate),
          predictedStart: prediction.nextPeriodStart,
          trainingCycles: prediction.cyclesTracked,
          cycleStart: origin,
          predictedEarliest: prediction.nextPeriodEarliest,
          predictedLatest: prediction.nextPeriodLatest,
        ),
      );
    }
    return PredictionEvaluation(List.unmodifiable(points.reversed));
  }

  double? get meanAbsoluteErrorDays => points.isEmpty
      ? null
      : points.fold<int>(0, (sum, point) => sum + point.absoluteErrorDays) /
            points.length;

  List<int> get _sortedAbsolute =>
      points.map((p) => p.absoluteErrorDays).toList()..sort();

  int? get medianAbsoluteErrorDays =>
      points.isEmpty ? null : _sortedAbsolute[points.length ~/ 2];

  int? get p90AbsoluteErrorDays => points.isEmpty
      ? null
      : _sortedAbsolute[((points.length - 1) * 0.9).floor()];

  /// Signed mean error: negative means forecasts tended to be early.
  double? get meanSignedErrorDays => points.isEmpty
      ? null
      : points.fold<int>(0, (sum, p) => sum + p.errorDays) / points.length;

  int withinDays(int days) =>
      points.where((p) => p.absoluteErrorDays <= days).length;

  /// Share of forecasts whose range held the actual start, over forecasts
  /// that carried a range.
  double? get rangeCoverage {
    final ranged = points.where((p) => p.withinRange != null).toList();
    if (ranged.isEmpty) return null;
    return ranged.where((p) => p.withinRange!).length / ranged.length;
  }
}
