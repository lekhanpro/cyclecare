import 'dart:math' as math;

import '../../../core/utils/calendar_day.dart';
import '../../health/domain/pain_history.dart';
import 'cycle_analytics.dart';
import 'cycle_deviations.dart';
import 'cycle_models.dart';
import 'cycle_samples.dart';
import 'insights_extras.dart';
import 'ovulation_signals.dart';
import 'tracking_options.dart';

// ─────────────────────────────────────────────────────────────────────────────
// What Insights says
//
// Pure functions from records to counts. Every result carries the numbers it
// was made from, and every claim has a minimum it must clear. Two rules run
// through all of it:
//
//  • Count cycles, not days. Five days of bloating in one cycle is one cycle.
//  • A cycle only counts as "without" something when the person logged on
//    those days. A blank day is unknown.
//
// Nothing here names a cause or a condition.
// ─────────────────────────────────────────────────────────────────────────────

/// The days before a period that are looked at for something that repeats.
const int kBeforePeriodDays = 5;

/// "Before your period" in the part-of-cycle comparison.
const int kWeekBefore = 7;

/// Fewest logged days in each part before parts are compared.
const int kMinDaysPerPart = 5;

/// Longest list of past cycles used to describe how someone is now.
const int kRecentCycles = 12;

/// One recorded cycle: from a period start to the day before the next.
class InsightCycle {
  const InsightCycle({
    required this.event,
    required this.start,
    required this.next,
    required this.dayNow,
    required this.loggedDays,
    required this.symptoms,
    this.flow = const {},
    this.symptomDays = const {},
    this.ovulationSign,
  });

  final CycleEvent event;
  final DateTime start;

  /// The next period start. Null for the cycle still going.
  final DateTime? next;

  /// Today's day in the cycle still going.
  final int? dayNow;

  /// Days with anything recorded.
  final int loggedDays;

  /// Symptoms with the number of days each was recorded, most days first.
  final List<(String, int)> symptoms;

  /// Bleeding logged on each day of the cycle. A period day that is not here
  /// was recorded without saying how heavy it was.
  final Map<int, FlowIntensity> flow;

  /// Days of the cycle each symptom was logged on.
  final Map<String, List<int>> symptomDays;

  /// The day a positive test or a lasting temperature rise points to.
  final int? ovulationSign;

  /// The day ovulation probably came, for a finished cycle: from what was
  /// recorded, or else counted back from the period that followed. Always an
  /// estimate. Null where a count back would mean nothing.
  int? estimatedOvulation(int lutealLength) {
    final length = this.length;
    // A gap this long probably hides a period.
    if (length == null || !counts || length > 45) return null;
    final day = ovulationSign ?? length - lutealLength + 1;
    return day < 6 ? null : day;
  }

  bool get isCurrent => next == null;

  /// Null while the cycle is still going.
  int? get length => next == null ? null : calendarDaysBetween(start, next!);

  /// Recorded bleeding days. [periodEnded] says whether that is all of them.
  int get periodDays => calendarDaysBetween(start, event.lastRecordedDay) + 1;
  bool get periodEnded => event.endDate != null;

  bool get excluded => event.excludeFromPredictions;

  /// Whether estimates and the numbers on this page use it. Lengths outside
  /// 15 to 90 days are more often a missed entry than a cycle.
  bool get counts {
    final length = this.length;
    return length != null && !excluded && length >= 15 && length <= 90;
  }
}

/// A day's record placed in its cycle.
class PlacedLog {
  const PlacedLog(this.log, this.cycle, this.day, this.before);
  final DailyLog log;

  /// Index into the cycles, oldest first.
  final int cycle;

  /// Day of the cycle, from 1.
  final int day;

  /// Days until the next recorded period: 1 is the day before it. Null in the
  /// cycle still going.
  final int? before;
}

/// When in the cycle something was recorded, counted in cycles.
class TimingRow {
  const TimingRow({
    required this.label,
    required this.byDay,
    required this.days,
    required this.cycles,
    required this.peakFrom,
    required this.peakTo,
    required this.peakCycles,
    required this.peakLogged,
    required this.beforeCycles,
    required this.beforeLogged,
    required this.beforeUsually,
    required this.beforeStandsOut,
  });

  final String label;

  /// Cycles with this on cycle day i + 1.
  final List<int> byDay;

  /// Days it was recorded in all.
  final int days;

  /// Cycles it was recorded in.
  final int cycles;

