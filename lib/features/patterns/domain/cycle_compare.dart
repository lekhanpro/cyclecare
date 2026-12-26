import 'dart:math' as math;

import '../../../core/utils/calendar_day.dart';
import '../../tracking/domain/cycle_analytics.dart';
import '../../tracking/domain/cycle_models.dart';
import '../../tracking/domain/insights_extras.dart' show minCyclesForInsight;
import 'pattern_items.dart' show isCatalogueSymptom;

// ─────────────────────────────────────────────────────────────────────────────
// Two cycles side by side, by cycle day
//
// Pure Dart. A cycle is a recorded period start to the day before the next
// one. "This cycle" runs from the latest start to today. "Usual" is made from
// finished cycles only: what was logged on a cycle day in at least half of
// the finished cycles that logged that day, so one odd cycle does not make
// the usual. Nothing here is an estimate.
// ─────────────────────────────────────────────────────────────────────────────

enum CompareKind { finished, current, usual }

/// What can be put on one side.
class CycleChoice {
  const CycleChoice._({
    required this.kind,
    required this.id,
    this.start,
    this.length,
    this.excluded = false,
  });

  factory CycleChoice.finished(CycleRecord cycle) => CycleChoice._(
    kind: CompareKind.finished,
    id: 'cycle:${calendarDay(cycle.start).toIso8601String().substring(0, 10)}',
    start: calendarDay(cycle.start),
    length: cycle.length,
    excluded: cycle.excludedFromPredictions,
  );

  factory CycleChoice.current(DateTime start, DateTime today) => CycleChoice._(
    kind: CompareKind.current,
    id: 'current',
    start: calendarDay(start),
    length: calendarDaysBetween(start, today) + 1,
  );

  static const usual = CycleChoice._(kind: CompareKind.usual, id: 'usual');

  final CompareKind kind;
  final String id;

  /// First day. Null for [usual].
  final DateTime? start;

  /// Days so far for the current cycle; null for [usual].
  final int? length;

  /// Left out of estimates by the person. Still theirs to compare.
  final bool excluded;

  @override
  bool operator ==(Object other) => other is CycleChoice && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// One cycle day of one side.
class ComparedDay {
  const ComparedDay({
    required this.day,
    this.logged = false,
    this.inPeriod = false,
    this.flow,
    this.pain,
    this.moods = const [],
    this.symptoms = const [],
    this.temperature,
  });

  /// 1 for the first day of the period.
  final int day;
  final bool logged;

  /// Inside a recorded period (start to recorded end).
  final bool inPeriod;

  /// As logged; null when not logged.
  final FlowIntensity? flow;
  final int? pain;
  final List<String> moods;
  final List<String> symptoms;
  final double? temperature;

  bool get bleeding =>
      (inPeriod && flow != FlowIntensity.none) ||
      (flow != null && flow != FlowIntensity.none);
}

/// One side, worked out.
class ComparedCycle {
  const ComparedCycle({
    required this.choice,
    required this.days,
    required this.length,
    required this.periodDays,
    required this.loggedDays,
    required this.cyclesUsed,
  });

  final CycleChoice choice;

  /// Day 1 first. As long as [length], or the longest usual day.
  final List<ComparedDay> days;

  /// Days in the cycle: so far for the current one, the median for usual.
  final int length;

  /// Days with bleeding logged (or within the recorded period). For usual,
  /// the median over finished cycles.
  final int periodDays;

  /// Days with anything logged. For usual, the median.
  final int loggedDays;

  /// Finished cycles behind [CompareKind.usual]; 1 otherwise.
  final int cyclesUsed;

  ComparedDay? dayAt(int day) =>
      day >= 1 && day <= days.length ? days[day - 1] : null;

  int? get highestPain => days
      .map((d) => d.pain)
      .whereType<int>()
      .fold<int?>(null, (a, b) => a == null || b > a ? b : a);

