import 'dart:math' as math;
import 'dart:typed_data';

import '../../../core/utils/date_helpers.dart';
import 'cycle_length_model.dart';
import 'cycle_models.dart';
import 'cycle_samples.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Ovulation signals and the personal luteal phase
//
// Evidence (see docs/prediction-evaluation.md for citations):
//  • The luteal phase averages 12.4 ± 2.4 days (Bull et al. 2019, 612,613
//    cycles) and 12.77 ± 1.86 days (Soumpasis et al. 2020, 75,981 LH-dated
//    cycles); 18% of cycles have a luteal phase under 11 days. A fixed 14 is
//    not supported. Apple Cycle Tracking subtracts 13.
//  • Ovulation is taken as the day after the first positive LH test
//    (Soumpasis 2020's convention, about ±1 day of imprecision).
//  • A sustained basal-temperature rise — three undisturbed readings above
//    the highest of the six before them — places ovulation on the last low
//    day, i.e. the day before the rise. This is the classic fertility-
//    awareness heuristic; it describes a temperature pattern and is never a
//    contraception rule.
//
// Everything here is an estimate from what the person logged. It never says
// ovulation happened, and never produces "safe days".
// ─────────────────────────────────────────────────────────────────────────────

/// Luteal length used when nothing personal is known: Apple's calendar value
/// and the rounded mean of the published LH- and BBT-dated cohorts.
const int kTypicalLutealDays = 13;

/// Luteal lengths outside this range are treated as unusable observations
/// (a mis-logged test or a missed period start), not as facts about the
/// person. Wider than Bull 2019's 7-17 population range by one day each way
/// to allow for the ±1 day imprecision of LH dating.
const int kMinObservedLutealDays = 6;
const int kMaxObservedLutealDays = 18;

/// Luteal length by cycle length: shorter cycles have shorter luteal phases
/// (Bull et al. 2019, table 1: 8.0 days for 15-20 day cycles up to 12.9 for
/// 31 and over). Shifted by 0.4 because this app dates ovulation as the day
/// after a positive LH test, as Soumpasis et al. 2020 did (mean 12.77 days).
double typicalLutealDays(num cycleLength) {
  const days = [18.4, 23.4, 27.6, 32.4];
  const luteal = [8.4, 11.4, 12.8, 13.3];
  if (cycleLength <= days.first) return luteal.first;
  for (var i = 1; i < days.length; i++) {
    if (cycleLength <= days[i]) {
      final share = (cycleLength - days[i - 1]) / (days[i] - days[i - 1]);
      return luteal[i - 1] + share * (luteal[i] - luteal[i - 1]);
    }
  }
  return luteal.last;
}

/// Where an ovulation estimate came from.
enum OvulationSource {
  /// Calendar method: next period start minus the luteal length.
  calendar,

  /// The day after the first positive ovulation (LH) test in the cycle.
  lhTest,

  /// The day before a sustained basal-temperature rise.
  temperatureRise;

  String get label => switch (this) {
    OvulationSource.calendar => 'calendar estimate',
    OvulationSource.lhTest => 'your positive ovulation test',
    OvulationSource.temperatureRise => 'your temperature rise',
  };
}

/// Where the luteal length used for predictions came from.
enum LutealSource {
  /// The published typical value ([kTypicalLutealDays]).
  typical,

  /// The value the person entered in settings.
  yourSetting,

  /// Learned from the person's own LH tests or temperature rises.
  learned,
}

/// An estimate of when ovulation probably happened (or will happen) in one
/// cycle, from a logged signal. Always an estimate.
class OvulationEstimate {
  const OvulationEstimate({
    required this.cycleStart,
    required this.date,
    required this.source,
    required this.evidenceDate,
    this.nextCycleStart,
  });

  /// First day of the cycle the estimate belongs to.
  final DateTime cycleStart;

  /// Estimated ovulation day.
  final DateTime date;

  final OvulationSource source;

  /// The logged day that produced the estimate: the first positive LH test,
  /// or the first day of the temperature rise.
  final DateTime evidenceDate;

  /// Start of the following period, when the cycle is complete.
  final DateTime? nextCycleStart;

  /// Cycle day (1-based) of the estimated ovulation.
  int get cycleDay => calendarDaysBetween(cycleStart, date) + 1;

  /// Days from estimated ovulation to the next period start, for a completed
  /// cycle. Null while the cycle is still running.
  int? get lutealDays => nextCycleStart == null
      ? null
      : calendarDaysBetween(date, nextCycleStart!);

  bool get isComplete => nextCycleStart != null;
}

/// The luteal length the forecast uses, and how it was arrived at.
class LutealEstimate {
  const LutealEstimate({
    required this.days,
    required this.source,
    required this.observations,
    required this.spreadDays,
    this.offset = 0,
    this.chosen,
  });

