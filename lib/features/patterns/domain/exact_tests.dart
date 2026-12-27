import 'dart:math' as math;

// ─────────────────────────────────────────────────────────────────────────────
// Exact tests for "does B come up more or less often with A"
//
// Pure Dart. Each question is a 2 x 2 table of days (with A or not, B logged
// or not), split into strata by cycle position. The p-value is the exact
// conditional test of no association across strata: the distribution of the
// total "both" count given every stratum's margins, which is a convolution of
// hypergeometric distributions (Mantel and Haenszel 1959; the exact form is
// Gart 1970, and is what R's `mantelhaen.test(exact = TRUE)` computes). With
// one stratum it is Fisher's exact test.
//
// Many questions are asked at once, so p-values go through Benjamini and
// Hochberg (1995). An exact conditional test is conservative with small
// counts, which errs on the side of saying nothing.
// ─────────────────────────────────────────────────────────────────────────────

/// One stratum: [total] days, [exposed] of them with A, [outcomes] with B,
/// and [both] with A and B.
class StratumTable {
  const StratumTable({
    required this.total,
    required this.exposed,
    required this.outcomes,
    required this.both,
  }) : assert(both <= exposed && both <= outcomes && exposed <= total),
       assert(outcomes <= total);

  final int total;
  final int exposed;
  final int outcomes;
  final int both;

  /// Expected [both] with no association.
  double get expected => total == 0 ? 0 : exposed * outcomes / total;
}

/// Log factorials, grown as needed. Exact sums of logs, so no gamma
/// approximation is involved.
class _LogFactorial {
  final List<double> _table = [0];

  double call(int n) {
    while (_table.length <= n) {
      _table.add(_table.last + math.log(_table.length));
    }
    return _table[n];
  }
}

final _lf = _LogFactorial();

double _logChoose(int n, int k) => _lf(n) - _lf(k) - _lf(n - k);

/// Probabilities of 0..min(exposed, outcomes) "both" days with no
/// association, indexed from `low`.
({int low, List<double> p}) _hypergeometric(StratumTable t) {
  final low = math.max(0, t.exposed + t.outcomes - t.total);
  final high = math.min(t.exposed, t.outcomes);
  final denominator = _logChoose(t.total, t.exposed);
  return (
    low: low,
    p: [
      for (var a = low; a <= high; a++)
        math.exp(
          _logChoose(t.outcomes, a) +
              _logChoose(t.total - t.outcomes, t.exposed - a) -
              denominator,
        ),
    ],
  );
}

/// Result of [stratifiedExactTest].
class ExactResult {
  const ExactResult({
    required this.p,
    required this.observed,
    required this.expected,
  });

  /// Two-sided p-value: the probability of a total at most as likely as the
  /// one seen.
  final double p;
  final int observed;
  final double expected;

  /// True when B came with A more often than the margins alone would give.
  bool get more => observed > expected;
}

/// The exact conditional test of no association across [strata]. Strata
/// whose margins fix the count (nobody exposed, everybody exposed, no
/// outcome, every day an outcome) add a constant and are left out of the
/// distribution.
ExactResult stratifiedExactTest(List<StratumTable> strata) {
  var fixed = 0;
  var observed = 0;
  var expected = 0.0;
  var dist = <double>[1];
  var offset = 0;
  for (final t in strata) {
    observed += t.both;
    expected += t.expected;
    final h = _hypergeometric(t);
    if (h.p.length == 1) {
      fixed += h.low;
      continue;
    }
    final next = List<double>.filled(dist.length + h.p.length - 1, 0);
    for (var i = 0; i < dist.length; i++) {
      final di = dist[i];
      if (di == 0) continue;
      for (var j = 0; j < h.p.length; j++) {
        next[i + j] += di * h.p[j];
      }
    }
    dist = next;
    offset += h.low;
  }
  final at = observed - fixed - offset;
  if (at < 0 || at >= dist.length) {
    return ExactResult(p: 1, observed: observed, expected: expected);
  }
  final seen = dist[at] * (1 + 1e-7);
  var p = 0.0;
  for (final value in dist) {
    if (value <= seen) p += value;
  }
  return ExactResult(
    p: p.clamp(0.0, 1.0),
    observed: observed,
    expected: expected,
  );
}

