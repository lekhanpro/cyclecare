import 'dart:math';

import '../../../core/utils/date_helpers.dart';
import 'cycle_models.dart';
import 'cycle_samples.dart';
import 'ovulation_signals.dart';

/// How the next cycle length is estimated from history.
enum PredictionMethod {
  /// The estimator used up to v2.3: a linearly recency-weighted mean of every
  /// included cycle, no outlier handling, no interval. Kept for the
  /// historical-replay comparison in docs/prediction-evaluation.md.
  legacyWeightedMean,

  /// v2.4: a recency-weighted median of the last 12 included cycles after
  /// trimming outliers, with an 80% prediction interval from the person's own
  /// variability, fused with a current-cycle LH or temperature signal when
  /// one exists.
  robustRange,
}

/// Local, explainable cycle forecasts.
///
/// Evidence the design rests on (full citations in
/// docs/prediction-evaluation.md):
///  • Cycle length varies widely between and within people: mean 29.3 days,
///    only about 13% of cycles exactly 28 (Bull et al. 2019); over half of
///    users' cycles vary by 5 or more days (Soumpasis et al. 2020). So the
///    next period is a range, not a date.
///  • The variation is mostly follicular; the luteal phase is steadier
///    (12.4 ± 2.4 d; 12.77 ± 1.86 d). So a dated ovulation signal plus the
///    luteal length predicts the period better than the calendar alone.
///  • Only about 30% of people have a fertile window inside days 10-17
///    (Wilcox et al. 2000). So the fertile window widens with uncertainty.
///
/// Nothing here is a probability of pregnancy or a contraception rule.
class CyclePredictionService {
  const CyclePredictionService({this.method = PredictionMethod.robustRange});

  final PredictionMethod method;

  /// The z value for a two-sided 80% normal interval.
  static const double _z80 = 1.2816;

  /// How many recent cycles inform the estimate. Older history is still
  /// shown everywhere; it just stops steering the forecast.
  static const int _recentCycles = 12;