  /// Whole days for a cycle of average length.
  final int days;
  final LutealSource source;

  /// Usable personal observations behind a [LutealSource.learned] value.
  final int observations;

  /// Expected spread of the next luteal phase around [forCycle], in days.
  final double spreadDays;

  /// The person's own difference from what is typical, in days.
  final double offset;

  /// The length they set themselves, used in place of the typical one.
  final int? chosen;

  /// Expected luteal length in a cycle of [length] days.
  double forCycle(num length) =>
      (chosen?.toDouble() ?? typicalLutealDays(length)) + offset;
}

/// True for a temperature reading taken in usual conditions. A reading with
/// no context, or with any disturbance (illness, alcohol, poor sleep, an
/// unusual time), cannot establish a rise.
bool isUndisturbedReading(DailyLog log) =>
    log.temperatureCelsius != null &&
    log.temperatureContext.isNotEmpty &&
    log.temperatureContext.every((c) => c == 'Usual conditions');

/// True when the day's ovulation (LH) test was recorded as positive.
bool isPositiveLhTest(DailyLog log) =>
    (log.ovulationTest ?? '').trim().toLowerCase() == 'positive';

/// First day of a sustained rise in [readings] (date → °C, undisturbed only):
/// the first of three consecutive daily readings all at least 0.1 °C above
/// the highest of the six consecutive readings before them. Null when the
/// pattern is absent or the readings are not consecutive days.
DateTime? sustainedTemperatureRise(Map<DateTime, double> readings) {
  const lookback = 6;
  const sustained = 3;
  final days = readings.keys.map(dateOnly).toList()..sort();
  if (days.length < lookback + sustained) return null;
  for (var i = lookback; i <= days.length - sustained; i++) {
    final window = days.sublist(i - lookback, i + sustained);
    var consecutive = true;
    for (var j = 1; j < window.length; j++) {
      if (calendarDaysBetween(window[j - 1], window[j]) != 1) {
        consecutive = false;
        break;
      }
    }
    if (!consecutive) continue;
    final baseline = days
        .sublist(i - lookback, i)
        .map((d) => readings[d]!)
        .reduce(math.max);
    final coverline = baseline + 0.1;
    final risen = days
        .sublist(i, i + sustained)
        .every((d) => readings[d]! >= coverline - 1e-9);
    if (risen) return days[i];
  }
  return null;
}

/// Ovulation estimates for every cycle that has a usable signal, newest first.
///
/// A cycle runs from one recorded period start to the day before the next;
/// the newest runs to [through] (default today). An LH test takes priority
/// over a temperature rise in the same cycle because it dates the surge more
/// directly. Signals on bleeding days of the period that starts the cycle
/// still count; an LH positive on cycle day 1-3 is ignored as almost
/// certainly belonging to the previous cycle's records.
List<OvulationEstimate> estimateOvulations({
  required List<CycleEvent> periods,
  required List<DailyLog> logs,
  DateTime? through,
}) {
  final today = dateOnly(through ?? DateTime.now());
  final starts = CycleSamples(periods, through: today).ordered; // newest first
  if (starts.isEmpty || logs.isEmpty) return const [];

  // Most days hold no signal, so only those that do are dated and sorted.
  final byDay = <DateTime, DailyLog>{
    for (final log in logs)
      if (isPositiveLhTest(log) || isUndisturbedReading(log))
        dateOnly(log.date): log,
  };
  final signalDays = byDay.keys.toList()..sort();
  if (signalDays.isEmpty) return const [];

  final estimates = <OvulationEstimate>[];
  for (var i = 0; i < starts.length; i++) {
    final cycleStart = dateOnly(starts[i].startDate);
    final nextStart = i == 0 ? null : dateOnly(starts[i - 1].startDate);
    final lastDay = nextStart == null ? today : addCalendarDays(nextStart, -1);
    if (lastDay.isBefore(cycleStart)) continue;

    final positives = <DateTime>[];
    final readings = <DateTime, double>{};
    for (final day in signalDays) {
      if (day.isBefore(cycleStart)) continue;
      if (day.isAfter(lastDay)) break;
      final log = byDay[day]!;
      if (calendarDaysBetween(cycleStart, day) >= 3 && isPositiveLhTest(log)) {
        positives.add(day);
      }
      if (isUndisturbedReading(log)) readings[day] = log.temperatureCelsius!;
    }

    final firstPositive = _likeliestSurge(positives, nextStart);
    if (firstPositive != null) {
      estimates.add(
        OvulationEstimate(
          cycleStart: cycleStart,
          date: DateTime(
            firstPositive.year,
            firstPositive.month,
            firstPositive.day + 1,
          ),
          source: OvulationSource.lhTest,
          evidenceDate: firstPositive,
          nextCycleStart: nextStart,
        ),
      );
      continue;
    }
    final rise = sustainedTemperatureRise(readings);
    if (rise != null) {
      estimates.add(
        OvulationEstimate(
          cycleStart: cycleStart,
          date: DateTime(rise.year, rise.month, rise.day - 1),
          source: OvulationSource.temperatureRise,
          evidenceDate: rise,
          nextCycleStart: nextStart,
        ),
      );
    }
  }
  return estimates;
}