  /// Cycle days each symptom was logged on, most days first.
  Map<String, List<int>> get symptomDays => _byLabel((d) => d.symptoms);

  /// Cycle days each mood was logged on, most days first.
  Map<String, List<int>> get moodDays => _byLabel((d) => d.moods);

  Map<String, List<int>> _byLabel(List<String> Function(ComparedDay) of) {
    final out = <String, List<int>>{};
    for (final d in days) {
      for (final label in of(d)) {
        (out[label] ??= []).add(d.day);
      }
    }
    final keys = out.keys.toList()
      ..sort((a, b) => out[b]!.length.compareTo(out[a]!.length));
    return {for (final k in keys) k: out[k]!};
  }

  List<({int day, double celsius})> get temperatures => [
    for (final d in days)
      if (d.temperature case final t?) (day: d.day, celsius: t),
  ];
}

/// Everything the page needs to offer choices.
class CompareChoices {
  const CompareChoices({
    required this.finished,
    required this.current,
    required this.usualAvailable,
  });

  /// Newest first.
  final List<CycleChoice> finished;
  final CycleChoice? current;
  final bool usualAvailable;

  List<CycleChoice> get all => [
    ?current,
    if (usualAvailable) CycleChoice.usual,
    ...finished,
  ];

  /// This cycle against the usual when both exist, else the two newest.
  (CycleChoice, CycleChoice)? get defaults {
    if (current != null && usualAvailable) return (current!, CycleChoice.usual);
    final options = [?current, ...finished];
    if (options.length >= 2) return (options[0], options[1]);
    return null;
  }
}

/// The records needed to compare.
class CompareSource {
  CompareSource({
    required List<CycleEvent> periods,
    required List<DailyLog> logs,
    required CyclePreferences preferences,
    required DateTime today,
    this.includePrivate = false,
  }) : today = calendarDay(today),
       _periods = periods,
       _byDay = {
         for (final log in logs)
           if (log.hasObservations) calendarDay(log.date): log,
       } {
    final known = [
      for (final p in periods)
        if (!calendarDay(p.startDate).isAfter(this.today)) p,
    ];
    _finished = CycleAnalytics(
      periods: known,
      logs: const [],
      preferences: preferences,
    ).cycleHistory(includeExcluded: true);
  }

  final DateTime today;
  final bool includePrivate;
  final List<CycleEvent> _periods;
  final Map<DateTime, DailyLog> _byDay;
  late final List<CycleRecord> _finished;

  /// Fewest finished cycles a usual is made from.
  static const int minForUsual = minCyclesForInsight;

  CompareChoices get choices {
    final latest = _periods
        .map((p) => calendarDay(p.startDate))
        .where((d) => !d.isAfter(today))
        .fold<DateTime?>(null, (a, b) => a == null || b.isAfter(a) ? b : a);
    final usable = [
      for (final c in _finished)
        if (!c.excludedFromPredictions) c,
    ];
    return CompareChoices(
      finished: [for (final c in _finished) CycleChoice.finished(c)]
        ..sort((a, b) => b.start!.compareTo(a.start!)),
      current: latest == null ? null : CycleChoice.current(latest, today),
      usualAvailable: usable.length >= minForUsual,
    );
  }

  ComparedCycle build(CycleChoice choice) => switch (choice.kind) {
    CompareKind.usual => _usual(),
    _ => _one(choice),
  };

  ComparedCycle _one(CycleChoice choice) {
    final start = choice.start!;
    final length = choice.length!;
    final period = _periodFor(start);
    final days = [
      for (var i = 0; i < length; i++)
        _day(i + 1, addCalendarDays(start, i), inPeriod: period?.$2 ?? 0),
    ];
    return ComparedCycle(
      choice: choice,
      days: days,
      length: length,
      periodDays: days.where((d) => d.bleeding).length,
      loggedDays: days.where((d) => d.logged).length,
      cyclesUsed: 1,
    );
  }

