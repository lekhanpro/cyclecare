// Walk-forward comparison of the v3 forecast with v2.4.
//
// Three synthetic cohorts (docs/prediction-evaluation.md describes them):
//  A  the v2.4 benchmark's own recipe;
//  B  a different family from the model on purpose: gamma follicular phase
//     plus normal luteal phase, personal rates of long cycles and unlogged
//     periods, a noisy stated length;
//  C  drawn from the age tables of Li et al. 2023. The model's own priors come
//     from the same tables, so C checks calibration and is not a fair contest.
//
// The gate below was fixed before the numbers were seen. Synthetic people
// support engineering choices, never a claim about real accuracy.
import 'dart:math';
import 'dart:typed_data';

import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/tracking/domain/cycle_length_model.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/cycle_prediction_service.dart';
import 'package:flutter_test/flutter_test.dart';

double normal(Random r) =>
    sqrt(-2 * log(max(r.nextDouble(), 1e-12))) * cos(2 * pi * r.nextDouble());

double exponential(Random r, double mean) =>
    -mean * log(max(r.nextDouble(), 1e-12));

/// Marsaglia and Tsang, with the usual boost below one.
double gamma(Random r, double shape) {
  if (shape < 1) {
    return gamma(r, shape + 1) *
        pow(max(r.nextDouble(), 1e-12), 1 / shape).toDouble();
  }
  final d = shape - 1 / 3;
  final c = 1 / sqrt(9 * d);
  while (true) {
    final x = normal(r);
    final v = pow(1 + c * x, 3).toDouble();
    if (v <= 0) continue;
    final u = max(r.nextDouble(), 1e-12);
    if (log(u) < 0.5 * x * x + d - d * v + d * log(v)) return d * v;
  }
}

double beta(Random r, double a, double b) {
  final x = gamma(r, a);
  return x / (x + gamma(r, b));
}

class Person {
  Person(this.logged, this.actual, this.stated, {this.age, this.groups = const {}});

  /// What the app sees: intervals between recorded starts, oldest first.
  final List<int> logged;

  /// The true length of the cycle that opened each interval.
  final List<int> actual;
  final int stated;
  final int? age;
  final Set<String> groups;
}

List<Person> cohortA(int people, int seed) {
  final r = Random(seed);
  return [
    for (var p = 0; p < people; p++)
      () {
        var mean = (29.0 + 2.6 * normal(r)).clamp(22.0, 38.0);
        final sd = exp(log(2.4) + 0.45 * normal(r)).clamp(0.6, 7.0);
        final lengths = <int>[];
        for (var c = 0, n = 8 + r.nextInt(17); c < n; c++) {
          mean = (mean + 0.25 * normal(r)).clamp(21.0, 40.0);
          var length = (mean + sd * normal(r)).round();
          final roll = r.nextDouble();
          if (roll < 0.04) {
            length += 8 + r.nextInt(18);
          } else if (roll < 0.05) {
            length *= 2;
          }
          lengths.add(length.clamp(15, 90));
        }
        // Scored on the logged start, as the v2.4 benchmark did.
        return Person(lengths, lengths, 28);
      }(),
  ];
}

/// [drift] moves the follicular mean by that many days per cycle. [typical]
/// replaces the average cycle length.
List<Person> cohortB(
  int people,
  int seed, {
  double drift = 0,
  double? typical,
}) {
  final r = Random(seed);
  return [
    for (var p = 0; p < people; p++)
      () {
        final luteal = (12.5 + 1.3 * normal(r)).clamp(9.0, 16.0);
        var follicular = typical == null
            ? (16.3 + 3.0 * normal(r)).clamp(10.0, 30.0)
            : max(typical + 2 * normal(r) - luteal, 7.0);
        final stated = (follicular + luteal + 3 * normal(r)).round().clamp(18, 90);
        final sd = exp(log(2.5) + 0.55 * normal(r)).clamp(0.7, 9.0);
        final longRate = beta(r, 1, 14);
        final skipRate = beta(r, 0.5, 12);
        int one() {
          final base = max(follicular - 2 * sd, 5.0);
          final mean = max(follicular - base, 0.5);
          final shape = pow(mean / sd, 2).toDouble();
          var f = base + gamma(r, shape) * mean / shape;
          if (r.nextDouble() < longRate) f += exponential(r, 12) + 3;
          return max((f + luteal + 0.9 * normal(r)).round(), 15);
        }

        final logged = <int>[];
        final actual = <int>[];
        final direction = r.nextBool() ? 1 : -1;
        for (var c = 0, n = 4 + r.nextInt(17); c < n; c++) {
          follicular = (follicular + direction * drift).clamp(8.0, 80.0);
          final truth = one();
          var seen = truth;
          while (r.nextDouble() < skipRate && seen < 90) {
            seen += one();
          }
          logged.add(min(seen, 180));
          actual.add(truth);
        }
        return Person(
          logged,
          actual,
          stated,
          groups: {
            if (sd < 1.8) 'regular' else if (sd > 3.5) 'irregular' else 'typical spread',
            if (skipRate > 0.08) 'often unlogged',
          },
        );
      }(),
  ];
}