/// The first day of each run of positive tests. A gap of four days or more
/// separates two surges.
List<DateTime> _surges(List<DateTime> positives) => [
  for (var i = 0; i < positives.length; i++)
    if (i == 0 || calendarDaysBetween(positives[i - 1], positives[i]) >= 4)
      positives[i],
];

/// The surge to date ovulation from. A body can start to ovulate, stop and try
/// again, most often with PCOS, so the latest surge that leaves a believable
/// luteal phase is used.
DateTime? _likeliestSurge(List<DateTime> positives, DateTime? nextStart) {
  final surges = _surges(positives);
  if (surges.isEmpty) return null;
  if (nextStart == null) return surges.last;
  return surges.lastWhere((day) {
    final luteal = calendarDaysBetween(day, nextStart) - 1;
    return luteal >= kMinObservedLutealDays && luteal <= kMaxObservedLutealDays;
  }, orElse: () => surges.first);
}

/// The luteal length to forecast with.
///
/// Starts from the length the person set, or what is typical for the length
/// of the cycle. Each completed cycle with an LH or temperature signal (and
/// not excluded) then pulls the estimate toward their own. People differ by
/// about 1.3 days and one person's cycles by about 1.4 (a split of Bull's 2.4
/// total; choice), and LH dating adds 0.89 (Johnson et al. 2015), so one odd
/// cycle moves it little and three or four consistent ones most of the way.
LutealEstimate estimateLutealLength({
  required CyclePreferences preferences,
  required List<CycleEvent> periods,
  required List<DailyLog> logs,
  DateTime? through,
}) {
  final chosen = preferences.lutealPhaseLengthChosen
      ? preferences.lutealPhaseLength
      : null;
  final excludedStarts = {
    for (final p in periods)
      if (p.excludeFromPredictions) dateOnly(p.startDate),
  };
  final differences = <double>[
    for (final e in estimateOvulations(
      periods: periods,
      logs: logs,
      through: through,
    ))
      if (e.isComplete &&
          !excludedStarts.contains(e.cycleStart) &&
          e.lutealDays! >= kMinObservedLutealDays &&
          e.lutealDays! <= kMaxObservedLutealDays)
        e.lutealDays! -
            (chosen?.toDouble() ??
                typicalLutealDays(
                  calendarDaysBetween(e.cycleStart, e.nextCycleStart!),
                )),
  ];

  const between = 1.3 * 1.3;
  const within = 1.4 * 1.4;
  const observed = within + 0.89 * 0.89 + 0.1;
  final n = differences.length;
  final variance = 1 / (1 / between + n / observed);
  final offset =
      variance * differences.fold<double>(0, (a, b) => a + b) / observed;
  final usual =
      chosen?.toDouble() ?? typicalLutealDays(preferences.averageCycleLength);
  return LutealEstimate(
    days: (usual + offset).round().clamp(6, 18),
    source: n > 0
        ? LutealSource.learned
        : chosen != null
        ? LutealSource.yourSetting
        : LutealSource.typical,
    observations: n,
    spreadDays: math.sqrt(within + variance),
    offset: offset,
    chosen: chosen,
  );
}

// ── Signals in the cycle in progress ─────────────────────────────────────────

/// How strongly this cycle's own logs point at each possible ovulation day.
class OvulationSignals {
  const OvulationSignals._(this.weight, this.candidates);

  /// Relative likelihood that ovulation fell this many days after the cycle
  /// started. Flat when nothing was logged.
  final Float64List weight;

  /// The estimates the logs suggest, strongest claim first. Whether one is
  /// believed depends on the rest of the forecast, see [accepted].
  final List<OvulationEstimate> candidates;

  bool get isEmpty => candidates.isEmpty;

  /// The candidate the finished forecast agrees with, given the probability
  /// of ovulation on each day. A test the rest of the evidence contradicts is
  /// treated as a false positive.
  OvulationEstimate? accepted(Float64List ovulation) {
    for (final candidate in candidates) {
      final centre = calendarDaysBetween(candidate.cycleStart, candidate.date);
      var mass = 0.0;
      for (var o = centre - 2; o <= centre + 2; o++) {
        if (o >= 0 && o < ovulation.length) mass += ovulation[o];
      }
      if (mass >= 0.5) return candidate;
    }
    return null;
  }

