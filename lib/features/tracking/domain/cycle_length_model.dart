import 'dart:math' as math;
import 'dart:typed_data';

// ─────────────────────────────────────────────────────────────────────────────
// How long the next cycle will be, as a probability for every length
//
// A Bayesian grid over three unknowns per person: the typical length, how much
// it varies, and how often a period goes unlogged. The shape follows SkipTrack
// (Duttweiler et al. 2025, arXiv 2508.05845), fitted there on 43,683 people:
//
//   observed = log-normal(typical, spread)          one real cycle
//            + a few long cycles                    (the right tail)
//            + two or three cycles read as one      (a period not logged)
//
// SkipTrack estimates its priors from its own cohort. Here they are fixed
// from published tables, so everything runs on the phone in milliseconds with
// no server and no training data. Every number below marked "choice" is an
// engineering choice tested only on synthetic data; see
// docs/prediction-evaluation.md.
// ─────────────────────────────────────────────────────────────────────────────

/// What is believed before any cycle is recorded.
class LengthPrior {
  const LengthPrior({
    required this.typical,
    required this.spread,
    this.statedLength,
    this.longCycleShare = 0.08,
  });

  /// Median cycle length in days.
  final double typical;

  /// Typical within-person spread, on the log scale (0.07 is about 2 days).
  final double spread;

  /// The length entered in settings. A weak clue: 43% of women reported a
  /// usual length more than 2 days from their diary mean (PubMed 16882471).
  final int? statedLength;

  /// Share of true cycles drawn from the long tail. Choice.
  final double longCycleShare;

  /// Priors by age from the Apple Women's Health Study, 165,668 cycles (Li et
  /// al. 2023, PMC10226714, tables 2-4). [age] null uses the all-age figures.
  factory LengthPrior.forPerson({
    int? age,
    int? statedLength,
    bool perimenopause = false,
    bool afterHormones = false,
    bool polycystic = false,
  }) {
    var (typical, spread) = switch (age) {
      null => (28.7, 0.075),
      < 20 => (29.8, 0.091),
      < 25 => (29.6, 0.086),
      < 30 => (29.3, 0.078),
      < 35 => (28.8, 0.070),
      < 40 => (28.2, 0.0625),
      < 45 => (27.7, 0.066),
      < 50 => (27.9, 0.090),
      _ => (30.2, 0.188),
    };
    var tail = 0.08;
    // Choices, in the direction the evidence points: cycles are longer and
    // less regular for about nine cycles after stopping the pill (Gnoth 2002)
    // and with PCOS, and in the menopause transition gaps of 60 days occur
    // (STRAW+10).
    if (afterHormones) {
      spread *= 1.25;
      tail = 0.15;
    }
    if (polycystic) {
      spread *= 1.4;
      tail = 0.15;
    }
    if (perimenopause) {
      spread = math.max(spread, 0.09);
      tail = math.max(tail, 0.12);
    }
    return LengthPrior(
      typical: typical,
      spread: spread,
      statedLength: statedLength,
      longCycleShare: tail,
    );
  }

  String get _key => '$typical/$spread/$statedLength/$longCycleShare';
}

/// One recorded interval between two period starts.
class ObservedLength {
  const ObservedLength(this.days, {this.confirmed = false});

  final int days;

  /// The person said no period is missing here.
  final bool confirmed;

  String get _key => confirmed ? '$days!' : '$days';
}

/// Shared tables and the update rule. Building the tables is the only slow
/// step (a few tens of milliseconds) and happens once.
class CycleLengthModel {
  CycleLengthModel._();

  static final CycleLengthModel instance = CycleLengthModel._();

  /// Whole-day lengths covered.
  static const int minDays = 10;
  static const int maxDays = 200;
  static const int _days = maxDays - minDays + 1;

  static const int _typicals = 80;
  static const int _spreads = 14;
  static const int _rows = _typicals * _spreads;

  /// Chance that an interval hides an unlogged period, and prior weights.
  /// Mean 4.5%, near the "about 4%" of records SkipTrack flagged.
  static const _skips = [0.01, 0.04, 0.10, 0.25];
  static const _skipWeights = [0.50, 0.30, 0.15, 0.05];

  /// Older cycles count for less: half after twelve. Half-lives of six,
  /// twelve and none were within 0.02 days of each other. Choice.
  static const double _halfLife = 12;

  static const double _floor = 1e-12;