  CyclePrediction? buildPrediction({
    required List<CycleEvent> periods,
    required CyclePreferences preferences,
    DateTime? referenceDate,
    List<DailyLog> logs = const [],
  }) {
    final today = dateOnly(referenceDate ?? DateTime.now());
    final samples = CycleSamples(periods, through: today);
    final ordered = samples.ordered;
    if (ordered.isEmpty) {
      return null;
    }

    // Newest first.
    final cycleLengths =
        samples.included.map((sample) => sample.length).toList();

    final estimate = method == PredictionMethod.legacyWeightedMean
        ? _legacyEstimate(cycleLengths, preferences.averageCycleLength)
        : estimateCycleLength(cycleLengths, preferences.averageCycleLength);

    final averageCycleLength = estimate.length;
    final averagePeriodLength = _averagePeriodLength(
      ordered
          .where(
            (event) =>
                !event.excludeFromPredictions &&
                (event.endDate == null ||
                    !dateOnly(event.endDate!).isAfter(today)),
          )
          .toList(),
      preferences.averagePeriodLength,
    );

    final legacy = method == PredictionMethod.legacyWeightedMean;
    final luteal = legacy
        ? LutealEstimate(
            days: preferences.lutealPhaseLength,
            source: preferences.lutealPhaseLengthChosen
                ? LutealSource.yourSetting
                : LutealSource.typical,
            observations: 0,
            spreadDays: 2,
          )
        : estimateLutealLength(
            preferences: preferences,
            periods: periods,
            logs: logs,
            through: today,
          );

    final lastStart = dateOnly(ordered.first.startDate);

    // ── Next period: calendar estimate, optionally fused with a signal ──────
    var currentLength = averageCycleLength.toDouble();
    var sigma = estimate.sigma;
    var ovulationSource = OvulationSource.calendar;
    DateTime? signalOvulation;

    if (!legacy) {
      final current = estimateOvulations(
        periods: periods,
        logs: logs,
        through: today,
      ).where((e) => e.cycleStart == lastStart && !e.isComplete);
      if (current.isNotEmpty) {
        final signal = current.first;
        final signalLength =
            signal.date.difference(lastStart).inDays + luteal.days.toDouble();
        // A signal dates ovulation to about ±1 day; the luteal length adds
        // its own spread. Both are far steadier than the follicular phase.
        final signalSigma =
            sqrt(luteal.spreadDays * luteal.spreadDays + 1.0);
        if (signalLength >= 15 && signalLength <= 90) {
          final wCal = 1 / (sigma * sigma);
          final wSig = 1 / (signalSigma * signalSigma);
          currentLength =
              (currentLength * wCal + signalLength * wSig) / (wCal + wSig);
          sigma = sqrt(1 / (wCal + wSig));
          ovulationSource = signal.source;
          signalOvulation = signal.date;
        }
      }
    }

    final currentCycleLength = currentLength.round().clamp(15, 90);
    final rangeDays = legacy
        ? 0
        : max(
            ovulationSource == OvulationSource.calendar &&
                    estimate.cyclesUsed < 6
                ? 2
                : 1,
            (_z80 * sigma).ceil(),
          ).clamp(1, 10);

    final expectedPeriodStart = _addDays(lastStart, currentCycleLength);
    final nextPeriodStart = expectedPeriodStart;
    final isLate = today.isAfter(expectedPeriodStart);

    final nextPeriodEnd = _addDays(nextPeriodStart, averagePeriodLength - 1);

    // ── Ovulation and the fertile window ────────────────────────────────────
    final ovulationDate =
        signalOvulation ?? _addDays(nextPeriodStart, -luteal.days);
    // Six days, the five before ovulation and the day itself (Wilcox 1995;
    // Apple's window), widened on both sides by how unsure the ovulation day
    // is. A dated signal needs no widening.
    final ovulationSigma = signalOvulation != null
        ? 1.0
        : sqrt(sigma * sigma + luteal.spreadDays * luteal.spreadDays);
    final widen =
        legacy ? 0 : ((_z80 * ovulationSigma).round() - 2).clamp(0, 3);
    final fertileStart = _addDays(ovulationDate, -5 - widen);
    final fertileEnd = legacy
        ? _addDays(ovulationDate, 1)
        : _addDays(ovulationDate, widen);

    final cycleDay = today.difference(lastStart).inDays + 1;
    final ovulationCycleDay = ovulationDate.difference(lastStart).inDays + 1;
    final phase = _phaseFor(
      cycleDay: cycleDay,
      periodLength: averagePeriodLength,
      ovulationDay: ovulationCycleDay,
    );
    final stdDev = _standardDeviation(cycleLengths);
    final variabilityScore = (1 - (stdDev / 12)).clamp(0.05, 1).toDouble();
    final sampleScore = (cycleLengths.length / 6).clamp(0.25, 1).toDouble();
    final daysLate = isLate ? today.difference(expectedPeriodStart).inDays : 0;

    // The premenstrual window: the days immediately before bleeding starts,
    // when symptoms cluster. Five days is the common clinical framing for
    // PMS onset and it matches what most trackers surface.
    final pmsStart = _addDays(nextPeriodStart, -_pmsWindowDays);
    final pmsEnd = _addDays(nextPeriodStart, -1);

    return CyclePrediction(
      nextPeriodStart: nextPeriodStart,
      nextPeriodEnd: nextPeriodEnd,
      ovulationDate: ovulationDate,
      fertileWindowStart: fertileStart,
      fertileWindowEnd: fertileEnd,
      averageCycleLength: averageCycleLength,
      averagePeriodLength: averagePeriodLength,
      confidence: (variabilityScore * 0.7 + sampleScore * 0.3)
          .clamp(0.1, 0.99)
          .toDouble(),
      isIrregular: stdDev >= 4.5,
      cycleDay: cycleDay < 1 ? 1 : cycleDay,
      daysUntilPeriod: isLate ? 0 : nextPeriodStart.difference(today).inDays,
      phase: phase,
      isLate: isLate,
      daysLate: daysLate,
      pmsWindowStart: pmsStart,
      pmsWindowEnd: pmsEnd,
      cycleLengthVariation: stdDev,
      cyclesTracked: cycleLengths.length,
      excludedCycles: samples.completed
          .where((sample) => sample.event.excludeFromPredictions)
          .length,
      shortestCycle: cycleLengths.isEmpty
          ? null
          : cycleLengths.reduce((a, b) => a < b ? a : b),
      longestCycle: cycleLengths.isEmpty
          ? null
          : cycleLengths.reduce((a, b) => a > b ? a : b),
      upcomingCycles: _buildForecast(
        firstPeriodStart: nextPeriodStart,
        cycleLength: averageCycleLength,
        periodLength: averagePeriodLength,
        lutealLength: luteal.days,
        firstRangeDays: rangeDays,
        cycleSigma: estimate.sigma,
        widenFertile: !legacy,
        lutealSpread: luteal.spreadDays,
      ),
      nextPeriodEarliest:
          legacy ? null : _addDays(nextPeriodStart, -rangeDays),
      nextPeriodLatest: legacy ? null : _addDays(nextPeriodStart, rangeDays),
      periodRangeDays: rangeDays,
      lutealLength: luteal.days,
      lutealSource: luteal.source,
      lutealObservations: luteal.observations,
      ovulationSource: ovulationSource,
      currentCycleLength: currentCycleLength,
      cyclesUsed: estimate.cyclesUsed,
      outlierCycles: estimate.outliers,
    );
  }