  /// The three days it was recorded on in most cycles.
  final int peakFrom;
  final int peakTo;
  final int peakCycles;

  /// Cycles with anything recorded on those days.
  final int peakLogged;

  /// Finished cycles with this in the last [kBeforePeriodDays] days.
  final int beforeCycles;

  /// Finished cycles with anything recorded in those days.
  final int beforeLogged;

  /// How many days before the period it first came, typically.
  final int? beforeUsually;

  /// More common before a period than in the rest of the cycle. Something
  /// recorded all month is not a pattern before a period.
  final bool beforeStandsOut;

  /// At least three cycles, and at least six in ten of those logged.
  bool get repeatsBefore =>
      beforeStandsOut &&
      beforeCycles >= minCyclesForInsight &&
      beforeCycles * 10 >= beforeLogged * 6;

  bool get repeatsAtPeak =>
      peakCycles >= minCyclesForInsight && peakCycles * 10 >= peakLogged * 6;
}

enum CyclePart {
  period('Period'),
  between('In between'),
  weekBefore('Week before');

  const CyclePart(this.label);
  final String label;
}

/// One part of the cycle. The parts use recorded dates only, so nobody has to
/// ovulate, or have it estimated, for this to be true.
class PartSummary {
  const PartSummary({
    required this.sleep,
    required this.sleepDays,
    required this.energy,
    required this.energyDays,
    required this.moods,
    required this.moodDays,
  });

  final double? sleep;
  final int sleepDays;

  /// Days by answer: Low, Steady, High.
  final Map<String, int> energy;
  final int energyDays;

  /// The moods recorded on most days, with the days.
  final List<(String, int)> moods;
  final int moodDays;
}

enum FindingKind {
  beforePeriod,
  regularity,
  timing,
  oneCycle,
  firstCycle,
  none,
}

/// The one sentence the page opens with.
class Finding {
  const Finding(this.kind, this.text, this.basis);
  final FindingKind kind;
  final String text;

  /// What it was counted from.
  final String basis;
}

class InsightsSummary {
  const InsightsSummary({
    required this.cycles,
    required this.regularity,
    required this.symptoms,
    required this.moodsBefore,
    required this.parts,
    required this.accuracy,
    required this.temperatures,
    required this.pain,
    required this.relief,
    required this.painByDay,
    required this.weights,
    required this.finding,
    required this.chartDays,
    this.temperatureDays = const {},
  });

  /// Newest first. The first one is still going.
  final List<InsightCycle> cycles;

  /// From the last [kRecentCycles] cycles that count.
  final RegularityScore? regularity;

  final List<TimingRow> symptoms;
  final List<TimingRow> moodsBefore;
  final Map<CyclePart, PartSummary> parts;
  final PredictionAccuracy? accuracy;

  /// Cycles with a temperature reading, newest first, by cycle start.
  final List<(DateTime, TemperatureAnalysis)> temperatures;

  /// What else was logged in each of those cycles, by cycle start.
  final Map<DateTime, List<LaneDay>> temperatureDays;
  final PainSummary pain;
  final List<ReliefSummary> relief;
  final List<PainByCycleDay> painByDay;

  /// Recorded weights in the last year, oldest first, in kilograms.
  final List<(DateTime, double)> weights;
  final Finding finding;

  /// How many cycle days the by-day charts show.
  final int chartDays;

  int get completed => cycles.where((cycle) => cycle.counts).length;

  /// Average length of the last [kRecentCycles] cycles that count, in whole
  /// days. Null without one.
  int? get usualCycle => _average([
    for (final cycle in cycles)
      if (cycle.counts) cycle.length!,
  ]);

  /// The same for periods whose end was recorded.
  int? get usualPeriod => _average([
    for (final cycle in cycles)
      if (cycle.periodEnded && !cycle.excluded) cycle.periodDays,
  ]);

  static int? _average(List<int> newestFirst) {
    final recent = newestFirst.take(kRecentCycles).toList();
    return recent.isEmpty
        ? null
        : (recent.reduce((a, b) => a + b) / recent.length).round();
  }
}

/// What was logged on one day of a cycle besides the temperature.
class LaneDay {
  const LaneDay({
    required this.day,
    this.ovulationTest,
    this.mucus,
    this.intimacy = false,
    this.flow,
  });