  late final Float64List _typicalLog = Float64List.fromList([
    for (var i = 0; i < _typicals; i++)
      math.log(15) + (math.log(100) - math.log(15)) * i / (_typicals - 1),
  ]);
  late final Float64List _spreadLog = Float64List.fromList([
    for (var i = 0; i < _spreads; i++)
      math.log(0.02) + (math.log(0.30) - math.log(0.02)) * i / (_spreads - 1),
  ]);

  double _m(int row) => _typicalLog[row ~/ _spreads];
  double _s(int row) => math.exp(_spreadLog[row % _spreads]);

  // rows x days.
  late final Float32List _usual = _table((m, s) => (m, s));
  late final Float32List _long = _table(
    (m, s) => (m + 0.28, math.sqrt(s * s + 0.27 * 0.27)),
  );
  late final Float32List _two = _table(
    (m, s) => (m + math.ln2, s / math.sqrt2),
  );
  late final Float32List _three = _table(
    (m, s) => (m + math.log(3), s / math.sqrt(3)),
  );

  static final Float64List _edges = Float64List.fromList([
    for (var d = minDays; d <= maxDays + 1; d++) math.log(d - 0.5),
  ]);

  Float32List _table((double, double) Function(double m, double s) shape) {
    final table = Float32List(_rows * _days);
    for (var row = 0; row < _rows; row++) {
      final (centre, width) = shape(_m(row), _s(row));
      var below = _normalCdf((_edges[0] - centre) / width);
      for (var i = 0; i < _days; i++) {
        final next = _normalCdf((_edges[i + 1] - centre) / width);
        table[row * _days + i] = next - below + _floor;
        below = next;
      }
    }
    return table;
  }

  double _true(int row, int i, double tail) =>
      (1 - tail) * _usual[row * _days + i] + tail * _long[row * _days + i];

  double _skipped(int row, int i) =>
      0.85 * _two[row * _days + i] + 0.15 * _three[row * _days + i];

  /// Log-likelihood of one length for every row and skip rate, twice: as
  /// recorded, and if it did hide a period.
  final _columns = <String, (Float64List, Float64List)>{};

  (Float64List, Float64List) _column(ObservedLength observed, double tail) {
    final key = '${observed._key}/$tail';
    final cached = _columns[key];
    if (cached != null) return cached;
    final i = observed.days.clamp(minDays, maxDays) - minDays;
    final any = Float64List(_rows * _skips.length);
    final hidden = Float64List(_rows * _skips.length);
    for (var row = 0; row < _rows; row++) {
      final real = _true(row, i, tail);
      final skipped = _skipped(row, i);
      for (var q = 0; q < _skips.length; q++) {
        final at = row * _skips.length + q;
        final missing = _skips[q] * skipped;
        final present = (1 - _skips[q]) * real;
        any[at] = math.log(observed.confirmed ? present : present + missing);
        hidden[at] = observed.confirmed ? -1e9 : math.log(missing);
      }
    }
    if (_columns.length > 80) _columns.clear();
    return _columns[key] = (any, hidden);
  }

  final _posteriors = <String, LengthPosterior>{};