  /// Reads the logs from [cycleStart] to [through].
  static OvulationSignals read({
    required DateTime cycleStart,
    required List<DailyLog> logs,
    required DateTime through,
  }) {
    const size = CycleLengthModel.maxDays + 1;
    final weight = Float64List(size)..fillRange(0, size, 1);
    final candidates = <OvulationEstimate>[];
    final start = dateOnly(cycleStart);
    final cycle = [
      for (final log in logs)
        if (log.ovulationTest != null || isUndisturbedReading(log))
          if (calendarDaysBetween(start, log.date) case final day
              when day >= 0 && calendarDaysBetween(log.date, through) >= 0)
            (day: day, log: log),
    ]..sort((a, b) => a.day.compareTo(b.day));

    OvulationEstimate estimate(
      int ovulation,
      int evidence,
      OvulationSource source,
    ) => OvulationEstimate(
      cycleStart: start,
      date: addCalendarDays(start, ovulation),
      source: source,
      evidenceDate: addCalendarDays(start, evidence),
    );

    // Positive LH tests. Ovulation follows the urinary surge by 0.81 ± 0.89
    // days (Johnson et al. 2015). Tests can be wrong, so 5% of the belief
    // stays spread over the month, and half when a later surge followed.
    final positives = [
      for (final entry in cycle)
        if (entry.day >= 3 && isPositiveLhTest(entry.log))
          addCalendarDays(start, entry.day),
    ];
    const lag = {-1: 0.07, 0: 0.30, 1: 0.41, 2: 0.19, 3: 0.03};
    final surges = _surges(positives);
    for (var i = 0; i < surges.length; i++) {
      final day = calendarDaysBetween(start, surges[i]);
      final doubt = i == surges.length - 1 ? 0.05 : 0.5;
      for (var o = 0; o < size; o++) {
        weight[o] *= (1 - doubt) * (lag[o - day] ?? 0) + doubt / 30;
      }
    }
    if (surges.isNotEmpty) {
      final day = calendarDaysBetween(start, surges.last);
      candidates.add(estimate(day + 1, day, OvulationSource.lhTest));
    }

    // A negative test makes ovulation the next day less likely, no more.
    for (final entry in cycle) {
      final result = (entry.log.ovulationTest ?? '').trim().toLowerCase();
      if (result == 'negative' && entry.day + 1 < size) {
        weight[entry.day + 1] *= 0.5;
      }
    }

    final rise = _temperatureShift([
      for (final entry in cycle)
        if (isUndisturbedReading(entry.log))
          (day: entry.day, celsius: entry.log.temperatureCelsius!),
    ], size);
    if (rise != null) {
      for (var o = 0; o < size; o++) {
        weight[o] *= rise.weight[o];
      }
      candidates.add(
        estimate(
          rise.lastLowDay,
          rise.lastLowDay + 1,
          OvulationSource.temperatureRise,
        ),
      );
    }
    return OvulationSignals._(weight, candidates);
  }
}

/// The likelihood of each last low-temperature day, or null without a clear
/// rise. Missing days are fine: every reading counts on its own.
///
/// Readings through ovulation sit around one level and later ones about
/// 0.35 °C higher (Symul et al. 2019 found 0.36), each within 0.15 °C
/// (choice). At least three low and two high readings are needed.
({Float64List weight, int lastLowDay})? _temperatureShift(
  List<({int day, double celsius})> readings,
  int size,
) {
  const step = 0.35;
  const noise = 0.15;
  if (readings.length < 5) return null;

  double misfit(int lowThrough) {
    var mean = 0.0;
    for (final r in readings) {
      mean += r.celsius - (r.day > lowThrough ? step : 0);
    }
    mean /= readings.length;
    var sum = 0.0;
    for (final r in readings) {
      final off = r.celsius - (r.day > lowThrough ? step : 0) - mean;
      sum += off * off;
    }
    return sum / (2 * noise * noise);
  }

  final flat = misfit(readings.last.day);
  final values = Float64List(size)..fillRange(0, size, flat);
  var best = flat;
  int? bestIndex;
  for (var i = 2; i < readings.length - 2; i++) {
    // Any day from this reading to the one before the next fits equally.
    final value = misfit(readings[i].day);
    for (var o = readings[i].day; o < readings[i + 1].day && o < size; o++) {
      values[o] = value;
    }
    if (value < best) {
      best = value;
      bestIndex = i;
    }
  }
  // About twenty to one over "no rise".
  if (bestIndex == null || flat - best < 3) return null;
  final weight = Float64List(size);
  for (var o = 0; o < size; o++) {
    weight[o] = 0.9 * math.exp(best - values[o]) + 0.1 * math.exp(best - flat);
  }
  return (weight: weight, lastLowDay: readings[bestIndex + 1].day - 1);
}
