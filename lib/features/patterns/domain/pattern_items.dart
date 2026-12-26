import '../../../core/utils/calendar_day.dart';
import '../../tracking/domain/cycle_models.dart';
import '../../tracking/domain/logging_catalog_groups.dart' show symptomPick;
import '../../tracking/domain/tracking_options.dart' show catalogueMoodOptions;

// ─────────────────────────────────────────────────────────────────────────────
// What a day holds, as yes/no items the pattern finder can count
//
// Pure Dart. A day that was not logged is not a day without anything: it is
// left out. A logged day without a symptom counts as "not logged that day",
// and every sentence says "logged". A measure (sleep, water, pain, energy) is
// only known on days it was recorded.
// ─────────────────────────────────────────────────────────────────────────────

enum PatternKind {
  symptom,
  mood,
  pain,
  sleep,
  energy,
  water,
  movement,
  medicine,
  cycle,
}

/// One yes/no thing about a day.
class PatternItem {
  const PatternItem({
    required this.id,
    required this.kind,
    required this.noun,
    this.measure = false,
    this.symbol,
  });

  /// Stable, for tests and keys: `symptom:Headache`, `sleep:short`.
  final String id;
  final PatternKind kind;

  /// How a sentence names it: "headache", "under 6 hours of sleep".
  final String noun;

  /// True for a measurement known only on the days it was recorded. False
  /// for something logged, which any logged day can be without.
  final bool measure;

  /// The `field|label` key of its picture in `logSymbols`, or an `AppSymbol`
  /// name prefixed with `=`. Null for words a person added themselves.
  final String? symbol;

  /// Cycle position is only ever the "with" side, on the same day.
  bool get isCycle => kind == PatternKind.cycle;

  /// Sleep, water, energy, movement, medicine and pain: what a day was like,
  /// rather than a symptom or a mood.
  bool get isDayMeasure => switch (kind) {
    PatternKind.sleep ||
    PatternKind.water ||
    PatternKind.energy ||
    PatternKind.movement ||
    PatternKind.medicine ||
    PatternKind.pain => true,
    _ => false,
  };

  @override
  bool operator ==(Object other) => other is PatternItem && other.id == id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => id;
}

/// Fixed cut points, chosen before looking at anyone's records so that no
/// threshold is picked because it happened to give a link. They describe a
/// day; they are not advice about how much anyone should sleep or drink.
abstract final class PatternCuts {
  static const double shortSleepHours = 6;
  static const int lowWaterMl = 1500;
  static const int strongPain = 5;
  static const Set<String> restlessSleep = {'Restless', 'Interrupted'};
}

const shortSleep = PatternItem(
  id: 'sleep:short',
  kind: PatternKind.sleep,
  noun: 'under 6 hours of sleep',
  measure: true,
  symbol: '=poor_sleep',
);
const restlessSleep = PatternItem(
  id: 'sleep:restless',
  kind: PatternKind.sleep,
  noun: 'restless or interrupted sleep',
  measure: true,
  symbol: '=restless_sleep',
);
const lowEnergy = PatternItem(
  id: 'energy:low',
  kind: PatternKind.energy,
  noun: 'low energy',
  measure: true,
  symbol: 'energy|Low',
);
const lowWater = PatternItem(
  id: 'water:low',
  kind: PatternKind.water,
  noun: 'under 1.5 litres of water',
  measure: true,
  symbol: '=water',
);
const strongPain = PatternItem(
  id: 'pain:strong',
  kind: PatternKind.pain,
  noun: 'pain of 5 or more out of 10',
  measure: true,
  symbol: 'painLevel|5',
);
const movement = PatternItem(
  id: 'movement',
  kind: PatternKind.movement,
  noun: 'movement',
  symbol: '=gentle_movement',
);
const medicine = PatternItem(
  id: 'medicine',
  kind: PatternKind.medicine,
  noun: 'medicine taken',
  symbol: '=medicine_taken',
);
const periodDays = PatternItem(
  id: 'cycle:period',
  kind: PatternKind.cycle,
  noun: 'your period days',
  symbol: '=period',
);
const beforePeriod = PatternItem(
  id: 'cycle:before',
  kind: PatternKind.cycle,
  noun: 'the 7 days before a period',
  symbol: '=premenstrual_days',
);

