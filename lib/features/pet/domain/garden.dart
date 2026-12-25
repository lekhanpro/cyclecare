import '../../../core/utils/calendar_day.dart';
import '../../../core/utils/date_helpers.dart' show monthLabel, shortDate;
import '../../tracking/domain/cycle_models.dart';
import '../../tracking/domain/cycle_analytics.dart';
import 'companion_day.dart';
import 'companion_record.dart';

/// Six plants. None of them means a bad day.
enum PlantKind {
  shrub('Berry shrub', 'berry_shrub'),
  fern('Sheltering fern', 'sheltering_fern'),
  plume('Tall grass plume', 'grass_plume'),
  daisy('Daisy', 'daisy'),
  bell('Night bell', 'night_bell'),
  clover('Clover', 'clover');

  const PlantKind(this.label, this.art);
  final String label;

  /// Its name in the garden art.
  final String art;
}

/// The plant a record grows: the first rule that fits.
PlantKind plantFor(CompanionRecord r) {
  if (r.bled) return PlantKind.shrub;
  if (r.highPain || r.symptoms.contains('Cramps')) return PlantKind.fern;
  if (r.energy == 'High' || r.exercised) return PlantKind.plume;
  if (r.moods.contains('Calm') || r.moods.contains('Happy')) {
    return PlantKind.daisy;
  }
  if (r.energy == 'Low' || r.sleepHours != null) return PlantKind.bell;
  return PlantKind.clover;
}

/// One recorded day in a bed.
class GardenPlant {
  GardenPlant({
    required this.record,
    required this.day,
    required this.kind,
    this.phase,
  });

  final CompanionRecord record;

  /// 1-based place in the bed.
  final int day;
  final PlantKind kind;

  /// Of a completed cycle, or of the one going on. Null when not known.
  final CyclePhase? phase;

  DateTime get date => record.date;

  /// Small differences that never change for a given day.
  late final int _hash = _mix(date.year * 372 + date.month * 31 + date.day);
  double _unit(int shift) => ((_hash >> shift) & 0xff) / 255 * 2 - 1;

  /// Height, within 12 percent.
  double get scale => 1 + _unit(0) * .12;

  /// Lean in degrees, within 6.
  double get lean => _unit(8) * 6;

  /// Sideways nudge along the path, from -1 to 1.
  double get nudge => _unit(16);

  static int _mix(int n) {
    var h = (n * 0x45d9f3b) & 0x7fffffff;
    h = ((h ^ (h >> 15)) * 0x2c1b3c6d) & 0x7fffffff;
    return h ^ (h >> 12);
  }
}

/// A stretch of days: one cycle, or one calendar month where there is none.
class GardenBed {
  const GardenBed({
    required this.start,
    required this.end,
    required this.plants,
    required this.isCycle,
    required this.isCurrent,
  });

  final DateTime start;

  /// The last day that has happened.
  final DateTime end;
  final List<GardenPlant> plants;
  final bool isCycle;
  final bool isCurrent;

  int get length => calendarDaysBetween(start, end) + 1;

  String get title => isCycle
      ? (isCurrent ? 'This cycle' : '$length-day cycle')
      : monthLabel(start);

  String get dates => isCurrent
      ? 'From ${shortDate(start)}'
      : '${shortDate(start)} to ${shortDate(end)}';
}

/// Beds, newest first. The one going on always exists, even when it is empty;
/// earlier ones only where something was recorded.
List<GardenBed> buildGarden(CompanionDay day) {
  final beds = <GardenBed>[];
  final today = day.today;

  void add(DateTime start, DateTime end, {required bool cycle}) {
    final last = end.isAfter(today) ? today : end;
    if (last.isBefore(start)) return;
    final current = !end.isBefore(today);
    final plants = [
      for (final date in calendarDayRange(start, last))
        if (day.records[date] case final record?)
          GardenPlant(
            record: record,
            day: calendarDaysBetween(start, date) + 1,
            kind: plantFor(record),
            phase: cycle ? day.phaseOn(date) : null,
          ),
    ];
    if (plants.isEmpty && !current) return;
    beds.add(
      GardenBed(
        start: start,
        end: last,
        plants: plants,
        isCycle: cycle,
        isCurrent: current,
      ),
    );
  }

  /// Splits a stretch with no usable cycle into calendar months.
  void addMonths(DateTime start, DateTime end) {
    var from = start;
    while (!from.isAfter(end)) {
      final monthEnd = DateTime(from.year, from.month + 1, 0);
      add(from, monthEnd.isAfter(end) ? end : monthEnd, cycle: false);
      from = addCalendarDays(monthEnd, 1);
    }
  }

  final firstRecord = day.records.keys.fold<DateTime?>(
    null,
    (first, d) => first == null || d.isBefore(first) ? d : first,
  );
  final starts = day.calendarOnly
      ? const <DateTime>[]
      : ({
          for (final p in day.periods)
            if (!calendarDay(p.startDate).isAfter(today))
              calendarDay(p.startDate),
        }.toList()..sort());

  final monthStart = DateTime(today.year, today.month);
  if (starts.isEmpty) {
    final from = firstRecord == null || firstRecord.isAfter(monthStart)
        ? monthStart
        : DateTime(firstRecord.year, firstRecord.month);
    addMonths(from, today);
  } else {
    if (firstRecord != null && firstRecord.isBefore(starts.first)) {
      addMonths(
        DateTime(firstRecord.year, firstRecord.month),
        addCalendarDays(starts.first, -1),
      );
    }
    for (var i = 0; i < starts.length; i++) {
      final end = i + 1 < starts.length
          ? addCalendarDays(starts[i + 1], -1)
          : today;
      if (calendarDaysBetween(starts[i], end) + 1 > CompanionDay.longestBed) {
        addMonths(starts[i], end);
      } else {
        add(starts[i], end, cycle: true);
      }
    }
  }
  return beds.reversed.toList();
}

/// One pattern worth putting above the garden, or null.
///
/// It says how often something was
/// noted, out of how many cycles, and nothing about why.
String? gardenFact(CompanionDay day) {
  if (day.calendarOnly || day.privacyMode) return null;
  final analytics = CycleAnalytics(
    periods: day.periods,
    logs: [
      for (final r in day.records.values)
        DailyLog(date: r.date, symptoms: r.symptoms),
    ],
    preferences: const CyclePreferences(),
  );
  final cycles = analytics.cycleHistory();
  if (cycles.length < 2) return null;
  // Cycles in which each symptom was noted on each cycle day.
  final counts = <(String symptom, int day), int>{};
  for (final cycle in cycles) {
    final records = [
      for (final r in day.records.values)
        if (!r.date.isBefore(cycle.start) && !r.date.isAfter(cycle.end)) r,
    ];
    if (records.length < 5) return null;
    for (final r in records) {
      final at = calendarDaysBetween(cycle.start, r.date) + 1;
      for (final name in r.symptoms.toSet()) {
        counts.update((name, at), (n) => n + 1, ifAbsent: () => 1);
      }
    }
  }
  var best = 0;
  String? symptom;
  var at = 0;
  for (final MapEntry(key: (name, day), value: n) in counts.entries) {
    if (n > best) {
      best = n;
      symptom = name;
      at = day;
    }
  }
  // Fewer than half the cycles is not a pattern anyone would recognise.
  if (symptom == null || best < 2 || best * 2 <= cycles.length) return null;
  return 'You noted ${symptom.toLowerCase()} on day $at in $best of '
      '${cycles.length} cycles.';
}