  /// Null when none of it was logged.
  static LaneDay? of(PlacedLog entry) {
    final log = entry.log;
    final lane = LaneDay(
      day: entry.day,
      ovulationTest: log.ovulationTest,
      mucus: log.cervicalMucus,
      // "None" and "Prefer not to say" are answers, not something to draw.
      intimacy: const {'Partnered', 'Solo', 'Kissing'}.contains(log.intimacy),
      flow: log.flow == FlowIntensity.none ? null : log.flow,
    );
    return lane.ovulationTest == null &&
            lane.mucus == null &&
            !lane.intimacy &&
            lane.flow == null
        ? null
        : lane;
  }

  /// Day of the cycle, from 1.
  final int day;
  final String? ovulationTest;
  final String? mucus;
  final bool intimacy;
  final FlowIntensity? flow;

  bool get positiveTest => ovulationTest?.trim().toLowerCase() == 'positive';

  /// The clear, slippery kinds.
  bool get wetMucus =>
      const {'Watery', 'Egg-white', 'Egg white'}.contains(mucus);
}

/// How a number compares, in the calmest words that are true.
enum Standing {
  usual('Usual range'),
  worthNoting('Worth noting'),
  notYet('Not enough yet');

  const Standing(this.label);
  final String label;
}

/// Cycle lengths usually described, by age. 21 is the lower limit the NHS gives
/// adults and ACOG gives teenagers; 38 is FIGO's upper limit for adults and 45
/// is ACOG's for the first years. See the sources in cycle_deviations.dart.
(int, int) usualCycleRange(int? age) => (
  DeviationThresholds.shortCycleDays,
  age != null && age < DeviationThresholds.teenAge ? 45 : 38,
);

/// Where cycles stand, from the record checks. Null while those are paused.
Standing? cycleStanding(
  CycleDeviationReport report, {
  required int? usualCycle,
  int? age,
}) {
  if (report.isSuppressed) return null;
  final (low, high) = usualCycleRange(age);
  return _standing(
    report,
    needs: CycleDeviationKind.irregularCycles,
    also: const [
      CycleDeviationKind.infrequentPeriods,
      CycleDeviationKind.frequentCycles,
      CycleDeviationKind.longGap,
    ],
    // Steady cycles can still all be long, which no single check looks at.
    outside: usualCycle != null && (usualCycle < low || usualCycle > high),
  );
}

/// The same for how long periods last.
Standing? periodStanding(CycleDeviationReport report) => report.isSuppressed
    ? null
    : _standing(report, needs: CycleDeviationKind.prolongedPeriods);

Standing _standing(
  CycleDeviationReport report, {
  required CycleDeviationKind needs,
  List<CycleDeviationKind> also = const [],
  bool outside = false,
}) {
  final noted = [needs, ...also].any((kind) {
    final result = report.of(kind);
    return result.isDetected || result.isWorthNoting;
  });
  if (noted) return Standing.worthNoting;
  if (report.of(needs).status == DeviationStatus.insufficientData) {
    return Standing.notYet;
  }
  return outside ? Standing.worthNoting : Standing.usual;
}

/// Everything about the cycles themselves. Newest first.
List<InsightCycle> buildInsightCycles(
  List<CycleEvent> periods,
  List<DailyLog> logs,
  DateTime today,
) {
  final ordered = CycleSamples(periods, through: today).ordered;
  if (ordered.isEmpty) return const [];
  final placed = placeLogs(ordered, logs, today);
  final days = List.filled(ordered.length, 0);
  final symptoms = [for (final _ in ordered) <String, List<int>>{}];
  final flow = [for (final _ in ordered) <int, FlowIntensity>{}];
  for (final entry in placed) {
    days[entry.cycle]++;
    if (entry.log.flow case final level? when level != FlowIntensity.none) {
      flow[entry.cycle][entry.day] = level;
    }
    for (final symptom in _symptomsOf(entry.log)) {
      (symptoms[entry.cycle][symptom] ??= []).add(entry.day);
    }
  }
  final signs = {
    for (final estimate in estimateOvulations(
      periods: periods,
      logs: logs,
      through: today,
    ))
      estimate.cycleStart:
          calendarDaysBetween(estimate.cycleStart, estimate.date) + 1,
  };
  return [
    for (final (i, event) in ordered.indexed)
      () {
        final start = calendarDay(event.startDate);
        final old = ordered.length - 1 - i;
        return InsightCycle(
          event: event,
          start: start,
          next: i == 0 ? null : calendarDay(ordered[i - 1].startDate),
          dayNow: i == 0 ? calendarDaysBetween(start, today) + 1 : null,
          loggedDays: days[old],
          symptoms: _ranked({
            for (final MapEntry(:key, :value) in symptoms[old].entries)
              key: value.length,
          }),
          flow: flow[old],
          symptomDays: symptoms[old],
          ovulationSign: signs[start],
        );
      }(),
  ];
}

