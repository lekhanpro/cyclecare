// Walk-forward benchmark of next-cycle-length estimators on a seeded
// synthetic cohort. Synthetic, so it supports engineering choices only — not
// a real-world accuracy claim (docs/prediction-evaluation.md).
//
// Cohort parameters, from the literature summarised in that document:
//  • person mean cycle length ~ N(29.0, 2.6²) days, held to 22-38
//    (Bull 2019: population mean 29.3);
//  • within-person SD ~ log-normal, median 2.4 days, so that about half of
//    people see a 5+ day spread over four cycles (Soumpasis 2020: 52%);
//  • slow drift: the person mean random-walks 0.25 days per cycle;
//  • 4% of cycles run 8-25 days long (an unusual or anovulatory cycle) and
//    1% double (a period that was never logged).
import 'dart:math';

import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/cycle_prediction_service.dart';
import 'package:cyclecare/features/tracking/domain/ovulation_signals.dart';
import 'package:flutter_test/flutter_test.dart';

class _Person {
  _Person(this.lengths);
  final List<int> lengths; // oldest first
}

double _normal(Random r) {
  final u1 = max(r.nextDouble(), 1e-12);
  final u2 = r.nextDouble();
  return sqrt(-2 * log(u1)) * cos(2 * pi * u2);
}

List<_Person> syntheticCohort({int people = 2000, int seed = 20261212}) {
  final r = Random(seed);
  final cohort = <_Person>[];
  for (var p = 0; p < people; p++) {
    var mean = (29.0 + 2.6 * _normal(r)).clamp(22.0, 38.0);
    final sd = exp(log(2.4) + 0.45 * _normal(r)).clamp(0.6, 7.0);
    final cycles = 8 + r.nextInt(17);
    final lengths = <int>[];
    for (var c = 0; c < cycles; c++) {
      mean = (mean + 0.25 * _normal(r)).clamp(21.0, 40.0);
      var length = (mean + sd * _normal(r)).round();
      final roll = r.nextDouble();
      if (roll < 0.04) {
        length += 8 + r.nextInt(18);
      } else if (roll < 0.05) {
        length *= 2;
      }
      lengths.add(length.clamp(15, 90));
    }
    cohort.add(_Person(lengths));
  }
  return cohort;
}

typedef Estimator = int Function(List<int> newestFirst);

class Result {
  Result(this.name, this.errors, this.personMae, {this.covered, this.widths});
  final String name;
  final List<int> errors; // signed, predicted - actual
  final List<double> personMae;
  final List<bool>? covered;
  final List<int>? widths;

  List<int> get abs => errors.map((e) => e.abs()).toList()..sort();
  double get mae => abs.reduce((a, b) => a + b) / abs.length;
  double get medianAe => abs[abs.length ~/ 2].toDouble();
  int get p90 => abs[(abs.length * 0.9).floor()];
  double within(int d) => abs.where((e) => e <= d).length / abs.length;
  double get bias => errors.reduce((a, b) => a + b) / errors.length;
  double get byPerson => personMae.reduce((a, b) => a + b) / personMae.length;
  double? get coverage => covered == null
      ? null
      : covered!.where((c) => c).length / covered!.length;
  double? get meanWidth =>
      widths == null ? null : widths!.reduce((a, b) => a + b) / widths!.length;

  String row() => '| $name | ${errors.length} | ${mae.toStringAsFixed(2)} | '
      '${medianAe.toStringAsFixed(0)} | $p90 | '
      '${(within(1) * 100).toStringAsFixed(1)}% | '
      '${(within(2) * 100).toStringAsFixed(1)}% | '
      '${(within(3) * 100).toStringAsFixed(1)}% | '
      '${bias.toStringAsFixed(2)} | ${byPerson.toStringAsFixed(2)} | '
      '${coverage == null ? '—' : '${(coverage! * 100).toStringAsFixed(1)}%'} | '
      '${meanWidth == null ? '—' : meanWidth!.toStringAsFixed(1)} |';
}