  /// Days before the period that count as the premenstrual window.
  static const _pmsWindowDays = 5;

  /// How many cycles ahead to project.
  ///
  /// Three is a deliberate ceiling. Each projection compounds the error of the
  /// estimate (the range grows with √k), so a twelve-month forecast would look
  /// authoritative while being close to fiction.
  static const _forecastCycles = 3;

  List<CycleForecast> _buildForecast({
    required DateTime firstPeriodStart,
    required int cycleLength,
    required int periodLength,
    required int lutealLength,
    required int firstRangeDays,
    required double cycleSigma,
    required bool widenFertile,
    required double lutealSpread,
  }) {
    final forecasts = <CycleForecast>[];

    for (var i = 0; i < _forecastCycles; i++) {
      final start = _addDays(firstPeriodStart, cycleLength * i);
      final nextStart = _addDays(start, cycleLength);
      final ovulation = _addDays(nextStart, -lutealLength);
      // Each further cycle adds its own length uncertainty.
      final range = i == 0
          ? firstRangeDays
          : widenFertile
              ? max(
                  firstRangeDays,
                  (_z80 * cycleSigma * sqrt(i + 1.0)).ceil(),
                ).clamp(1, 14)
              : 0;
      final sigmaNext = cycleSigma * sqrt(i + 2.0);
      final widen = widenFertile
          ? ((_z80 * sqrt(sigmaNext * sigmaNext + lutealSpread * lutealSpread))
                      .round() -
                  2)
              .clamp(0, 3)
          : 0;

      forecasts.add(
        CycleForecast(
          cycleNumber: i + 1,
          periodStart: start,
          periodEnd: _addDays(start, periodLength - 1),
          ovulationDate: ovulation,
          fertileWindowStart: _addDays(ovulation, -5 - widen),
          fertileWindowEnd:
              _addDays(ovulation, widenFertile ? widen : 1),
          pmsWindowStart: _addDays(nextStart, -_pmsWindowDays),
          pmsWindowEnd: _addDays(nextStart, -1),
          rangeDays: range,
        ),
      );
    }

    return forecasts;
  }

  String _phaseFor({
    required int cycleDay,
    required int periodLength,
    required int ovulationDay,
  }) {
    if (cycleDay <= periodLength) return 'Menstrual';
    if (cycleDay < ovulationDay - 2) return 'Follicular';
    if (cycleDay <= ovulationDay + 1) return 'Ovulation';
    return 'Luteal';
  }

  CycleLengthEstimate _legacyEstimate(List<int> lengths, int fallback) {
    final length = _legacyAverage(lengths, fallback);
    return CycleLengthEstimate(
      length: length,
      sigma: 0,
      cyclesUsed: lengths.length,
      outliers: 0,
    );
  }

  int _legacyAverage(List<int> lengths, int fallback) {
    if (lengths.isEmpty) {
      return fallback.clamp(21, 45);
    }
    if (lengths.length < 3) {
      return (lengths.reduce((a, b) => a + b) / lengths.length).round().clamp(
        21,
        45,
      );
    }
    var weight = lengths.length.toDouble();
    var total = 0.0;
    var totalWeight = 0.0;
    for (final length in lengths) {
      total += length * weight;
      totalWeight += weight;
      weight = max(1, weight - 1);
    }
    return (total / totalWeight).round().clamp(21, 45);
  }

  int _averagePeriodLength(List<CycleEvent> periods, int fallback) {
    final lengths = periods
        .where((period) => period.endDate != null)
        .map(
          (period) =>
              dateOnly(
                period.endDate!,
              ).difference(dateOnly(period.startDate)).inDays +
              1,
        )
        .where((length) => length >= 1 && length <= 14)
        .toList();
    if (lengths.isEmpty) {
      return fallback.clamp(2, 10);
    }
    return (lengths.reduce((a, b) => a + b) / lengths.length).round().clamp(
      2,
      10,
    );
  }