  /// The recorded period that starts on [start], and its recorded length.
  (CycleEvent, int)? _periodFor(DateTime start) {
    for (final p in _periods) {
      if (calendarDay(p.startDate) != start) continue;
      final end = p.endDate;
      return (
        p,
        end == null ? 1 : calendarDaysBetween(start, calendarDay(end)) + 1,
      );
    }
    return null;
  }

  ComparedDay _day(int day, DateTime date, {required int inPeriod}) {
    final log = _byDay[date];
    return ComparedDay(
      day: day,
      logged: log != null,
      // A day inside a recorded period with no flow logged is a period day
      // whose amount is unknown, never "no flow".
      inPeriod: day <= inPeriod,
      flow: log?.flow,
      pain: log?.painLevel,
      moods: log?.moods ?? const [],
      symptoms: [
        for (final s in log?.symptoms ?? const <String>[])
          if (s.trim().isNotEmpty &&
              s != 'None' &&
              (includePrivate || isCatalogueSymptom(s)))
            s,
      ],
      temperature: log?.temperatureCelsius,
    );
  }

  ComparedCycle _usual() {
    final cycles = [
      for (final c in _finished)
        if (!c.excludedFromPredictions) _one(CycleChoice.finished(c)),
    ];
    int median(List<int> v) {
      if (v.isEmpty) return 0;
      final s = [...v]..sort();
      final m = s.length ~/ 2;
      return s.length.isOdd ? s[m] : ((s[m - 1] + s[m]) / 2).round();
    }

    final length = median([for (final c in cycles) c.length]);
    final longest = cycles.fold<int>(0, (a, c) => math.max(a, c.length));
    final days = <ComparedDay>[];
    for (var day = 1; day <= longest; day++) {
      final reached = [
        for (final c in cycles)
          if (c.dayAt(day) case final d?) d,
      ];
      final logged = [
        for (final d in reached)
          if (d.logged) d,
      ];
      // Half of the cycles that reached this day, and at least two.
      bool usual(int n, int of) => n >= 2 && n * 2 >= of;
      final bleeding = reached.where((d) => d.bleeding).toList();
      FlowIntensity? flow;
      if (usual(bleeding.length, reached.length)) {
        final counts = <FlowIntensity, int>{};
        for (final d in bleeding) {
          if (d.flow case final f?) counts[f] = (counts[f] ?? 0) + 1;
        }
        flow = counts.isEmpty
            ? null
            : (counts.entries.toList()..sort((a, b) {
                    final byCount = b.value.compareTo(a.value);
                    return byCount != 0
                        ? byCount
                        : a.key.index.compareTo(b.key.index);
                  }))
                  .first
                  .key;
      }
      List<String> common(List<String> Function(ComparedDay) of) {
        final counts = <String, int>{};
        for (final d in logged) {
          for (final label in of(d).toSet()) {
            counts[label] = (counts[label] ?? 0) + 1;
          }
        }
        return [
          for (final e in counts.entries)
            if (usual(e.value, logged.length)) e.key,
        ];
      }

      final pains = [for (final d in logged) ?d.pain];
      final temps = [for (final d in logged) ?d.temperature];
      days.add(
        ComparedDay(
          day: day,
          logged: usual(logged.length, reached.length),
          inPeriod: usual(bleeding.length, reached.length),
          flow: flow,
          pain: usual(pains.length, logged.length) ? median(pains) : null,
          moods: common((d) => d.moods),
          symptoms: common((d) => d.symptoms),
          temperature: usual(temps.length, logged.length)
              ? temps.reduce((a, b) => a + b) / temps.length
              : null,
        ),
      );
    }
    return ComparedCycle(
      choice: CycleChoice.usual,
      days: days.take(math.max(length, 1)).toList(),
      length: length,
      periodDays: median([for (final c in cycles) c.periodDays]),
      loggedDays: median([for (final c in cycles) c.loggedDays]),
      cyclesUsed: cycles.length,
    );
  }
}