  /// What [history] (newest first) says about the person.
  LengthPosterior learn(List<ObservedLength> history, LengthPrior prior) {
    final key =
        '${prior._key}|${history.map((length) => length._key).join(',')}';
    final cached = _posteriors.remove(key);
    if (cached != null) return _posteriors[key] = cached;

    final size = _rows * _skips.length;
    final fit = Float64List(size);
    final allHidden = Float64List(size);
    for (var n = 0; n < history.length; n++) {
      final (any, hidden) = _column(history[n], prior.longCycleShare);
      final weight = math.pow(0.5, n / _halfLife).toDouble();
      if (weight < 1e-3) break;
      for (var at = 0; at < size; at++) {
        fit[at] += weight * any[at];
        allHidden[at] += weight * hidden[at];
      }
    }

    final centre = math.log(prior.typical);
    final stated = prior.statedLength;
    var best = double.negativeInfinity;
    for (var row = 0; row < _rows; row++) {
      final m = _m(row);
      final narrow = (m - centre) / 0.12;
      final wide = (m - centre) / 0.30;
      // Mostly near the population, with room for people who are not. Choice.
      var logPrior = math.log(
        0.9 / 0.12 * math.exp(-0.5 * narrow * narrow) +
            0.1 / 0.30 * math.exp(-0.5 * wide * wide),
      );
      final spread =
          (_spreadLog[row % _spreads] - math.log(prior.spread)) / 0.5;
      logPrior -= 0.5 * spread * spread;
      if (stated != null) {
        // Usually close, sometimes far off, so recorded cycles must be able to
        // overrule it. 28 is also what is stored when nobody chose anything,
        // so it gives way ten times sooner. Choice.
        final off = m - math.log(stated);
        final (far, close) = stated == 28 ? (0.1, 0.09) : (0.01, 0.10);
        logPrior += math.log(
          (1 - far) / close * math.exp(-0.5 * math.pow(off / close, 2)) +
              far / 0.35 * math.exp(-0.5 * math.pow(off / 0.35, 2)),
        );
      }
      for (var q = 0; q < _skips.length; q++) {
        final at = row * _skips.length + q;
        var value = fit[at];
        if (history.isNotEmpty) {
          // Not every interval can hide a period: that is just a longer cycle.
          final share = math.exp(math.min(allHidden[at] - value, 0));
          value += math.log(math.max(1 - share, 1e-12));
        }
        value += logPrior + math.log(_skipWeights[q]);
        fit[at] = value;
        if (value > best) best = value;
      }
    }

    var total = 0.0;
    for (var at = 0; at < size; at++) {
      fit[at] = math.exp(fit[at] - best);
      total += fit[at];
    }
    var skipRate = 0.0;
    final weights = <(int, double)>[];
    for (var row = 0; row < _rows; row++) {
      var sum = 0.0;
      for (var q = 0; q < _skips.length; q++) {
        final p = fit[row * _skips.length + q] / total;
        sum += p;
        skipRate += p * _skips[q];
      }
      if (sum > 1e-7) weights.add((row, sum));
    }
    weights.sort((a, b) => b.$2.compareTo(a.$2));

    final result = LengthPosterior._(
      this,
      weights,
      Float64List.fromList([for (final p in fit) p / total]),
      skipRate,
      prior.longCycleShare,
    );
    if (_posteriors.length >= 40) _posteriors.remove(_posteriors.keys.first);
    return _posteriors[key] = result;
  }
}

/// The learned model for one person.
class LengthPosterior {
  LengthPosterior._(
    this._model,
    this._weights,
    this._full,
    this.skipRate,
    this._tail,
  );

  final CycleLengthModel _model;

  /// Rows worth keeping, heaviest first, with their probability.
  final List<(int, double)> _weights;
  final Float64List _full;
  final double _tail;

  /// Expected share of intervals that hide an unlogged period.
  final double skipRate;

  /// Probability that the next true cycle lasts exactly d days, at index d.
  late final Float64List next = _next();

  Float64List _next() {
    final result = Float64List(CycleLengthModel.maxDays + 1);
    var total = 0.0;
    for (final (row, weight) in _weights) {
      for (var i = 0; i < CycleLengthModel._days; i++) {
        final p = weight * _model._true(row, i, _tail);
        result[i + CycleLengthModel.minDays] += p;
        total += p;
      }
    }
    for (var d = 0; d < result.length; d++) {
      result[d] /= total;
    }
    return result;
  }

  /// Starts of the next [count] periods, as probabilities by days since the
  /// last start. [first] is the distribution of the next one, already updated
  /// for today and any ovulation signal.
  ///
  /// The same typical length and spread are used for every cycle ahead. Fresh
  /// draws would treat not knowing the person as if it averaged out, and give
  /// ranges that are too narrow.
  List<Float64List> ahead(Float64List first, int count) {
    const horizon = 420;
    final results = [for (var k = 0; k < count; k++) Float64List(horizon)];
    for (var d = 0; d < first.length; d++) {
      results[0][d] = first[d];
    }
    if (count < 2) return results;

    // How far today and the signals moved each length from what was expected.
    final factor = Float64List(first.length);
    for (var d = 0; d < first.length; d++) {
      factor[d] = next[d] > 0 ? first[d] / next[d] : 0;
    }
    for (final (row, weight) in _weights.take(120)) {
      if (weight < _weights.first.$2 * 1e-3) break;
      final length = Float64List(first.length);
      var low = first.length;
      var high = 0;
      for (var i = 0; i < CycleLengthModel._days; i++) {
        final p = _model._true(row, i, _tail);
        if (p < 1e-7) continue;
        final d = i + CycleLengthModel.minDays;
        length[d] = p;
        if (d < low) low = d;
        if (d > high) high = d;
      }
      var starts = Float64List(horizon);
      for (var d = low; d <= high; d++) {
        starts[d] = weight * length[d] * factor[d];
      }
      for (var k = 1; k < count; k++) {
        final following = Float64List(horizon);
        for (var a = 0; a < horizon; a++) {
          final p = starts[a];
          if (p < 1e-10) continue;
          final last = math.min(high, horizon - 1 - a);
          for (var d = low; d <= last; d++) {
            following[a + d] += p * length[d];
          }
        }
        for (var a = 0; a < horizon; a++) {
          results[k][a] += following[a];
        }
        starts = following;
      }
    }
    for (var k = 1; k < count; k++) {
      normalise(results[k]);
    }
    return results;
  }

