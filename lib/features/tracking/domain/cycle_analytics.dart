import 'dart:math';

import '../../../core/utils/date_helpers.dart';
import 'cycle_models.dart';
import 'ovulation_signals.dart';
import 'cycle_samples.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Cycle analytics
//
// Pure functions over logged history. No Flutter imports, no I/O — everything
// here is derived from the periods and daily logs already in memory, so it is
// cheap to recompute and trivial to test.
//
// The guiding constraint: never present a pattern the data cannot support.
// Menstrual tracking data is small and noisy — a handful of cycles, sparse
// logging, self-reported severity. Each result below carries the sample size
// that produced it, and the thresholds are set so a coincidence in three data
// points does not get rendered as a finding.
// ─────────────────────────────────────────────────────────────────────────────

/// One completed cycle, bounded by two consecutive period starts.
class CycleRecord {
  const CycleRecord({
    required this.index,
    required this.start,
    required this.end,
    required this.length,
    this.periodLength,
    this.excludedFromPredictions = false,
    this.exclusionReason,
  });

  /// 1 = most recent completed cycle.
  final int index;

  final DateTime start;

  /// Day before the next period began.
  final DateTime end;

  /// Total days from this period's start to the next one.
  final int length;

  /// Bleeding days, when an end date was recorded.
  final int? periodLength;
  final bool excludedFromPredictions;
  final String? exclusionReason;

  /// Deviation from a supplied average, in days. Positive means longer.
  int deviationFrom(int average) => length - average;
}

/// How strongly a symptom clusters in one phase of the cycle.
class SymptomPattern {
  const SymptomPattern({
    required this.symptom,
    required this.occurrences,
    required this.dominantPhase,
    required this.lift,
    required this.shareInDominantPhase,
  });

  final String symptom;

  /// Total number of days this symptom was logged.
  final int occurrences;

  final CyclePhase dominantPhase;

  /// How much more often the symptom appears in [dominantPhase] than chance
  /// would predict. 1.0 means exactly as often as that phase's share of days;
  /// 2.0 means twice as often.
  ///
  /// Expressed as lift rather than a raw count because phases have very
  /// different lengths — the luteal phase is roughly twice the menstrual
  /// phase, so a raw tally would always crown it.
  final double lift;

  /// Fraction of this symptom's occurrences that fell in [dominantPhase].
  final double shareInDominantPhase;

  /// Whether this is worth showing the user.
  ///
  /// Requires both a real effect (40% more often than chance) and enough
  /// observations that the effect isn't one coincidental week.
  bool get isMeaningful => lift >= 1.4 && occurrences >= 4;

  /// Plain-language summary. Avoids implying causation — the data supports
  /// "these co-occur", never "this causes that".
  String get description {
    final percent = (shareInDominantPhase * 100).round();
    return '$percent% of your $symptom logs land in your '
        '${dominantPhase.label.toLowerCase()} phase.';
  }
}

/// A basal body temperature reading placed within its cycle.
class TemperaturePoint {
  const TemperaturePoint({
    required this.date,
    required this.celsius,
    required this.cycleDay,
    this.context = const [],
  });

  final DateTime date;
  final double celsius;
  final int cycleDay;
  final List<String> context;
}

/// Fertility-awareness temperature analysis for the current cycle.
class TemperatureAnalysis {
  const TemperatureAnalysis({
    required this.points,
    this.coverline,
    this.thermalShiftDay,
  });

  final List<TemperaturePoint> points;

  /// The classic fertility-awareness coverline: slightly above the highest of
  /// the six readings preceding the rise. Temperatures sustained above it
  /// may describe a temperature pattern, never confirmation of ovulation.
  final double? coverline;

  /// Cycle day the sustained rise began, when one is detectable.
  final int? thermalShiftDay;

  bool get hasEnoughData => points.length >= 9;
}

/// A single value plotted over time, for the trend charts.
class TrendPoint {
  const TrendPoint({required this.label, required this.value, this.date});

  final String label;
  final double value;
  final DateTime? date;
}

class CycleAnalytics {
  const CycleAnalytics({
    required this.periods,
    required this.logs,
    required this.preferences,
  });

  final List<CycleEvent> periods;
  final List<DailyLog> logs;
  final CyclePreferences preferences;

  // ── Cycle history ─────────────────────────────────────────────────────────