/// Replays every person: at each cycle with at least [minHistory] earlier
/// included cycles (15-90 days), forecast the next length from earlier
/// cycles only.
Result replay(
  String name,
  List<_Person> cohort,
  Estimator estimate, {
  int minHistory = 2,
  bool withInterval = false,
}) {
  final errors = <int>[];
  final personMae = <double>[];
  final covered = <bool>[];
  final widths = <int>[];
  for (final person in cohort) {
    final own = <int>[];
    for (var i = minHistory; i < person.lengths.length; i++) {
      final history = person.lengths.sublist(0, i).reversed.toList();
      final predicted = estimate(history);
      final actual = person.lengths[i];
      final error = predicted - actual;
      errors.add(error);
      own.add(error.abs());
      if (withInterval) {
        final est = estimateCycleLength(history, 28);
        final half = max(est.cyclesUsed < 6 ? 2 : 1, (1.2816 * est.sigma).ceil())
            .clamp(1, 10);
        covered.add((actual - est.length).abs() <= half);
        widths.add(2 * half + 1);
      }
    }
    if (own.isNotEmpty) {
      personMae.add(own.reduce((a, b) => a + b) / own.length);
    }
  }
  return Result(
    name,
    errors,
    personMae,
    covered: withInterval ? covered : null,
    widths: withInterval ? widths : null,
  );
}

// ── Candidates (newest first) ───────────────────────────────────────────────

List<int> _trim(List<int> recent) {
  if (recent.length < 4) return recent;
  final sorted = [...recent]..sort();
  final m = sorted.length.isOdd
      ? sorted[sorted.length ~/ 2].toDouble()
      : (sorted[sorted.length ~/ 2 - 1] + sorted[sorted.length ~/ 2]) / 2;
  final dev = recent.map((v) => (v - m).abs()).toList()..sort();
  final mad = dev.length.isOdd
      ? dev[dev.length ~/ 2].toDouble()
      : (dev[dev.length ~/ 2 - 1] + dev[dev.length ~/ 2]) / 2;
  final threshold = max(6.0, 3 * 1.4826 * mad);
  final kept = [for (final v in recent) if ((v - m).abs() <= threshold) v];
  return kept.length < 3 ? recent : kept;
}

int legacy(List<int> lengths) =>
    legacyCycleLength(lengths, 28);

int median6(List<int> lengths) {
  final recent = _trim(lengths.take(12).toList()).take(6).toList()..sort();
  final n = recent.length;
  return (n.isOdd ? recent[n ~/ 2] : ((recent[n ~/ 2 - 1] + recent[n ~/ 2]) / 2))
      .round()
      .clamp(21, 45);
}

Estimator expMean(double halfLife) => (lengths) {
      final recent = _trim(lengths.take(12).toList());
      var total = 0.0, weights = 0.0;
      for (var i = 0; i < recent.length; i++) {
        final w = pow(0.5, i / halfLife).toDouble();
        total += recent[i] * w;
        weights += w;
      }
      return (total / weights).round().clamp(21, 45);
    };

int linearMedian(List<int> lengths) {
  final recent = _trim(lengths.take(12).toList());
  final n = recent.length;
  final weighted = [
    for (var i = 0; i < n; i++) (v: recent[i], w: (n - i).toDouble()),
  ]..sort((a, b) => a.v.compareTo(b.v));
  final half = weighted.fold<double>(0, (s, e) => s + e.w) / 2;
  var c = 0.0;
  for (final e in weighted) {
    c += e.w;
    if (c >= half) return e.v.clamp(21, 45);
  }
  return weighted.last.v.clamp(21, 45);
}

int shipped(List<int> lengths) => estimateCycleLength(lengths, 28).length;