  /// Chance that a recorded interval of [days] hides an unlogged period.
  double chanceOfMissedLog(int days) =>
      _missedLogs[days] ??= _chanceOfMissedLog(days);

  final _missedLogs = <int, double>{};

  double _chanceOfMissedLog(int days) {
    if (days < CycleLengthModel.minDays) return 0;
    final i =
        days.clamp(CycleLengthModel.minDays, CycleLengthModel.maxDays) -
        CycleLengthModel.minDays;
    const skips = CycleLengthModel._skips;
    var result = 0.0;
    for (final (row, _) in _weights) {
      final real = _model._true(row, i, _tail);
      final skipped = _model._skipped(row, i);
      for (var q = 0; q < skips.length; q++) {
        final missing = skips[q] * skipped;
        result +=
            _full[row * skips.length + q] *
            missing /
            (missing + (1 - skips[q]) * real);
      }
    }
    return result.clamp(0.0, 1.0);
  }
}

// ── Reading a distribution ───────────────────────────────────────────────────

/// Scales [p] to sum to one. Returns the sum it had.
double normalise(Float64List p) {
  var total = 0.0;
  for (final value in p) {
    total += value;
  }
  if (total > 0) {
    for (var i = 0; i < p.length; i++) {
      p[i] /= total;
    }
  }
  return total;
}

/// The index that at least [share] of the probability lies at or below.
int quantile(Float64List p, double share) {
  var sum = 0.0;
  for (var i = 0; i < p.length; i++) {
    sum += p[i];
    if (sum >= share - 1e-9) return i;
  }
  return p.length - 1;
}

/// The shortest run of days holding at least [mass], the fuller of two equal
/// runs. Not symmetric, because late periods are commoner than early ones.
({int from, int to}) shortestRange(Float64List p, double mass) {
  final sums = Float64List(p.length + 1);
  for (var i = 0; i < p.length; i++) {
    sums[i + 1] = sums[i] + p[i];
  }
  var from = 0;
  var to = p.length - 1;
  var held = 0.0;
  var end = 0;
  for (var start = 0; start < p.length; start++) {
    while (end < p.length && sums[end + 1] - sums[start] < mass - 1e-9) {
      end++;
    }
    if (end >= p.length) break;
    final share = sums[end + 1] - sums[start];
    final shorter = end - start < to - from;
    if (shorter || (end - start == to - from && share > held)) {
      from = start;
      to = end;
      held = share;
    }
  }
  return (from: from, to: to);
}

// The normal distribution function by linear interpolation in a fixed table:
// filling the grid needs about a million values.
const double _cdfLimit = 8;
const int _cdfPerUnit = 512;

final Float64List _cdfTable = Float64List.fromList([
  for (var i = 0; i <= 2 * _cdfLimit * _cdfPerUnit + 1; i++)
    _cdf(i / _cdfPerUnit - _cdfLimit),
]);

double _normalCdf(double x) {
  if (x <= -_cdfLimit) return 0;
  if (x >= _cdfLimit) return 1;
  final at = (x + _cdfLimit) * _cdfPerUnit;
  final i = at.floor();
  return _cdfTable[i] + (_cdfTable[i + 1] - _cdfTable[i]) * (at - i);
}

/// Abramowitz and Stegun 26.2.17, error below 7.5e-8.
double _cdf(double x) {
  final t = 1 / (1 + 0.2316419 * x.abs());
  final upper =
      0.3989422804 *
      math.exp(-x * x / 2) *
      t *
      (0.319381530 +
          t *
              (-0.356563782 +
                  t * (1.781477937 + t * (-1.821255978 + t * 1.330274429))));
  return x > 0 ? 1 - upper : upper;
}