  /// Completed cycles, most recent first.
  ///
  /// The in-progress cycle is excluded: its length isn't known until the next
  /// period arrives, and including a partial value would drag every average
  /// downward.
  List<CycleRecord> cycleHistory({bool includeExcluded = false}) {
    final samples = CycleSamples(periods);
    final records = <CycleRecord>[];
    for (final sample in samples.completed) {
      if (!sample.isInLearningRange) continue;
      if (!includeExcluded && !sample.isIncluded) continue;
      final start = dateOnly(sample.event.startDate);
      final next = dateOnly(sample.nextEvent.startDate);
      final length = sample.length;

      records.add(
        CycleRecord(
          index: records.length + 1,
          start: start,
          end: addCalendarDays(next, -1),
          length: length,
          periodLength: _periodLengthFor(start),
          excludedFromPredictions: sample.event.excludeFromPredictions,
          exclusionReason: sample.event.predictionExclusionReason,
        ),
      );
    }
    return records;
  }

  List<TrendPoint> cycleLengthTrend() {
    final history = cycleHistory().reversed.toList();
    return [
      for (final record in history)
        TrendPoint(
          label: shortDate(record.start),
          value: record.length.toDouble(),
          date: record.start,
        ),
    ];
  }

  List<TrendPoint> periodLengthTrend() {
    final history = cycleHistory().reversed.toList();
    return [
      for (final record in history)
        if (record.periodLength != null)
          TrendPoint(
            label: shortDate(record.start),
            value: record.periodLength!.toDouble(),
            date: record.start,
          ),
    ];
  }

  // ── Symptom / phase correlation ───────────────────────────────────────────

  /// Symptoms ranked by how strongly they cluster in a single phase.
  ///
  /// Only logs that fall inside a known cycle are counted; a symptom logged
  /// before the first recorded period has no phase to belong to.
  List<SymptomPattern> symptomPatterns() {
    final phaseByDate = _phaseByDate();
    if (phaseByDate.isEmpty) return const [];

    // Denominator: how many tracked days each phase accounts for. Without
    // this the longest phase always looks the most symptomatic.
    final daysPerPhase = <CyclePhase, int>{};
    for (final phase in phaseByDate.values) {
      daysPerPhase[phase] = (daysPerPhase[phase] ?? 0) + 1;
    }
    final totalDays = phaseByDate.length;

    final countsBySymptom = <String, Map<CyclePhase, int>>{};
    for (final log in logs) {
      final phase = phaseByDate[dateOnly(log.date)];
      if (phase == null) continue;
      for (final symptom in log.symptoms) {
        final byPhase = countsBySymptom.putIfAbsent(symptom, () => {});
        byPhase[phase] = (byPhase[phase] ?? 0) + 1;
      }
    }

    final patterns = <SymptomPattern>[];
    countsBySymptom.forEach((symptom, byPhase) {
      final total = byPhase.values.fold(0, (sum, value) => sum + value);
      if (total == 0) return;

      CyclePhase? best;
      var bestLift = 0.0;
      var bestShare = 0.0;

      byPhase.forEach((phase, count) {
        final phaseDays = daysPerPhase[phase] ?? 0;
        // The ovulation phase is a single day per cycle, so one or two logs
        // there would look like a strong pattern. Four cannot be a coincidence
        // of one or two cycles.
        if (phaseDays == 0) return;
        if (phase == CyclePhase.ovulation && count < 4) return;
        final expectedShare = phaseDays / totalDays;
        final actualShare = count / total;
        final lift = actualShare / expectedShare;
        if (lift > bestLift) {
          best = phase;
          bestLift = lift;
          bestShare = actualShare;
        }
      });

      if (best == null) return;
      patterns.add(
        SymptomPattern(
          symptom: symptom,
          occurrences: total,
          dominantPhase: best!,
          lift: bestLift,
          shareInDominantPhase: bestShare,
        ),
      );
    });

    patterns.sort((a, b) => b.lift.compareTo(a.lift));
    return patterns;
  }

  /// Most frequently logged symptoms overall, highest first.
  List<({String symptom, int count})> topSymptoms({int limit = 6}) {
    final counts = <String, int>{};
    for (final log in logs) {
      for (final symptom in log.symptoms) {
        counts[symptom] = (counts[symptom] ?? 0) + 1;
      }
    }
    final entries = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return [
      for (final entry in entries.take(limit))
        (symptom: entry.key, count: entry.value),
    ];
  }

