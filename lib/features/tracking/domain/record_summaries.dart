import '../../../core/utils/date_helpers.dart';
import 'cycle_models.dart';

int calendarDays(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

class SymptomCycleSummary {
  const SymptomCycleSummary(
    this.symptom,
    this.cyclesWithSymptom,
    this.observedCycles,
    this.observedDays,
    this.daysWithSymptom,
    this.byCycleDay,
    this.beforeNextPeriod,
    this.cycleCounts,
    this.cycleObservedDays,
  );
  final String symptom;
  final int cyclesWithSymptom;
  final int observedCycles;
  final int observedDays;
  final int daysWithSymptom;
  final Map<int, int> byCycleDay;
  final Map<int, int> beforeNextPeriod;
  final Map<DateTime, int> cycleCounts;
  final Map<DateTime, int> cycleObservedDays;
}

/// Descriptive counts only. Blank symptom lists do not establish symptom absence.
/// All recorded cycles remain available, including cycles excluded from forecasts.
List<SymptomCycleSummary> symptomCycleSummaries(
  List<CycleEvent> periods,
  List<DailyLog> logs,
) {
  final starts = periods.map((p) => dateOnly(p.startDate)).toSet().toList()
    ..sort();
  final assessed = <DateTime, DailyLog>{
    for (final log in logs)
      if (log.symptoms.isNotEmpty) dateOnly(log.date): log,
  };
  final observations = <({int cycle, int day, int? before, DailyLog log})>[];
  for (final entry in assessed.entries) {
    final index = starts.lastIndexWhere((s) => !s.isAfter(entry.key));
    if (index < 0) continue;
    observations.add((
      cycle: index,
      day: calendarDays(starts[index], entry.key) + 1,
      before: index + 1 < starts.length
          ? calendarDays(entry.key, starts[index + 1])
          : null,
      log: entry.value,
    ));
  }
  final observedCycles = observations.map((o) => o.cycle).toSet().length;
  final symptoms = observations
      .expand((o) => o.log.symptoms)
      .where((s) => s != 'None')
      .toSet();
  final summaries = <SymptomCycleSummary>[];
  for (final symptom in symptoms) {
    final matched = observations
        .where((o) => o.log.symptoms.contains(symptom))
        .toList();
    final days = <int, int>{};
    final before = <int, int>{};
    final cycleCounts = <DateTime, int>{};
    final cycleObservedDays = <DateTime, int>{};
    for (final o in observations) {
      cycleObservedDays.update(
        starts[o.cycle],
        (n) => n + 1,
        ifAbsent: () => 1,
      );
    }
    for (final o in matched) {
      days.update(o.day, (n) => n + 1, ifAbsent: () => 1);
      cycleCounts.update(starts[o.cycle], (n) => n + 1, ifAbsent: () => 1);
      if (o.before != null)
        before.update(o.before!, (n) => n + 1, ifAbsent: () => 1);
    }
    summaries.add(
      SymptomCycleSummary(
        symptom,
        matched.map((o) => o.cycle).toSet().length,
        observedCycles,
        observations.length,
        matched.length,
        days,
        before,
        cycleCounts,
        cycleObservedDays,
      ),
    );
  }
  summaries.sort((a, b) => b.daysWithSymptom.compareTo(a.daysWithSymptom));
  return summaries;
}

/// How many days each mood was recorded on, most days first. A day with
/// several moods counts once for each of them and never twice for the same
/// mood, so the counts can add up to more than [daysWithMood]. Ties keep the
/// order the moods were first recorded in. Labels are counted as stored.
///
/// Descriptive counts only. A day without a mood is not logged, never "no
/// mood". The record shape matches `CycleAnalytics.moodDistribution`.
List<({String mood, int count})> moodDayCounts(Iterable<DailyLog> logs) => [
  for (final (label, count) in _rankByDays(logs, (log) => log.moods))
    (mood: label, count: count),
];

/// Days with at least one mood recorded.
int daysWithMood(Iterable<DailyLog> logs) =>
    logs.where((log) => log.moods.isNotEmpty).length;

/// How many days each symptom (built-in or custom tag) was recorded on, most
/// days first, counting a symptom at most once per log. Ties keep the order
/// the symptoms were first recorded in; labels are counted as stored. A
/// stored 'None' is skipped, as in [symptomCycleSummaries].
List<({String symptom, int count})> symptomDayCounts(Iterable<DailyLog> logs) =>
    [
      for (final (label, count) in _rankByDays(
        logs,
        (log) => log.symptoms.where((s) => s != 'None'),
      ))
        (symptom: label, count: count),
    ];

/// Days with at least one symptom recorded.
int daysWithSymptoms(Iterable<DailyLog> logs) =>
    logs.where((log) => log.symptoms.any((s) => s != 'None')).length;

/// Counts each non-blank label once per log, then ranks by count (highest
/// first) with ties in first-seen order. Deterministic for equal counts.
List<(String, int)> _rankByDays(
  Iterable<DailyLog> logs,
  Iterable<String> Function(DailyLog log) labels,
) {
  final counts = <String, int>{};
  for (final log in logs) {
    for (final label in labels(log).toSet()) {
      if (label.trim().isEmpty) continue;
      counts[label] = (counts[label] ?? 0) + 1;
    }
  }
  final firstSeen = {for (final (i, label) in counts.keys.indexed) label: i};
  final ranked = counts.keys.toList()
    ..sort((a, b) {
      final byCount = counts[b]!.compareTo(counts[a]!);
      return byCount != 0 ? byCount : firstSeen[a]! - firstSeen[b]!;
    });
  return [for (final label in ranked) (label, counts[label]!)];
}

class PainImpactSummary {
  PainImpactSummary(List<DailyLog> logs) {
    for (final log in logs) {
      if (log.painInterference == null) continue;
      responses++;
      if (log.painInterference == 'Not sure') {
        uncertain++;
        continue;
      }
      assessed++;
      if (log.painInterference != 'No interference') interfered++;
    }
  }
  int responses = 0;
  int assessed = 0;
  int interfered = 0;
  int uncertain = 0;
}