List<Person> cohortC(int people, int seed) {
  final r = Random(seed);
  // Li et al. 2023: typical length, spread and share of cycles over 38 days.
  const bands = [
    (18, 29.8, 0.091, 0.09),
    (22, 29.6, 0.086, 0.074),
    (27, 29.3, 0.078, 0.066),
    (32, 28.8, 0.070, 0.048),
    (37, 28.2, 0.0625, 0.032),
    (42, 27.7, 0.066, 0.028),
    (47, 27.9, 0.090, 0.05),
    (52, 30.2, 0.188, 0.182),
  ];
  return [
    for (var p = 0; p < people; p++)
      () {
        final (age, typical, spread, over38) = bands[r.nextInt(bands.length)];
        final m = log(typical) + 0.12 * normal(r);
        final s = spread * exp(0.5 * normal(r));
        final logged = <int>[];
        final actual = <int>[];
        int one() => (exp(m + s * normal(r)) +
                (r.nextDouble() < over38 * 0.7 ? 8 + exponential(r, 8) : 0))
            .round()
            .clamp(15, 120);
        for (var c = 0, n = 4 + r.nextInt(17); c < n; c++) {
          final truth = one();
          actual.add(truth);
          logged.add(r.nextDouble() < 0.04 ? truth + one() : truth);
        }
        return Person(
          logged,
          actual,
          (exp(m) + 3 * normal(r)).round().clamp(18, 60),
          age: age,
          groups: {
            if (age < 25) 'under 25' else if (age >= 45) '45 and over' else '25 to 44',
          },
        );
      }(),
  ];
}

// ── Scoring ──────────────────────────────────────────────────────────────────

class Score {
  Score(this.point, this.from, this.to, this.p, this.actual);
  final int point;
  final int from;
  final int to;
  final Float64List p;
  final int actual;

  int get error => (point - actual).abs();
  bool get covered => from <= actual && actual <= to;
  int get width => to - from + 1;
  double get logScore => -log(max(actual < p.length ? p[actual] : 0, 1e-6));
  double get crps {
    var sum = 0.0;
    var total = 0.0;
    for (var d = 0; d < p.length; d++) {
      sum += p[d];
      total += pow(sum - (d >= actual ? 1 : 0), 2);
    }
    return total;
  }
}

class Summary {
  Summary(this.scores);
  final List<Score> scores;
  int get n => scores.length;
  double _mean(double Function(Score s) f) =>
      scores.fold<double>(0, (a, s) => a + f(s)) / n;
  double get mae => _mean((s) => s.error.toDouble());
  int _at(double share) =>
      (scores.map((s) => s.error).toList()..sort())[((n - 1) * share).floor()];
  int get median => _at(0.5);
  int get p90 => _at(0.9);
  double get coverage => _mean((s) => s.covered ? 1 : 0);
  double get width => _mean((s) => s.width.toDouble());
  double get logScore => _mean((s) => s.logScore);
  double get crps => _mean((s) => s.crps);
}

Float64List discretised(double mean, double sd) {
  double cdf(double x) {
    final z = (x - mean) / sd;
    final t = 1 / (1 + 0.2316419 * z.abs());
    final up = 0.3989422804 *
        exp(-z * z / 2) *
        t *
        (0.319381530 +
            t * (-0.356563782 + t * (1.781477937 + t * (-1.821255978 + t * 1.330274429))));
    return z > 0 ? 1 - up : up;
  }

  return Float64List.fromList([
    for (var d = 0; d <= 200; d++) max(cdf(d + 0.5) - cdf(d - 0.5), 0),
  ]);
}

/// v2.4 as shipped: symmetric, never updated for the days that pass.
Score v24(List<int> newest, int stated, int actual) {
  final e = estimateCycleLength(
    [for (final d in newest) if (d >= 15 && d <= 90) d],
    stated,
  );
  final half = max(e.cyclesUsed < 6 ? 2 : 1, (1.2816 * e.sigma).ceil()).clamp(1, 10);
  return Score(
    e.length,
    e.length - half,
    e.length + half,
    discretised(e.length.toDouble(), e.sigma),
    actual,
  );
}