  /// How often each mood was logged.
  List<({String mood, int count})> moodDistribution() {
    final counts = <String, int>{};
    for (final log in logs) {
      final mood = log.mood;
      if (mood == null || mood.isEmpty) continue;
      counts[mood] = (counts[mood] ?? 0) + 1;
    }
    final entries = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return [for (final entry in entries) (mood: entry.key, count: entry.value)];
  }

  // ── Temperature ───────────────────────────────────────────────────────────

  /// Basal temperature analysis for the cycle containing [reference].
  TemperatureAnalysis temperatureAnalysis({DateTime? reference}) {
    final today = dateOnly(reference ?? DateTime.now());
    final cycleStart = _cycleStartFor(today);
    if (cycleStart == null) {
      return const TemperatureAnalysis(points: []);
    }

    final points = <TemperaturePoint>[];
    for (final log in logs) {
      final temperature = log.temperatureCelsius;
      if (temperature == null) continue;
      final date = dateOnly(log.date);
      if (date.isBefore(cycleStart) || date.isAfter(today)) continue;
      points.add(
        TemperaturePoint(
          date: date,
          celsius: temperature,
          cycleDay: calendarDaysBetween(cycleStart, date) + 1,
          context: log.temperatureContext,
        ),
      );
    }
    points.sort((a, b) => a.cycleDay.compareTo(b.cycleDay));

    final shift = _detectThermalShift(
      points
          .where(
            (p) =>
                p.context.isNotEmpty &&
                p.context.every((c) => c == 'Usual conditions'),
          )
          .toList(),
    );
    return TemperatureAnalysis(
      points: points,
      coverline: shift?.coverline,
      thermalShiftDay: shift?.day,
    );
  }

  /// Describes a sustained rise across nine consecutive undisturbed readings.
  /// This heuristic is not a validated ovulation or contraception decision rule.
  ({double coverline, int day})? _detectThermalShift(
    List<TemperaturePoint> points,
  ) {
    const lookback = 6;
    const sustained = 3;
    if (points.length < lookback + sustained) return null;

    for (var i = lookback; i <= points.length - sustained; i++) {
      final window = points.sublist(i - lookback, i + sustained);
      if (List.generate(
        window.length - 1,
        (j) => window[j + 1].cycleDay - window[j].cycleDay,
      ).any((gap) => gap != 1))
        continue;
      final baseline = points
          .sublist(i - lookback, i)
          .map((point) => point.celsius)
          .reduce(max);
      final coverline = baseline + 0.1;

      final risen = points
          .sublist(i, i + sustained)
          .every((point) => point.celsius >= coverline - 1e-9);

      if (risen) {
        return (coverline: coverline, day: points[i].cycleDay);
      }
    }
    return null;
  }

  // ── Wellness averages ─────────────────────────────────────────────────────

  /// Mean self-rated pain over days a rating was recorded. An explicit 0 (no
  /// pain) counts; a day without a rating is skipped, never read as 0.
  double? averagePainLevel() => _average(
    logs.map((log) => log.painLevel?.toDouble()).whereType<double>(),
  );

  double? averageSleepHours() =>
      _average(logs.map((log) => log.sleepHours).whereType<double>());

  /// Mean water over days water was recorded. An explicit 0 counts.
  double? averageWaterMl() =>
      _average(logs.map((log) => log.waterMl?.toDouble()).whereType<double>());

  List<TrendPoint> weightTrend({int limit = 30}) {
    final entries = logs.where((log) => log.weightKg != null).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    final recent = entries.length > limit
        ? entries.sublist(entries.length - limit)
        : entries;
    return [
      for (final log in recent)
        TrendPoint(
          label: shortDate(log.date),
          value: log.weightKg!,
          date: log.date,
        ),
    ];
  }

  /// Recorded pain ratings, explicit 0 included, oldest first.
  List<TrendPoint> painTrend({int limit = 30}) {
    final entries = logs.where((log) => log.painLevel != null).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    final recent = entries.length > limit
        ? entries.sublist(entries.length - limit)
        : entries;
    return [
      for (final log in recent)
        TrendPoint(
          label: shortDate(log.date),
          value: log.painLevel!.toDouble(),
          date: log.date,
        ),
    ];
  }

