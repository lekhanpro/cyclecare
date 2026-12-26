import 'dart:math' as math;
import 'dart:typed_data';

import '../../../core/utils/date_helpers.dart';
import 'cycle_length_model.dart';
import 'cycle_models.dart';
import 'cycle_samples.dart';
import 'day_probabilities.dart';
import 'ovulation_signals.dart';

/// How the next cycle length is estimated from history.
enum PredictionMethod {
  /// Up to v2.3: a linearly recency-weighted mean of every included cycle, no
  /// outlier handling, no interval. Kept for comparison.
  legacyWeightedMean,

  /// v2.4: a recency-weighted mean of the last 12 included cycles after
  /// trimming outliers, with a symmetric 80% interval. Kept for comparison.
  robustRange,

  /// v3: a probability for every coming day from [CycleLengthModel], which
  /// allows for unlogged periods, updated for today and for any LH test or
  /// temperature rise.
  skipAware,
}

/// What the person has told the app that changes how much history can say.
class PredictionContext {
  const PredictionContext({
    this.notYetOn,
    this.polycystic = false,
    this.hormonesFrom,
    this.hormonesUntil,
  });

  /// The last day the person confirmed that no period had come.
  final DateTime? notYetOn;

  /// PCOS is among the conditions they chose.
  final bool polycystic;

  /// The last span on hormonal contraception. Bleeds inside it are not
  /// natural cycles, and the cycles after it settle slowly.
  final DateTime? hormonesFrom;
  final DateTime? hormonesUntil;
}

/// Local, explainable cycle forecasts.
///
/// Evidence the design rests on (full citations and measured results in
/// docs/prediction-evaluation.md):
///  • Dates alone cannot beat biological variability: on 186,106 people a
///    neural network was no more than 0.1 days better than a mean at the
///    start of a cycle. The gains come from allowing for unlogged periods and
///    from updating every day a period has not come (Li et al. 2022).
///  • The variation is mostly before ovulation, so once ovulation is dated
///    the period follows it, not the calendar.
///  • Every day from 6 to 21 has at least a 10% chance of being fertile
///    (Wilcox et al. 2000), so the fertile window is wide when little is
///    known.
///
/// Nothing here is a probability of pregnancy or a contraception rule.
class CyclePredictionService {
  const CyclePredictionService({this.method = PredictionMethod.skipAware});

  final PredictionMethod method;

  /// The z value for a two-sided 80% normal interval.
  static const double _z80 = 1.2816;

  /// How many recent cycles inform the estimate. Older history is still
  /// shown everywhere; it just stops steering the forecast.
  static const int _recentCycles = 12;

  /// [nextOnly] skips the cycles after the next one and the per-day chances,
  /// for replaying many past forecasts at once.
  CyclePrediction? buildPrediction({
    required List<CycleEvent> periods,
    required CyclePreferences preferences,
    DateTime? referenceDate,
    List<DailyLog> logs = const [],
    PredictionContext context = const PredictionContext(),
    bool nextOnly = false,
  }) {
    final today = dateOnly(referenceDate ?? DateTime.now());
    final samples = CycleSamples(periods, through: today);
    if (samples.ordered.isEmpty) return null;
    return method == PredictionMethod.skipAware
        ? _buildSkipAware(
            samples,
            preferences,
            logs,
            today,
            context,
            nextOnly: nextOnly,
          )
        : _buildClassic(samples, preferences, logs, today);
  }

  /// How likely an interval must be to hide a period before it is asked about.
  static const double _askAboutGap = 0.6;

  /// The model is no longer worth a date past this 80% range, in days.
  static const int _widestUsefulRange = 21;