/// Places each recorded day in its cycle. [newestFirst] are period starts;
/// cycles are numbered from the oldest. Days before the first start are left
/// out: they belong to no known cycle.
List<PlacedLog> placeLogs(
  List<CycleEvent> newestFirst,
  List<DailyLog> logs,
  DateTime today,
) {
  final starts = [
    for (final event in newestFirst.reversed) calendarDay(event.startDate),
  ];
  final sorted = [
    for (final log in logs)
      if (log.hasObservations && !log.date.isAfter(today)) log,
  ]..sort((a, b) => a.date.compareTo(b.date));
  final placed = <PlacedLog>[];
  DateTime? last;
  var cycle = -1;
  for (final log in sorted) {
    final day = calendarDay(log.date);
    if (day == last) continue;
    last = day;
    while (cycle + 1 < starts.length && !starts[cycle + 1].isAfter(day)) {
      cycle++;
    }
    if (cycle < 0) continue;
    placed.add(
      PlacedLog(
        log,
        cycle,
        calendarDaysBetween(starts[cycle], day) + 1,
        cycle + 1 < starts.length
            ? calendarDaysBetween(day, starts[cycle + 1])
            : null,
      ),
    );
  }
  return placed;
}

Iterable<String> _symptomsOf(DailyLog log) => {
  for (final symptom in log.symptoms)
    if (symptom.trim().isNotEmpty && symptom != 'None')
      canonicalOption('symptoms', symptom),
};

Iterable<String> _moodsOf(DailyLog log) => {
  for (final mood in log.moods) canonicalOption('mood', mood),
};

List<(String, int)> _ranked(Map<String, int> counts) =>
    [for (final entry in counts.entries) (entry.key, entry.value)]
      ..sort((a, b) => b.$2.compareTo(a.$2));

/// When each label from [labelsOf] tends to come, most cycles first.
List<TimingRow> timingRows(
  List<PlacedLog> placed,
  Iterable<String> Function(DailyLog log) labelsOf, {
  required int chartDays,
}) {
  final loggedByDay = <int, Set<int>>{};
  final loggedBefore = <int>{};
  final on = <String, Map<int, Set<int>>>{};
  final before = <String, Map<int, int>>{};
  final daysOn = <String, int>{};
  final beforeDaysOn = <String, int>{};
  var beforeDays = 0;
  for (final entry in placed) {
    (loggedByDay[entry.day] ??= {}).add(entry.cycle);
    final left = entry.before;
    final close = left != null && left <= kBeforePeriodDays;
    if (close) {
      loggedBefore.add(entry.cycle);
      beforeDays++;
    }
    for (final label in labelsOf(entry.log)) {
      ((on[label] ??= {})[entry.day] ??= {}).add(entry.cycle);
      daysOn[label] = (daysOn[label] ?? 0) + 1;
      if (!close) continue;
      beforeDaysOn[label] = (beforeDaysOn[label] ?? 0) + 1;
      final first = before[label] ??= {};
      first[entry.cycle] = math.max(first[entry.cycle] ?? 0, left);
    }
  }

  final rows = <TimingRow>[];
  for (final MapEntry(key: label, value: byDay) in on.entries) {
    Set<int> cyclesIn(Map<int, Set<int>> source, int from, int to) => {
      for (var day = from; day <= to; day++) ...?source[day],
    };
    var peakFrom = 1;
    var peak = 0;
    for (var from = 1; from <= chartDays - 2; from++) {
      final count = cyclesIn(byDay, from, from + 2).length;
      if (count > peak) {
        peak = count;
        peakFrom = from;
      }
    }
    // Trim days at the edges that add no cycle: "days 1 to 2", not "1 to 3".
    var peakTo = peakFrom + 2;
    while (peakTo > peakFrom &&
        cyclesIn(byDay, peakFrom, peakTo - 1).length == peak) {
      peakTo--;
    }
    while (peakFrom < peakTo &&
        cyclesIn(byDay, peakFrom + 1, peakTo).length == peak) {
      peakFrom++;
    }
    final firsts = [...?before[label]?.values]..sort();
    final inside = beforeDaysOn[label] ?? 0;
    final otherDays = placed.length - beforeDays;
    final outside = daysOn[label]! - inside;
    rows.add(
      TimingRow(
        label: label,
        byDay: [
          for (var day = 1; day <= chartDays; day++) byDay[day]?.length ?? 0,
        ],
        days: daysOn[label]!,
        cycles: {for (final cycles in byDay.values) ...cycles}.length,
        peakFrom: peakFrom,
        peakTo: peakTo,
        peakCycles: peak,
        peakLogged: cyclesIn(loggedByDay, peakFrom, peakTo).length,
        beforeCycles: firsts.length,
        beforeLogged: loggedBefore.length,
        beforeUsually: firsts.isEmpty ? null : firsts[firsts.length ~/ 2],
        // Half as often again as on other days.
        beforeStandsOut:
            beforeDays > 0 &&
            (otherDays == 0 ||
                inside / beforeDays >= 1.5 * outside / otherDays),
      ),
    );
  }
  return rows..sort((a, b) {
    final byCycles = b.cycles.compareTo(a.cycles);
    return byCycles != 0 ? byCycles : b.days.compareTo(a.days);
  });
}