  /// Consecutive days logged up to and including today.
  ///
  /// Counted backwards from today and stopping at the first gap, so the number
  /// always means "streak I could break tomorrow" rather than a personal best.
  int loggingStreak({DateTime? reference}) {
    if (logs.isEmpty) return 0;
    final logged = logs.map((log) => dateOnly(log.date)).toSet();
    var cursor = dateOnly(reference ?? DateTime.now());

    // Today not being logged yet shouldn't zero a real streak before bedtime.
    if (!logged.contains(cursor)) {
      cursor = addCalendarDays(cursor, -1);
    }

    var streak = 0;
    while (logged.contains(cursor)) {
      streak++;
      cursor = addCalendarDays(cursor, -1);
    }
    return streak;
  }

  /// Share of the last [days] days that have a log, 0–1.
  double loggingConsistency({int days = 30, DateTime? reference}) {
    if (days <= 0) return 0;
    final today = dateOnly(reference ?? DateTime.now());
    final start = addCalendarDays(today, 1 - days);
    final logged = logs
        .map((log) => dateOnly(log.date))
        .where((date) => !date.isBefore(start) && !date.isAfter(today))
        .toSet();
    return logged.length / days;
  }

  // ── Internals ─────────────────────────────────────────────────────────────

  /// Unique period start dates, most recent first.
  List<DateTime> _sortedPeriodStarts() {
    return CycleSamples(
      periods,
    ).ordered.map((event) => dateOnly(event.startDate)).toList();
  }

  int? _periodLengthFor(DateTime start) {
    for (final period in periods) {
      if (!isSameDate(period.startDate, start)) continue;
      final end = period.endDate;
      if (end == null) return null;
      final length = calendarDaysBetween(start, end) + 1;
      if (length < 1 || length > 14) return null;
      return length;
    }
    return null;
  }

  /// The period start that opens the cycle containing [date].
  DateTime? _cycleStartFor(DateTime date) {
    final target = dateOnly(date);
    for (final start in _sortedPeriodStarts()) {
      if (!start.isAfter(target)) return start;
    }
    return null;
  }

  /// Maps every tracked day to the phase it fell in.
  ///
  /// Phase boundaries are derived per cycle from that cycle's own length rather
  /// than from a global average — an irregular cycle's luteal phase stays
  /// anchored to when the next period actually arrived, which is the whole
  /// point of tracking it.
  /// Phase for every day inside a completed cycle. Days outside one (before
  /// the first period, or in the cycle still in progress) are absent.
  Map<DateTime, CyclePhase> phaseByDate() => _phaseByDate();

  Map<DateTime, CyclePhase> _phaseByDate() {
    final starts = _sortedPeriodStarts();
    if (starts.length < 2) return const {};

    final result = <DateTime, CyclePhase>{};
    // A cycle with a logged LH test or temperature rise uses its own dated
    // ovulation; others use the person's (possibly learned) luteal length.
    final luteal = estimateLutealLength(
      preferences: preferences,
      periods: periods,
      logs: logs,
    );
    final dated = {
      for (final e in estimateOvulations(periods: periods, logs: logs))
        if (e.isComplete) e.cycleStart: e.date,
    };

    final excluded = {
      for (final period in periods)
        if (period.excludeFromPredictions) dateOnly(period.startDate),
    };
    for (var i = 0; i < starts.length - 1; i++) {
      final start = starts[i + 1];
      if (excluded.contains(start)) continue;
      final nextStart = starts[i];
      final length = calendarDaysBetween(start, nextStart);
      if (length < 15 || length > 90) continue;

      final periodLength =
          _periodLengthFor(start) ??
          preferences.averagePeriodLength.clamp(2, 10);
      final datedOvulation = dated[start];
      final ovulationDay = datedOvulation != null
          ? calendarDaysBetween(start, datedOvulation) + 1
          : length - luteal.forCycle(length).round() + 1;

      for (var day = 1; day <= length; day++) {
        final date = addCalendarDays(start, day - 1);
        result[date] = cyclePhaseOnDay(
          cycleDay: day,
          periodLength: periodLength,
          ovulationDay: ovulationDay,
        );
      }
    }

    return result;
  }

  double? _average(Iterable<double> values) {
    final list = values.toList();
    if (list.isEmpty) return null;
    return list.reduce((a, b) => a + b) / list.length;
  }
}