  CyclePrediction _buildSkipAware(
    CycleSamples samples,
    CyclePreferences preferences,
    List<DailyLog> logs,
    DateTime today,
    PredictionContext context, {
    required bool nextOnly,
  }) {
    final ordered = samples.ordered;
    final lastStart = dateOnly(ordered.first.startDate);
    final elapsed = calendarDaysBetween(lastStart, today);

    // ── What history says ───────────────────────────────────────────────────
    final from = context.hormonesFrom;
    final until = context.hormonesUntil;
    final natural = [
      for (final sample in samples.included)
        if (from == null ||
            sample.event.startDate.isBefore(from) ||
            (until != null && !sample.event.startDate.isBefore(until)))
          sample,
    ];
    final settling =
        until != null &&
        ordered.where((e) => !e.startDate.isBefore(until)).length <= 9;
    final posterior = CycleLengthModel.instance.learn(
      [
        for (final sample in natural)
          ObservedLength(
            sample.length,
            confirmed: sample.event.lengthConfirmed,
          ),
      ],
      LengthPrior.forPerson(
        age: preferences.profileBirthYear == null
            ? null
            : today.year - preferences.profileBirthYear!,
        statedLength: preferences.averageCycleLength.clamp(15, 100),
        perimenopause: preferences.goal == TrackingGoal.perimenopause,
        afterHormones: settling,
        polycystic: context.polycystic,
      ),
    );
    final gaps = [
      for (final sample in natural.take(nextOnly ? 0 : _recentCycles))
        if (!sample.event.lengthConfirmed &&
            posterior.chanceOfMissedLog(sample.length) >= _askAboutGap)
          MissedPeriodGap(
            eventId: sample.event.id,
            from: dateOnly(sample.event.startDate),
            to: dateOnly(sample.nextEvent.startDate),
          ),
    ];

    // ── The next start, before and after what is known today ────────────────
    final unconditioned = posterior.next;
    final expected = quantile(unconditioned, 0.5);
    final expectedRange = shortestRange(unconditioned, 0.8);

    final notYet = context.notYetOn;
    final saidNotYet = notYet == null
        ? -1
        : calendarDaysBetween(lastStart, notYet);
    // Today still counts until the person says it has not come.
    final earliest = math.max(elapsed, saidNotYet + 1);
    final next = Float64List.fromList(unconditioned);
    for (var d = 0; d < next.length && d < earliest; d++) {
      next[d] = 0;
    }
    final stillPossible = normalise(next);
    // Either the period is late, or it came and was not logged.
    final missed = saidNotYet >= 0 && elapsed - saidNotYet <= 3
        ? 0.0
        : posterior.skipRate *
              (1 - stillPossible) /
              (posterior.skipRate * (1 - stillPossible) + stillPossible);
    final outOfReach = stillPossible < 1e-6;

    // ── Ovulation: every pairing of a next start and a luteal length ────────
    final luteal = estimateLutealLength(
      preferences: preferences,
      periods: ordered,
      logs: logs,
      through: today,
    );
    final signals = OvulationSignals.read(
      cycleStart: lastStart,
      logs: logs,
      through: today,
    );
    final ovulation = Float64List(next.length);
    if (!outOfReach) {
      final updated = Float64List(next.length);
      for (var d = 0; d < next.length; d++) {
        if (next[d] < 1e-12) continue;
        final share = _lutealShares(luteal, d);
        for (var l = 0; l < share.length; l++) {
          final o = d - l - _shortestLuteal;
          if (o < 0) continue;
          final p = next[d] * share[l] * signals.weight[o];
          updated[d] += p;
          ovulation[o] += p;
        }
      }
      normalise(updated);
      normalise(ovulation);
      next.setAll(0, updated);
    }
    final signal = signals.accepted(ovulation);

    final int central;
    final ({int from, int to}) range;
    if (outOfReach) {
      // Far beyond anything the history allows. Nothing useful can be said.
      central = math.max(expected, earliest);
      range = (from: earliest, to: earliest);
    } else {
      central = quantile(next, 0.5);
      range = shortestRange(next, 0.8);
    }

    // ── Period length ───────────────────────────────────────────────────────
    final recorded = _recordedPeriodLengths(ordered, today);
    final periodLength = recorded.isEmpty
        ? preferences.averagePeriodLength.clamp(1, 14)
        : (recorded.reduce((a, b) => a + b) / recorded.length).round();
    final bleeding = PeriodLengths(
      recorded,
      usual: preferences.averagePeriodLength.clamp(1, 14),
    );

    // ── The cycles after it ─────────────────────────────────────────────────
    final typical = expected;
    // The fourth start is only needed to place ovulation in the third cycle.
    final simple = outOfReach || nextOnly;
    final starts = simple
        ? const <Float64List>[]
        : posterior.ahead(next, _forecastCycles + 1);
    final horizon = simple ? 0 : starts.first.length;
    final startChance = Float64List(horizon);
    final bleedingChance = Float64List(horizon);
    final ovulationChance = Float64List(horizon);
    for (var k = 0; k < starts.length; k++) {
      final cycleOvulation = k == 0
          ? ovulation
          : _ovulationBefore(starts[k], luteal, typical);
      for (var x = 0; x < cycleOvulation.length; x++) {
        ovulationChance[x] += cycleOvulation[x];
      }
      if (k == _forecastCycles) break;
      for (var d = 0; d < horizon; d++) {
        final p = starts[k][d];
        if (p < 1e-9) continue;
        startChance[d] += p;
        for (var j = 0; j <= PeriodLengths.maxDays && d + j < horizon; j++) {
          bleedingChance[d + j] += p * bleeding.longerThan(j);
        }
      }
    }
    final current = ordered.first;
    final recordedDays = calendarDaysBetween(
      lastStart,
      current.lastRecordedDay,
    );
    final stillGoing = bleeding.longerThan(recordedDays);
    for (var j = 0; j < horizon && j <= PeriodLengths.maxDays; j++) {
      bleedingChance[j] += j <= recordedDays
          ? 1
          : current.endDate != null || stillGoing <= 0
          ? 0
          : bleeding.longerThan(j) / stillGoing;
    }
    final fertileChance = _fertileFrom(ovulationChance);

    DateTime day(int offset) => addCalendarDays(lastStart, offset);

    final nextPeriodStart = day(central);
    final lutealDays = luteal.forCycle(central).round();
    final ovulationDate = signal?.date ?? day(central - lutealDays);
    final window = outOfReach
        ? (from: central - lutealDays - 5, to: central - lutealDays)
        : _fertileWindow(ovulation);
    final likely = _likeliestFertileRun(ovulation);

    final forecasts = <CycleForecast>[];
    for (var k = 0; k < _forecastCycles && k < starts.length; k++) {
      final start = k == 0 ? central : quantile(starts[k], 0.5);
      final band = k == 0 ? range : shortestRange(starts[k], 0.8);
      final following = quantile(starts[k + 1], 0.5);
      final cycleOvulation = _ovulationBefore(starts[k + 1], luteal, typical);
      final cycleWindow = _fertileWindow(cycleOvulation);
      forecasts.add(
        CycleForecast(
          cycleNumber: k + 1,
          periodStart: day(start),
          periodEnd: day(start + periodLength - 1),
          ovulationDate: day(following - luteal.forCycle(typical).round()),
          fertileWindowStart: day(cycleWindow.from),
          fertileWindowEnd: day(cycleWindow.to),
          pmsWindowStart: day(following - _pmsWindowDays),
          pmsWindowEnd: day(following - 1),
          rangeDays: math.max(start - band.from, band.to - start),
          earliest: day(band.from),
          latest: day(band.to),
        ),
      );
    }

    // ── Descriptive figures ─────────────────────────────────────────────────
    final lengths = [for (final sample in samples.included) sample.length];
    final gapStarts = {for (final gap in gaps) gap.eventId};
    final usual = [
      for (final sample in natural.take(_recentCycles))
        if (!gapStarts.contains(sample.event.id)) sample.length,
    ];
    final variation = _standardDeviation(usual);
    final late = elapsed > expectedRange.to;
    final width = range.to - range.from + 1;
    final variabilityScore = (1 - variation / 12).clamp(0.05, 1).toDouble();
    final sampleScore = (lengths.length / 6).clamp(0.25, 1).toDouble();
    final ovulationDay = calendarDaysBetween(lastStart, ovulationDate) + 1;

    return CyclePrediction(
      nextPeriodStart: nextPeriodStart,
      nextPeriodEnd: day(central + periodLength - 1),
      ovulationDate: ovulationDate,
      fertileWindowStart: day(window.from),
      fertileWindowEnd: day(window.to),
      likelyFertileStart: day(likely.from),
      likelyFertileEnd: day(likely.to),
      averageCycleLength: typical,
      averagePeriodLength: periodLength,
      confidence: (variabilityScore * 0.7 + sampleScore * 0.3)
          .clamp(0.1, 0.99)
          .toDouble(),
      isIrregular: variation >= 4.5,
      cycleDay: elapsed + 1,
      daysUntilPeriod: math.max(0, calendarDaysBetween(today, nextPeriodStart)),
      phase: cyclePhaseOnDay(
        cycleDay: elapsed + 1,
        periodLength: periodLength,
        ovulationDay: ovulationDay,
      ).label,
      isLate: late,
      daysLate: late ? elapsed - expected : 0,
      pmsWindowStart: addCalendarDays(nextPeriodStart, -_pmsWindowDays),
      pmsWindowEnd: addCalendarDays(nextPeriodStart, -1),
      cycleLengthVariation: variation,
      cyclesTracked: lengths.length,
      excludedCycles: samples.completed
          .where((sample) => sample.event.excludeFromPredictions)
          .length,
      shortestCycle: lengths.isEmpty ? null : lengths.reduce(math.min),
      longestCycle: lengths.isEmpty ? null : lengths.reduce(math.max),
      upcomingCycles: forecasts,
      nextPeriodEarliest: day(range.from),
      nextPeriodLatest: day(range.to),
      periodRangeDays: math.max(central - range.from, range.to - central),
      originalPeriodStart: day(expected),
      originalPeriodLatest: day(expectedRange.to),
      lutealLength: lutealDays,
      lutealSource: luteal.source,
      lutealObservations: luteal.observations,
      ovulationSource: signal?.source ?? OvulationSource.calendar,
      ovulationEvidenceDate: signal?.evidenceDate,
      currentCycleLength: central,
      cyclesUsed: usual.length,
      outlierCycles: gaps.length,
      missedPeriodGaps: gaps,
      missedLogProbability: missed,
      isTimingUnknown:
          outOfReach || missed >= 0.5 || width > _widestUsefulRange,
      days: simple
          ? null
          : DayProbabilities(
              cycleStart: lastStart,
              starts: startChance,
              bleeding: bleedingChance,
              ovulation: ovulationChance,
              fertile: fertileChance,
            ),
    );
  }

