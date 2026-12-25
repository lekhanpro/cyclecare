import 'dart:math' as math;

import '../../../core/utils/date_helpers.dart';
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

/// How many "virtual" typical cycles the luteal prior is worth. Two keeps a
/// single odd observation from swinging the estimate while letting three or
/// four consistent cycles dominate.
const int kLutealPriorWeight = 2;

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
  learned;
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
  });

  /// Whole days, 9..17.
  final int days;
  final LutealSource source;

  /// Usable personal observations behind a [LutealSource.learned] value.
  final int observations;

  /// Typical day-to-day spread of the luteal length behind this estimate, in
  /// days: the population figure (about 2) until the person's own
  /// observations show something narrower.
  final double spreadDays;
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

  final byDay = <DateTime, DailyLog>{};
  for (final log in logs) {
    final day = dateOnly(log.date);
    if (day.isAfter(today)) continue;
    byDay[day] = log;
  }

  final estimates = <OvulationEstimate>[];
  for (var i = 0; i < starts.length; i++) {
    final cycleStart = dateOnly(starts[i].startDate);
    final nextStart = i == 0 ? null : dateOnly(starts[i - 1].startDate);
    final lastDay = nextStart == null
        ? today
        : addCalendarDays(nextStart, -1);
    if (lastDay.isBefore(cycleStart)) continue;

    DateTime? firstPositive;
    final readings = <DateTime, double>{};
    for (var day = cycleStart;
        !day.isAfter(lastDay);
        day = DateTime(day.year, day.month, day.day + 1)) {
      final log = byDay[day];
      if (log == null) continue;
      final cycleDay = calendarDaysBetween(cycleStart, day) + 1;
      if (firstPositive == null && cycleDay > 3 && isPositiveLhTest(log)) {
        firstPositive = day;
      }
      if (isUndisturbedReading(log)) readings[day] = log.temperatureCelsius!;
    }

    if (firstPositive != null) {
      estimates.add(OvulationEstimate(
        cycleStart: cycleStart,
        date: DateTime(
            firstPositive.year, firstPositive.month, firstPositive.day + 1),
        source: OvulationSource.lhTest,
        evidenceDate: firstPositive,
        nextCycleStart: nextStart,
      ));
      continue;
    }
    final rise = sustainedTemperatureRise(readings);
    if (rise != null) {
      estimates.add(OvulationEstimate(
        cycleStart: cycleStart,
        date: DateTime(rise.year, rise.month, rise.day - 1),
        source: OvulationSource.temperatureRise,
        evidenceDate: rise,
        nextCycleStart: nextStart,
      ));
    }
  }
  return estimates;
}

/// The luteal length to forecast with.
///
/// With no personal observations it is the person's own setting when they
/// chose one, otherwise [kTypicalLutealDays]. Each completed cycle with an
/// LH or temperature signal (and not excluded from predictions) adds an
/// observation, and the estimate is the shrunken mean
///
///     L = (prior × k + Σ observed) / (k + n),   k = [kLutealPriorWeight]
///
/// rounded and held to 9..17 days, so three or four consistent cycles move
/// it most of the way to the person's own value while one odd cycle cannot.
LutealEstimate estimateLutealLength({
  required CyclePreferences preferences,
  required List<CycleEvent> periods,
  required List<DailyLog> logs,
  DateTime? through,
}) {
  final prior = preferences.lutealPhaseLengthChosen
      ? preferences.lutealPhaseLength
      : kTypicalLutealDays;
  final priorSource = preferences.lutealPhaseLengthChosen
      ? LutealSource.yourSetting
      : LutealSource.typical;

  final excludedStarts = {
    for (final p in periods)
      if (p.excludeFromPredictions) dateOnly(p.startDate),
  };
  final observed = <int>[
    for (final e in estimateOvulations(
      periods: periods,
      logs: logs,
      through: through,
    ))
      if (e.isComplete &&
          !excludedStarts.contains(e.cycleStart) &&
          e.lutealDays! >= kMinObservedLutealDays &&
          e.lutealDays! <= kMaxObservedLutealDays)
        e.lutealDays!,
  ];

  if (observed.isEmpty) {
    return LutealEstimate(
      days: prior.clamp(9, 17),
      source: priorSource,
      observations: 0,
      spreadDays: 2,
    );
  }
  final n = observed.length;
  final sum = observed.fold<int>(0, (a, b) => a + b);
  final mean = (prior * kLutealPriorWeight + sum) / (kLutealPriorWeight + n);
  double spread = 2;
  if (n >= 3) {
    final m = sum / n;
    final sd = math.sqrt(
      observed.map((v) => (v - m) * (v - m)).reduce((a, b) => a + b) /
          (n - 1),
    );
    // Never claim more precision than about one day: LH dating itself is
    // ±1 day.
    spread = sd.clamp(1.0, 2.5);
  } else {
    spread = 1.5;
  }
  return LutealEstimate(
    days: mean.round().clamp(9, 17),
    source: LutealSource.learned,
    observations: n,
    spreadDays: spread,
  );
}