PatternItem symptomItem(String label) {
  final pick = symptomPick(label);
  return PatternItem(
    id: 'symptom:$label',
    kind: PatternKind.symptom,
    noun: pick == null ? label : _lower(label),
    symbol: pick == null ? null : '${pick.field.id}|$label',
  );
}

PatternItem moodItem(String label) => PatternItem(
  id: 'mood:$label',
  kind: PatternKind.mood,
  noun: catalogueMoodOptions.contains(label) ? _lower(label) : label,
  symbol: 'mood|$label',
);

String _lower(String label) =>
    label.isEmpty ? label : label[0].toLowerCase() + label.substring(1);

/// True for a symptom label that is one of the catalogue's. Anything else
/// in `symptoms` is a tag the person wrote, which is private.
bool isCatalogueSymptom(String label) => symptomPick(label) != null;

/// Where a day sits in the recorded cycle. Worked out from recorded period
/// starts and ends only, never from estimates.
enum CyclePosition { periodEarly, periodLater, before, other }

/// Every calendar day from the first to the last logged day, with what was
/// logged on it.
class DayTable {
  DayTable._({
    required this.start,
    required this.length,
    required this.logged,
    required this.items,
    required this.known,
    required this.has,
    required this.position,
  });

  final DateTime start;
  final int length;

  /// Days with at least one recorded observation.
  final List<bool> logged;
  final List<PatternItem> items;

  /// Per item, the days its answer is known. For logged items these are the
  /// logged days; for a measure, the days it was recorded.
  final Map<PatternItem, List<bool>> known;

  /// Per item, the days it was there.
  final Map<PatternItem, List<bool>> has;

  final List<CyclePosition> position;

  int get loggedDays => logged.where((d) => d).length;

  DateTime dayAt(int i) => addCalendarDays(start, i);