  static const int _shortestLuteal = 5;
  static const int _longestLuteal = 20;

  /// Probability of each luteal length from [_shortestLuteal] in a cycle of
  /// [length] days.
  static Float64List _lutealShares(LutealEstimate luteal, int length) {
    final centre = luteal.forCycle(length);
    final shares = Float64List(_longestLuteal - _shortestLuteal + 1);
    for (var i = 0; i < shares.length; i++) {
      final z = (i + _shortestLuteal - centre) / luteal.spreadDays;
      shares[i] = math.exp(-0.5 * z * z);
    }
    normalise(shares);
    return shares;
  }

  static Float64List _ovulationBefore(
    Float64List starts,
    LutealEstimate luteal,
    int typical,
  ) {
    final shares = _lutealShares(luteal, typical);
    final result = Float64List(starts.length);
    for (var d = 0; d < starts.length; d++) {
      if (starts[d] < 1e-9) continue;
      for (var i = 0; i < shares.length; i++) {
        final o = d - i - _shortestLuteal;
        if (o >= 0) result[o] += starts[d] * shares[i];
      }
    }
    return result;
  }

  /// The five days before ovulation and the day itself (Wilcox et al. 1995).
  static Float64List _fertileFrom(Float64List ovulation) {
    final result = Float64List(ovulation.length);
    for (var x = 0; x < result.length; x++) {
      for (var j = 0; j <= 5 && x + j < ovulation.length; j++) {
        result[x] += ovulation[x + j];
      }
    }
    return result;
  }