/// Benjamini–Hochberg adjusted p-values (q-values), in the order given. A
/// question is kept at false discovery rate `q` when its value is at most `q`.
List<double> benjaminiHochberg(List<double> p) {
  final m = p.length;
  if (m == 0) return const [];
  final order = List<int>.generate(m, (i) => i)
    ..sort((a, b) => p[a].compareTo(p[b]));
  final adjusted = List<double>.filled(m, 1);
  var running = 1.0;
  for (var rank = m; rank >= 1; rank--) {
    final i = order[rank - 1];
    running = math.min(running, p[i] * m / rank);
    adjusted[i] = math.min(1, running);
  }
  return adjusted;
}

/// Complementary error function, fractional error under 1.2e-7 everywhere
/// (Chebyshev fit from Press et al., Numerical Recipes, 6.2).
double erfc(double x) {
  final z = x.abs();
  final t = 1 / (1 + 0.5 * z);
  final r =
      t *
      math.exp(
        -z * z -
            1.26551223 +
            t *
                (1.00002368 +
                    t *
                        (0.37409196 +
                            t *
                                (0.09678418 +
                                    t *
                                        (-0.18628806 +
                                            t *
                                                (0.27886807 +
                                                    t *
                                                        (-1.13520398 +
                                                            t *
                                                                (1.48851587 +
                                                                    t *
                                                                        (-0.82215223 +
                                                                            t * 0.17087277)))))))),
      );
  return x >= 0 ? r : 2 - r;
}

/// Lag-1 autocorrelation of a yes/no series over the days where it and the
/// day after are both known. 0 when it cannot be worked out.
double lagOneCorrelation(List<bool> has, List<bool> known) {
  var n = 0;
  var sx = 0.0, sy = 0.0, sxx = 0.0, syy = 0.0, sxy = 0.0;
  for (var d = 0; d + 1 < has.length; d++) {
    if (!known[d] || !known[d + 1]) continue;
    final x = has[d] ? 1.0 : 0.0, y = has[d + 1] ? 1.0 : 0.0;
    n++;
    sx += x;
    sy += y;
    sxx += x * x;
    syy += y * y;
    sxy += x * y;
  }
  if (n < 3) return 0;
  final vx = sxx - sx * sx / n, vy = syy - sy * sy / n;
  if (vx <= 0 || vy <= 0) return 0;
  return (sxy - sx * sy / n) / math.sqrt(vx * vy);
}

/// The p-value of [exact] once days that run in spells are allowed for.
///
/// Consecutive days are not independent: a symptom often lasts several days,
/// and so does a stretch of short nights or a cycle window. When both series
/// run in spells, the count of days they share spreads wider than an exact
/// test of independent days assumes, by about (1 + r) / (1 - r) with r the
/// product of their lag-1 autocorrelations (Bartlett 1935; Bayley and
/// Hammersley 1946). This widens the normal approximation of the stratified
/// test by that factor and keeps the larger of the two p-values, so it can
/// only ever say less.
double spellAdjustedP(
  ExactResult exact,
  List<StratumTable> strata, {
  required double rhoA,
  required double rhoB,
}) {
  final r = (rhoA.clamp(0.0, 0.95) * rhoB.clamp(0.0, 0.95)).toDouble();
  if (r <= 0) return exact.p;
  var variance = 0.0;
  for (final t in strata) {
    final n = t.total;
    if (n < 2) continue;
    variance +=
        t.exposed *
        t.outcomes *
        (n - t.exposed) *
        (n - t.outcomes) /
        (n * n * (n - 1));
  }
  if (variance <= 0) return exact.p;
  final inflation = (1 + r) / (1 - r);
  final gap = ((exact.observed - exact.expected).abs() - 0.5).clamp(
    0.0,
    double.infinity,
  );
  final z = gap / math.sqrt(variance * inflation);
  final p = erfc(z / math.sqrt2);
  return math.max(exact.p, p.clamp(0.0, 1.0));
}