  double _standardDeviation(List<int> values) {
    if (values.isEmpty) {
      return 0;
    }
    final mean = values.reduce((a, b) => a + b) / values.length;
    final variance =
        values.map((value) => pow(value - mean, 2)).reduce((a, b) => a + b) /
        values.length;
    return sqrt(variance);
  }

  static DateTime _addDays(DateTime day, int days) =>
      DateTime(day.year, day.month, day.day + days);
}

/// The next cycle length and how unsure it is.
class CycleLengthEstimate {
  const CycleLengthEstimate({
    required this.length,
    required this.sigma,
    required this.cyclesUsed,
    required this.outliers,
  });

  /// Central estimate, whole days, 21..45.
  final int length;

  /// Standard deviation of the forecast error for the next cycle, in days
  /// (predictive, so it includes the uncertainty of the estimate itself).
  final double sigma;

  /// Recent included cycles that informed [length].
  final int cyclesUsed;

  /// Recent cycles set aside as outliers (still shown everywhere else).
  final int outliers;
}

/// Robust next-cycle-length estimate from [lengths] (newest first).
///
///  * No history: the person's setting, σ = 3.0 (a self-reported length is
///    often several days off — Soumpasis 2020).
///  * Otherwise the last [CyclePredictionService._recentCycles] included
///    cycles. From four on, cycles further than max(6, 3 × 1.4826 × MAD) days
///    from their median are set aside (a missed log or an unusual cycle).
///  * The estimate is the exponentially recency-weighted mean of the kept
///    cycles, weight 0.5^(i / 6) for the i-th newest — a half-life of six
///    cycles, so a real change shows within a few cycles without one odd
///    cycle swinging it.
///  * σ (predictive) = s × √(1 + 1/n), s = sample SD of the kept cycles,
///    at least 1 day; with one or two cycles σ = 2.3.
///
/// Chosen on the walk-forward benchmark in
/// test/unit/prediction_benchmark_test.dart (results in
/// docs/prediction-evaluation.md): it had the lowest mean and 90th
/// percentile error of the candidates and beat the v2.3 estimator.
CycleLengthEstimate estimateCycleLength(List<int> lengths, int fallback) {
  final recent = lengths.take(CyclePredictionService._recentCycles).toList();
  if (recent.isEmpty) {
    return CycleLengthEstimate(
      length: fallback.clamp(21, 45),
      sigma: 3.0,
      cyclesUsed: 0,
      outliers: 0,
    );
  }

  var kept = recent;
  if (recent.length >= 4) {
    final m = _median(recent.map((v) => v.toDouble()).toList());
    final mad =
        _median(recent.map((v) => (v - m).abs().toDouble()).toList());
    final threshold = max(6.0, 3 * 1.4826 * mad);
    kept = [
      for (final v in recent)
        if ((v - m).abs() <= threshold) v,
    ];
    if (kept.length < 3) kept = recent;
  }

  final n = kept.length;
  var total = 0.0;
  var weights = 0.0;
  for (var i = 0; i < n; i++) {
    final w = pow(0.5, i / _halfLifeCycles).toDouble();
    total += kept[i] * w;
    weights += w;
  }
  final length = (total / weights).round().clamp(21, 45);

  if (n < 3) {
    return CycleLengthEstimate(
      length: length,
      sigma: 2.3,
      cyclesUsed: n,
      outliers: 0,
    );
  }
  final mean = kept.reduce((a, b) => a + b) / n;
  final sd = sqrt(
    kept.map((v) => (v - mean) * (v - mean)).reduce((a, b) => a + b) / (n - 1),
  );
  final s = max(1.0, sd);
  return CycleLengthEstimate(
    length: length,
    sigma: s * sqrt(1 + 1 / n),
    cyclesUsed: n,
    outliers: recent.length - n,
  );
}

/// Recency half-life of the cycle-length estimate, in cycles.
const double _halfLifeCycles = 6;

double _median(List<double> values) {
  final sorted = [...values]..sort();
  final mid = sorted.length ~/ 2;
  return sorted.length.isOdd
      ? sorted[mid]
      : (sorted[mid - 1] + sorted[mid]) / 2;
}

/// The v2.3 next-cycle-length estimate (recency-weighted mean of every
/// included cycle, newest first), exposed for the evaluation benchmark.
int legacyCycleLength(List<int> lengths, int fallback) =>
    const CyclePredictionService()._legacyAverage(lengths, fallback);