  /// Every day that is fertile if ovulation falls where it does four times in
  /// five. Wide when little is known, which is what the evidence shows.
  static ({int from, int to}) _fertileWindow(Float64List ovulation) => (
    from: math.max(0, quantile(ovulation, 0.1) - 5),
    to: quantile(ovulation, 0.9),
  );

  /// The six days in a row most likely to be the fertile window.
  static ({int from, int to}) _likeliestFertileRun(Float64List ovulation) {
    final fertile = _fertileFrom(ovulation);
    var best = 0;
    var bestSum = -1.0;
    for (var x = 0; x + 5 < fertile.length; x++) {
      var sum = 0.0;
      for (var j = 0; j <= 5; j++) {
        sum += fertile[x + j];
      }
      if (sum > bestSum + 1e-12) {
        bestSum = sum;
        best = x;
      }
    }
    return (from: best, to: best + 5);
  }

  static List<int> _recordedPeriodLengths(
    List<CycleEvent> periods,
    DateTime today,
  ) => [
    for (final period in periods)
      if (!period.excludeFromPredictions &&
          period.endDate != null &&
          !dateOnly(period.endDate!).isAfter(today))
        if (calendarDaysBetween(period.startDate, period.endDate!) + 1
            case final length when length >= 1 && length <= 14)
          length,
  ];