/// Sleep, energy and mood in three parts of the cycle, from finished cycles.
Map<CyclePart, PartSummary> summariseParts(
  List<PlacedLog> placed,
  List<InsightCycle> oldestFirst,
) {
  final logs = {for (final part in CyclePart.values) part: <DailyLog>[]};
  for (final entry in placed) {
    final cycle = oldestFirst[entry.cycle];
    if (!cycle.counts) continue;
    final part = entry.day <= cycle.periodDays
        ? CyclePart.period
        : entry.before! <= kWeekBefore
        ? CyclePart.weekBefore
        : CyclePart.between;
    logs[part]!.add(entry.log);
  }
  return {
    for (final MapEntry(key: part, value: days) in logs.entries)
      part: () {
        final sleep = [for (final log in days) ?log.sleepHours];
        final energy = <String, int>{};
        final moods = <String, int>{};
        var moodDays = 0;
        for (final log in days) {
          if (log.energy case final answer?) {
            energy[answer] = (energy[answer] ?? 0) + 1;
          }
          final felt = _moodsOf(log);
          if (felt.isNotEmpty) moodDays++;
          for (final mood in felt) {
            moods[mood] = (moods[mood] ?? 0) + 1;
          }
        }
        return PartSummary(
          sleep: sleep.isEmpty
              ? null
              : sleep.reduce((a, b) => a + b) / sleep.length,
          sleepDays: sleep.length,
          energy: energy,
          energyDays: energy.values.fold(0, (a, b) => a + b),
          moods: _ranked(moods).take(2).toList(),
          moodDays: moodDays,
        );
      }(),
  };
}

String _days(int count) => '$count ${count == 1 ? 'day' : 'days'}';

/// Picks the one thing worth opening with. What repeats before a period comes
/// first, because it is the one people can plan around.
Finding chooseFinding({
  required List<InsightCycle> cycles,
  required RegularityScore? regularity,
  required List<TimingRow> symptoms,
  required List<TimingRow> moods,
}) {
  if (cycles.isEmpty) {
    return const Finding(FindingKind.none, 'Nothing recorded yet', '');
  }
  final before =
      [
        for (final row in symptoms)
          if (row.repeatsBefore) (row, false),
        for (final row in moods)
          if (row.repeatsBefore) (row, true),
      ]..sort((a, b) {
        double share((TimingRow, bool) r) =>
            r.$1.beforeCycles / r.$1.beforeLogged;
        final byShare = share(b).compareTo(share(a));
        return byShare != 0
            ? byShare
            : b.$1.beforeCycles.compareTo(a.$1.beforeCycles);
      });
  if (before.isNotEmpty) {
    final (row, mood) = before.first;
    return Finding(
      FindingKind.beforePeriod,
      '${mood ? 'You logged “${row.label}”' : '${row.label} came'} in the '
          '$kBeforePeriodDays days before your period in ${row.beforeCycles} of '
          '${row.beforeLogged} cycles.',
      'From the ${row.beforeLogged} finished cycles you logged on those days.',
    );
  }
  if (regularity != null) {
    return Finding(
      FindingKind.regularity,
      regularity.shortest == regularity.longest
          ? 'Your last ${regularity.cycles} cycles were all '
                '${regularity.longest} days long.'
          : 'Your last ${regularity.cycles} cycles were '
                '${regularity.shortest} to ${regularity.longest} days long.',
      'Counted from one period start to the next.',
    );
  }
  final last = cycles.where((cycle) => cycle.counts).firstOrNull;
  if (last != null) {
    final missing =
        minCyclesForInsight - cycles.where((cycle) => cycle.counts).length;
    return Finding(
      FindingKind.oneCycle,
      'Your last cycle was ${_days(last.length!)} long.',
      '$missing more finished ${missing == 1 ? 'cycle' : 'cycles'} and this '
          'page can say how much they vary.',
    );
  }
  return Finding(
    FindingKind.firstCycle,
    'You are on day ${cycles.first.dayNow} of your first recorded cycle.',
    'Its length shows when your next period starts.',
  );
}