Score v3(List<int> newest, Person person, int actual, {int from = 0}) {
  final posterior = CycleLengthModel.instance.learn(
    [for (final d in newest) if (d >= 15) ObservedLength(d)],
    LengthPrior.forPerson(age: person.age, statedLength: person.stated),
  );
  final p = Float64List.fromList(posterior.next);
  for (var d = 0; d < from; d++) {
    p[d] = 0;
  }
  normalise(p);
  final range = shortestRange(p, 0.8);
  return Score(quantile(p, 0.5), range.from, range.to, p, actual);
}

typedef Row = ({String group, Summary old, Summary now});

List<Row> compare(List<Person> people) {
  final old = <String, List<Score>>{};
  final now = <String, List<Score>>{};
  for (final person in people) {
    for (var i = 0; i < person.logged.length; i++) {
      final newest = person.logged.sublist(0, i).reversed.toList();
      final a = v24(newest, person.stated, person.actual[i]);
      final b = v3(newest, person, person.actual[i]);
      final history = switch (i) {
        0 => '0 cycles',
        < 3 => '1-2 cycles',
        < 6 => '3-5 cycles',
        _ => '6+ cycles',
      };
      for (final group in ['all', history, ...person.groups]) {
        (old[group] ??= []).add(a);
        (now[group] ??= []).add(b);
      }
    }
  }
  return [
    for (final group in old.keys.toList()..sort())
      (group: group, old: Summary(old[group]!), now: Summary(now[group]!)),
  ];
}

String line(String cohort, Row r) {
  String two(double a, double b) => '${a.toStringAsFixed(2)} / ${b.toStringAsFixed(2)}';
  String percent(double a, double b) =>
      '${(a * 100).toStringAsFixed(1)} / ${(b * 100).toStringAsFixed(1)}%';
  return '| $cohort | ${r.group} | ${r.now.n} | ${two(r.old.mae, r.now.mae)} | '
      '${r.old.median} / ${r.now.median} | ${r.old.p90} / ${r.now.p90} | '
      '${percent(r.old.coverage, r.now.coverage)} | '
      '${r.old.width.toStringAsFixed(1)} / ${r.now.width.toStringAsFixed(1)} | '
      '${two(r.old.logScore, r.now.logScore)} | ${two(r.old.crps, r.now.crps)} |';
}