  /// The v2.3 and v2.4 forecasts, unchanged, for docs/prediction-evaluation.md
  /// and the historical replay.
  CyclePrediction _buildClassic(
    CycleSamples samples,
    CyclePreferences preferences,
    List<DailyLog> logs,
    DateTime today,
  ) {
    final ordered = samples.ordered;
    final periods = ordered;

    // Newest first.
    final cycleLengths = samples.included
        .map((sample) => sample.length)
        .toList();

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
        : _classicLuteal(preferences, periods, logs, today);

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
            calendarDaysBetween(lastStart, signal.date) +
            luteal.days.toDouble();
        // A signal dates ovulation to about ±1 day; the luteal length adds
        // its own spread. Both are far steadier than the follicular phase.
        final signalSigma = math.sqrt(
          luteal.spreadDays * luteal.spreadDays + 1.0,
        );
        if (signalLength >= 15 && signalLength <= 90) {
          final wCal = 1 / (sigma * sigma);
          final wSig = 1 / (signalSigma * signalSigma);
          currentLength =
              (currentLength * wCal + signalLength * wSig) / (wCal + wSig);
          sigma = math.sqrt(1 / (wCal + wSig));
          ovulationSource = signal.source;
          signalOvulation = signal.date;
        }
      }
    }

    final currentCycleLength = currentLength.round().clamp(15, 90);
    final rangeDays = legacy
        ? 0
        : math
              .max(
                ovulationSource == OvulationSource.calendar &&
                        estimate.cyclesUsed < 6
                    ? 2
                    : 1,
                (_z80 * sigma).ceil(),
              )
              .clamp(1, 10);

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
        : math.sqrt(sigma * sigma + luteal.spreadDays * luteal.spreadDays);
    final widen = legacy
        ? 0
        : ((_z80 * ovulationSigma).round() - 2).clamp(0, 3);
    final fertileStart = _addDays(ovulationDate, -5 - widen);
    final fertileEnd = legacy
        ? _addDays(ovulationDate, 1)
        : _addDays(ovulationDate, widen);

    final cycleDay = calendarDaysBetween(lastStart, today) + 1;
    final ovulationCycleDay = calendarDaysBetween(lastStart, ovulationDate) + 1;
    final phase = cyclePhaseOnDay(
      cycleDay: cycleDay,
      periodLength: averagePeriodLength,
      ovulationDay: ovulationCycleDay,
    ).label;
    final stdDev = _standardDeviation(cycleLengths);
    final variabilityScore = (1 - (stdDev / 12)).clamp(0.05, 1).toDouble();
    final sampleScore = (cycleLengths.length / 6).clamp(0.25, 1).toDouble();
    final daysLate = isLate
        ? calendarDaysBetween(expectedPeriodStart, today)
        : 0;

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
      daysUntilPeriod: isLate ? 0 : calendarDaysBetween(today, nextPeriodStart),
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
      nextPeriodEarliest: legacy ? null : _addDays(nextPeriodStart, -rangeDays),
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
          ? math
                .max(
                  firstRangeDays,
                  (_z80 * cycleSigma * math.sqrt(i + 1.0)).ceil(),
                )
                .clamp(1, 14)
          : 0;
      final sigmaNext = cycleSigma * math.sqrt(i + 2.0);
      final widen = widenFertile
          ? ((_z80 *
                            math.sqrt(
                              sigmaNext * sigmaNext +
                                  lutealSpread * lutealSpread,
                            ))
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
          fertileWindowEnd: _addDays(ovulation, widenFertile ? widen : 1),
          pmsWindowStart: _addDays(nextStart, -_pmsWindowDays),
          pmsWindowEnd: _addDays(nextStart, -1),
          rangeDays: range,
        ),
      );
    }

    return forecasts;
  }

  /// v2.4: the personal mean, shrunk by two virtual cycles at the prior.
  LutealEstimate _classicLuteal(
    CyclePreferences preferences,
    List<CycleEvent> periods,
    List<DailyLog> logs,
    DateTime today,
  ) {
    final prior = preferences.lutealPhaseLengthChosen
        ? preferences.lutealPhaseLength
        : kTypicalLutealDays;
    final excluded = {
      for (final period in periods)
        if (period.excludeFromPredictions) dateOnly(period.startDate),
    };
    final observed = [
      for (final estimate in estimateOvulations(
        periods: periods,
        logs: logs,
        through: today,
      ))
        if (estimate.isComplete && !excluded.contains(estimate.cycleStart))
          if (estimate.lutealDays! >= kMinObservedLutealDays &&
              estimate.lutealDays! <= kMaxObservedLutealDays)
            estimate.lutealDays!,
    ];
    final n = observed.length;
    final sum = observed.fold<int>(0, (a, b) => a + b);
    var spread = n == 0 ? 2.0 : 1.5;
    if (n >= 3) {
      final mean = sum / n;
      final squares = observed.fold<double>(
        0,
        (a, b) => a + (b - mean) * (b - mean),
      );
      spread = math.sqrt(squares / (n - 1)).clamp(1.0, 2.5);
    }
    return LutealEstimate(
      days: ((prior * 2 + sum) / (2 + n)).round().clamp(9, 17),
      source: n > 0
          ? LutealSource.learned
          : preferences.lutealPhaseLengthChosen
          ? LutealSource.yourSetting
          : LutealSource.typical,
      observations: n,
      spreadDays: spread,
    );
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
      weight = math.max(1, weight - 1);
    }
    return (total / totalWeight).round().clamp(21, 45);
  }

  int _averagePeriodLength(List<CycleEvent> periods, int fallback) {
    final lengths = periods
        .where((period) => period.endDate != null)
        .map(
          (period) =>
              calendarDaysBetween(period.startDate, period.endDate!) + 1,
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
        values
            .map((value) => math.pow(value - mean, 2))
            .reduce((a, b) => a + b) /
        values.length;
    return math.sqrt(variance);
  }

  static DateTime _addDays(DateTime day, int days) =>
      addCalendarDays(day, days);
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
///    cycles. From four on, cycles further than math.max(6, 3 × 1.4826 × MAD) days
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
    final mad = _median(recent.map((v) => (v - m).abs().toDouble()).toList());
    final threshold = math.max(6.0, 3 * 1.4826 * mad);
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
    final w = math.pow(0.5, i / _halfLifeCycles).toDouble();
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
  final sd = math.sqrt(
    kept.map((v) => (v - mean) * (v - mean)).reduce((a, b) => a + b) / (n - 1),
  );
  final s = math.max(1.0, sd);
  return CycleLengthEstimate(
    length: length,
    sigma: s * math.sqrt(1 + 1 / n),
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