void main() {
  test('benchmark: robust estimator vs legacy on a synthetic cohort', () {
    final cohort = syntheticCohort();
    final results = [
      replay('Legacy weighted mean (v2.3)', cohort, legacy),
      replay('Trimmed linear-weighted median', cohort, linearMedian),
      replay('Trimmed median of last 6', cohort, median6),
      replay('Trimmed exp. mean, half-life 3', cohort, expMean(3)),
      replay('Trimmed exp. mean, half-life 6', cohort, expMean(6)),
      replay('Shipped estimator (v2.4)', cohort, shipped, withInterval: true),
    ];
    // ignore: avoid_print
    print([
      '| Estimator | Forecasts | MAE | Median AE | P90 | ≤1 d | ≤2 d | ≤3 d | Bias | MAE by person | 80% range coverage | Mean range width |',
      '| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |',
      for (final r in results) r.row(),
    ].join('\n'));

    final base = results.first;
    final mine = results.last;
    // The gate in docs/prediction-evaluation.md: lower mean absolute error,
    // no worse 90th percentile.
    expect(mine.mae, lessThan(base.mae));
    expect(mine.p90, lessThanOrEqualTo(base.p90));
    expect(mine.byPerson, lessThan(base.byPerson));
    // The nominal 80% range should land near 80%, not far above (useless
    // width) or below (false precision).
    expect(mine.coverage, inInclusiveRange(0.72, 0.90));
  });

  test('benchmark: a positive LH test and a learned luteal length', () {
    // Luteal phase: person mean ~ N(12.6, 1.4²) held to 9-16, cycle-to-cycle
    // SD 0.9 (Bull 2019; Soumpasis 2020: 12.77 ± 1.86 across people).
    // Follicular phase: person mean ~ N(16.5, 2.5²), within-person SD
    // log-normal around 2.2 — the variable part of the cycle.
    final r = Random(7);
    final base = DateTime(2024, 1, 1);
    final calendarErrors = <int>[];
    final signalErrors = <int>[];
    final legacyErrors = <int>[];
    var learnedUsed = 0;
    var forecasts = 0;
    for (var person = 0; person < 300; person++) {
      final lutealMean = (12.6 + 1.4 * _normal(r)).clamp(9.0, 16.0);
      final follicularMean = (16.5 + 2.5 * _normal(r)).clamp(10.0, 25.0);
      final follicularSd = exp(log(2.2) + 0.4 * _normal(r)).clamp(0.6, 6.0);
      final periods = <CycleEvent>[];
      final logs = <DailyLog>[];
      var start = addCalendarDays(base, r.nextInt(60));
      for (var c = 0; c < 10; c++) {
        final follicular =
            (follicularMean + follicularSd * _normal(r)).round().clamp(8, 30);
        final luteal = (lutealMean + 0.9 * _normal(r)).round().clamp(7, 17);
        final ovulation = addCalendarDays(start, follicular);
        final positive = addCalendarDays(ovulation, -1);
        final next = addCalendarDays(ovulation, luteal);
        periods.add(CycleEvent(id: '$person-$c', startDate: start));
        logs.add(DailyLog(date: positive, ovulationTest: 'Positive'));
        if (c >= 3) {
          // Forecast on the day after the positive test, from records up to
          // that day only.
          final origin = addCalendarDays(positive, 1);
          final seenLogs =
              logs.where((l) => !l.date.isAfter(origin)).toList();
          const prefs = CyclePreferences();
          final withSignal = const CyclePredictionService().buildPrediction(
            periods: periods,
            preferences: prefs,
            logs: seenLogs,
            referenceDate: origin,
          )!;
          final calendarOnly = const CyclePredictionService().buildPrediction(
            periods: periods,
            preferences: prefs,
            referenceDate: origin,
          )!;
          final legacyPrediction =
              const CyclePredictionService(method: PredictionMethod.legacyWeightedMean)
                  .buildPrediction(
            periods: periods,
            preferences: const CyclePreferences(lutealPhaseLength: 14),
            referenceDate: origin,
          )!;
          signalErrors.add(calendarDaysBetween(next, withSignal.nextPeriodStart));
          calendarErrors
              .add(calendarDaysBetween(next, calendarOnly.nextPeriodStart));
          legacyErrors
              .add(calendarDaysBetween(next, legacyPrediction.nextPeriodStart));
          if (withSignal.lutealSource == LutealSource.learned) learnedUsed++;
          forecasts++;
        }
        start = next;
      }
    }
    double mae(List<int> e) =>
        e.map((v) => v.abs()).reduce((a, b) => a + b) / e.length;
    double within(List<int> e, int d) =>
        e.where((v) => v.abs() <= d).length / e.length;
    // ignore: avoid_print
    print([
      '| Forecast made the day after a positive LH test | Forecasts | MAE | ≤1 d | ≤2 d |',
      '| --- | --- | --- | --- | --- |',
      '| v2.3 calendar (weighted mean, luteal 14, no signal) | $forecasts | ${mae(legacyErrors).toStringAsFixed(2)} | ${(within(legacyErrors, 1) * 100).toStringAsFixed(1)}% | ${(within(legacyErrors, 2) * 100).toStringAsFixed(1)}% |',
      '| v2.4 calendar only | $forecasts | ${mae(calendarErrors).toStringAsFixed(2)} | ${(within(calendarErrors, 1) * 100).toStringAsFixed(1)}% | ${(within(calendarErrors, 2) * 100).toStringAsFixed(1)}% |',
      '| v2.4 with LH test and learned luteal | $forecasts | ${mae(signalErrors).toStringAsFixed(2)} | ${(within(signalErrors, 1) * 100).toStringAsFixed(1)}% | ${(within(signalErrors, 2) * 100).toStringAsFixed(1)}% |',
      'learned luteal used in $learnedUsed of $forecasts forecasts',
    ].join('\n'));
    expect(mae(signalErrors), lessThan(mae(calendarErrors)));
    expect(learnedUsed, forecasts);
  });
}