void main() {
  test('v3 against v2.4, at the start of a cycle', () {
    final cohorts = {
      'A': cohortA(500, 20261225),
      'B': cohortB(700, 20261226),
      'B drifting': cohortB(250, 3, drift: 0.5),
      'B 60-day': cohortB(200, 4, typical: 60),
      'B 20-day': cohortB(200, 5, typical: 20),
      'C': cohortC(700, 20261227),
    };
    final rows = [
      for (final MapEntry(:key, :value) in cohorts.entries)
        for (final row in compare(value)) (key, row),
    ];
    // ignore: avoid_print
    print([
      '| Cohort | Group | Forecasts | MAE | Median | P90 | 80% coverage | Width | Log score | CRPS |',
      '| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |',
      for (final (cohort, row) in rows) line(cohort, row),
    ].join('\n'));

    // The gate: a better distribution score, no real loss of accuracy and no
    // worse a tail in every group.
    final worse = [
      for (final (cohort, r) in rows)
        if (r.now.crps >= r.old.crps ||
            r.now.mae > r.old.mae + 0.05 ||
            r.now.p90 > r.old.p90)
          '$cohort, ${r.group}',
    ];
    // Where v2.4 stays ahead. Listed so that docs/prediction-evaluation.md
    // cannot claim more than this.
    expect(worse, ['B drifting, 6+ cycles', 'B 20-day, 0 cycles']);
    // Honest ranges at every amount of history.
    for (final (cohort, r) in rows) {
      if (['A', 'B', 'C'].contains(cohort) &&
          (r.group == 'all' || r.group.endsWith('cycles'))) {
        expect(r.now.coverage, inInclusiveRange(0.77, 0.87),
            reason: '$cohort, ${r.group}');
      }
    }
  });

  test('v3 against v2.4, while a period has not come', () {
    final people = cohortB(500, 11);
    final buffer = StringBuffer(
      '| Days past the first estimate | Forecasts | MAE | 80% coverage | Range wholly past |\n'
      '| --- | --- | --- | --- | --- |\n',
    );
    for (final past in [0, 2, 4, 7]) {
      final old = <Score>[];
      final now = <Score>[];
      var stale = 0;
      for (final person in people) {
        for (var i = 3; i < person.logged.length; i++) {
          final newest = person.logged.sublist(0, i).reversed.toList();
          final a = v24(newest, person.stated, person.actual[i]);
          // The evening of that day, still nothing.
          final day = a.point + past;
          if (person.actual[i] <= day) continue;
          old.add(a);
          now.add(v3(newest, person, person.actual[i], from: day + 1));
          if (a.to <= day) stale++;
        }
      }
      final a = Summary(old);
      final b = Summary(now);
      buffer.writeln(
        '| $past | ${a.n} | ${a.mae.toStringAsFixed(2)} / ${b.mae.toStringAsFixed(2)} | '
        '${(a.coverage * 100).toStringAsFixed(1)} / ${(b.coverage * 100).toStringAsFixed(1)}% | '
        '${(stale / a.n * 100).toStringAsFixed(0)} / 0% |',
      );
      expect(b.mae, lessThan(a.mae));
      expect(b.coverage, inInclusiveRange(0.70, 0.90));
    }
    // ignore: avoid_print
    print(buffer);
  });

  test('v3 against v2.4, the day after a positive LH test', () {
    // Through the whole service, with logs, so luteal learning is included.
    final r = Random(7);
    final base = DateTime(2024);
    final all = (old: <Score>[], now: <Score>[]);
    final late = (old: <Score>[], now: <Score>[]);
    var fertileHit = (old: 0, now: 0);
    for (var person = 0; person < 250; person++) {
      final lutealMean = (12.5 + 1.3 * normal(r)).clamp(9.0, 16.0);
      final follicularMean = (16.3 + 3.0 * normal(r)).clamp(10.0, 28.0);
      final sd = exp(log(2.4) + 0.5 * normal(r)).clamp(0.7, 8.0);
      final periods = <CycleEvent>[];
      final logs = <DailyLog>[];
      var start = base;
      for (var c = 0; c < 10; c++) {
        var shift = sd * (gamma(r, 4) / 2 - 2);
        if (r.nextDouble() < 0.06) shift += exponential(r, 8) + 2;
        final follicular = max((follicularMean + shift).round(), 7);
        final luteal = (lutealMean + 1.3 * normal(r)).round().clamp(6, 18);
        final test = max(3, (follicular - 0.81 - 0.89 * normal(r)).round());
        final next = addCalendarDays(start, follicular + luteal);
        periods.add(CycleEvent(id: '$c', startDate: start));
        logs.add(DailyLog(
          date: addCalendarDays(start, test),
          ovulationTest: 'Positive',
        ));
        if (c >= 3) {
          final origin = addCalendarDays(start, test + 1);
          Score score(PredictionMethod method) {
            final p = CyclePredictionService(method: method).buildPrediction(
              periods: periods,
              preferences: const CyclePreferences(),
              logs: logs,
              referenceDate: origin,
            )!;
            int at(DateTime day) => calendarDaysBetween(start, day);
            final ovulation = addCalendarDays(start, follicular);
            if (!ovulation.isBefore(p.fertileWindowStart) &&
                !ovulation.isAfter(p.fertileWindowEnd)) {
              fertileHit = method == PredictionMethod.skipAware
                  ? (old: fertileHit.old, now: fertileHit.now + 1)
                  : (old: fertileHit.old + 1, now: fertileHit.now);
            }
            return Score(
              at(p.nextPeriodStart),
              at(p.nextPeriodEarliest!),
              at(p.nextPeriodLatest!),
              Float64List(1),
              at(next),
            );
          }

          final a = score(PredictionMethod.robustRange);
          final b = score(PredictionMethod.skipAware);
          all.old.add(a);
          all.now.add(b);
          if (shift >= 5) {
            late.old.add(a);
            late.now.add(b);
          }
        }
        start = next;
      }
    }
    String row(String name, Summary a, Summary b) =>
        '| $name | ${a.n} | ${a.mae.toStringAsFixed(2)} / ${b.mae.toStringAsFixed(2)} | '
        '${a.p90} / ${b.p90} | '
        '${(a.coverage * 100).toStringAsFixed(1)} / ${(b.coverage * 100).toStringAsFixed(1)}% | '
        '${a.width.toStringAsFixed(1)} / ${b.width.toStringAsFixed(1)} |';
    final n = all.old.length;
    // ignore: avoid_print
    print([
      '| After a positive LH test | Forecasts | MAE | P90 | 80% coverage | Width |',
      '| --- | --- | --- | --- | --- | --- |',
      row('All', Summary(all.old), Summary(all.now)),
      row('Ovulation 5+ days late', Summary(late.old), Summary(late.now)),
      'Ovulation inside the fertile window shown: '
          '${(fertileHit.old / n * 100).toStringAsFixed(1)} / ${(fertileHit.now / n * 100).toStringAsFixed(1)}%',
    ].join('\n'));
    expect(Summary(all.now).mae, lessThan(Summary(all.old).mae));
    expect(Summary(late.now).mae, lessThan(Summary(late.old).mae * 0.7));
    expect(Summary(late.now).coverage, greaterThan(0.75));
  });
}