  /// Builds the table. Custom tags are left out unless [includePrivate];
  /// cycle position items are left out unless [includeCycle] (in pregnancy,
  /// after a pregnancy, or with predictions off nothing cyclic is shown, but
  /// recorded periods still split the days into strata).
  static DayTable build({
    required List<DailyLog> logs,
    required List<CycleEvent> periods,
    bool includePrivate = false,
    bool includeCycle = true,
    int maxSymptoms = 10,
    int maxMoods = 6,
  }) {
    final byDay = <DateTime, DailyLog>{
      for (final log in logs)
        if (log.hasObservations) calendarDay(log.date): log,
    };
    if (byDay.isEmpty) {
      return DayTable._(
        start: DateTime(2000),
        length: 0,
        logged: const [],
        items: const [],
        known: const {},
        has: const {},
        position: const [],
      );
    }
    final days = byDay.keys.toList()..sort();
    final start = days.first;
    final length = calendarDaysBetween(start, days.last) + 1;
    final dayLogs = List<DailyLog?>.filled(length, null);
    for (final entry in byDay.entries) {
      dayLogs[calendarDaysBetween(start, entry.key)] = entry.value;
    }
    final logged = [for (final log in dayLogs) log != null];

    // ── Cycle position, from records ────────────────────────────────────────
    final position = List<CyclePosition>.filled(length, CyclePosition.other);
    final inPeriod = List<int?>.filled(length, null);
    final starts = <int>{};
    for (final period in periods) {
      final s = calendarDaysBetween(start, calendarDay(period.startDate));
      starts.add(s);
      final end = period.endDate;
      var last = end == null
          ? s
          : calendarDaysBetween(start, calendarDay(end)).clamp(s, s + 13);
      if (end == null) {
        // No end recorded: the start and the days of flow that follow it.
        while (last + 1 < length &&
            last + 1 >= 0 &&
            _bleeds(dayLogs[last + 1])) {
          last++;
        }
      }
      for (var d = s; d <= last; d++) {
        if (d < 0 || d >= length) continue;
        inPeriod[d] = d - s;
      }
    }
    for (final s in starts) {
      for (var d = s - 7; d < s; d++) {
        if (d < 0 || d >= length || inPeriod[d] != null) continue;
        position[d] = CyclePosition.before;
      }
    }
    for (var d = 0; d < length; d++) {
      final at = inPeriod[d];
      if (at != null) {
        position[d] = at < 2
            ? CyclePosition.periodEarly
            : CyclePosition.periodLater;
      } else if (_bleeds(dayLogs[d]) && position[d] != CyclePosition.before) {
        position[d] = CyclePosition.periodLater;
      }
    }

    // ── Items ───────────────────────────────────────────────────────────────
    final known = <PatternItem, List<bool>>{};
    final has = <PatternItem, List<bool>>{};
    void put(PatternItem item, int day, {required bool there, bool? isKnown}) {
      (known[item] ??= List<bool>.filled(length, false))[day] = isKnown ?? true;
      (has[item] ??= List<bool>.filled(length, false))[day] = there;
    }

    final symptomCounts = <String, int>{};
    final moodCounts = <String, int>{};
    for (final log in dayLogs) {
      if (log == null) continue;
      for (final s in log.symptoms.toSet()) {
        if (s.trim().isEmpty || s == 'None') continue;
        if (!includePrivate && !isCatalogueSymptom(s)) continue;
        symptomCounts[s] = (symptomCounts[s] ?? 0) + 1;
      }
      for (final m in log.moods.toSet()) {
        moodCounts[m] = (moodCounts[m] ?? 0) + 1;
      }
    }
    List<String> top(Map<String, int> counts, int n) =>
        (counts.entries.toList()..sort((a, b) => b.value.compareTo(a.value)))
            .take(n)
            .map((e) => e.key)
            .toList();
    final symptoms = {
      for (final s in top(symptomCounts, maxSymptoms)) s: symptomItem(s),
    };
    final moods = {for (final m in top(moodCounts, maxMoods)) m: moodItem(m)};

    for (var d = 0; d < length; d++) {
      final log = dayLogs[d];
      if (log == null) continue;
      final daySymptoms = log.symptoms.toSet();
      for (final MapEntry(:key, :value) in symptoms.entries) {
        put(value, d, there: daySymptoms.contains(key));
      }
      final dayMoods = log.moods.toSet();
      for (final MapEntry(:key, :value) in moods.entries) {
        put(value, d, there: dayMoods.contains(key));
      }
      if (log.sleepHours case final h?) {
        put(shortSleep, d, there: h < PatternCuts.shortSleepHours);
      }
      if (log.sleepQuality case final q?) {
        put(restlessSleep, d, there: PatternCuts.restlessSleep.contains(q));
      }
      if (log.energy case final e?) put(lowEnergy, d, there: e == 'Low');
      if (log.waterMl case final w?) {
        put(lowWater, d, there: w < PatternCuts.lowWaterMl);
      }
      if (log.painLevel case final p?) {
        put(strongPain, d, there: p >= PatternCuts.strongPain);
      }
      put(
        movement,
        d,
        there: log.exerciseTypes.isNotEmpty || (log.exerciseMinutes ?? 0) > 0,
      );
      put(medicine, d, there: log.medicineTaken == true);
      if (includeCycle) {
        final p = position[d];
        put(
          periodDays,
          d,
          there:
              p == CyclePosition.periodEarly || p == CyclePosition.periodLater,
        );
        put(beforePeriod, d, there: p == CyclePosition.before);
      }
    }
    return DayTable._(
      start: start,
      length: length,
      logged: logged,
      items: [...has.keys],
      known: known,
      has: has,
      position: position,
    );
  }
}

bool _bleeds(DailyLog? log) {
  final flow = log?.flow;
  return flow != null && flow != FlowIntensity.none;
}