/// The parts of the page, worked out a piece at a time so a caller can let
/// frames through in between. [pause] is awaited between pieces.
Future<InsightsSummary> buildInsightsSummary({
  required List<CycleEvent> periods,
  required List<DailyLog> logs,
  required CyclePreferences preferences,
  required DateTime today,
  required List<PainDay> pain,
  required List<ReliefSummary> relief,
  Future<void> Function()? pause,
}) async {
  Future<void> rest() async => pause?.call();

  final analytics = CycleAnalytics(
    periods: periods,
    logs: logs,
    preferences: preferences,
  );
  final cycles = buildInsightCycles(periods, logs, today);
  final regularity = regularityScore(analytics, last: kRecentCycles);
  await rest();

  final placed = placeLogs([for (final c in cycles) c.event], logs, today);
  // Recent cycles describe someone now; ten years ago may not.
  final recentFrom = math.max(0, cycles.length - kRecentCycles - 1);
  final recent = [
    for (final entry in placed)
      if (entry.cycle >= recentFrom) entry,
  ];
  final longest = [
    for (final cycle in cycles.take(kRecentCycles + 1))
      if (cycle.counts) cycle.length!,
  ].fold(28, math.max);
  final chartDays = math.min(longest, 42);
  final symptoms = timingRows(recent, _symptomsOf, chartDays: chartDays);
  final moods = timingRows(recent, _moodsOf, chartDays: chartDays);
  final parts = summariseParts(recent, cycles.reversed.toList());
  await rest();

  final accuracy = predictionAccuracy(analytics, last: 6);
  await rest();

  final withReadings = <int>{
    for (final entry in placed)
      if (entry.log.temperatureCelsius != null) entry.cycle,
  }.toList()..sort((a, b) => b.compareTo(a));
  final temperatures = [
    for (final index in withReadings.take(kRecentCycles))
      () {
        final cycle = cycles[cycles.length - 1 - index];
        final next = cycle.next;
        return (
          cycle.start,
          CycleAnalytics(
            periods: periods,
            logs: [
              for (final entry in placed)
                if (entry.cycle == index) entry.log,
            ],
            preferences: preferences,
          ).temperatureAnalysis(
            reference: next == null ? today : addCalendarDays(next, -1),
          ),
        );
      }(),
  ];
  final temperatureDays = {
    for (final index in withReadings.take(kRecentCycles))
      cycles[cycles.length - 1 - index].start: [
        for (final entry in placed)
          if (entry.cycle == index) ?LaneDay.of(entry),
      ],
  };
  await rest();

  final yearAgo = addCalendarDays(today, -365);
  final weights = [
    for (final log in logs)
      if (log.weightKg != null && !log.date.isBefore(yearAgo))
        (calendarDay(log.date), log.weightKg!),
  ]..sort((a, b) => a.$1.compareTo(b.$1));

  return InsightsSummary(
    cycles: cycles,
    regularity: regularity,
    symptoms: symptoms,
    moodsBefore: [
      for (final row in moods)
        if (row.repeatsBefore) row,
    ],
    parts: parts,
    accuracy: accuracy,
    temperatures: temperatures,
    temperatureDays: temperatureDays,
    pain: PainSummary(pain),
    relief: relief,
    painByDay: painByCycleDay(pain, periods, lastDay: chartDays),
    weights: weights,
    finding: chooseFinding(
      cycles: cycles,
      regularity: regularity,
      symptoms: symptoms,
      moods: moods,
    ),
    chartDays: chartDays,
  );
}
