import '../../../core/utils/calendar_day.dart';
import '../../tracking/domain/cycle_models.dart';
import 'pain_entry.dart';

/// Everything recorded about pain on one calendar day.
///
/// The pain diary and the daily log are separate records and can describe the
/// same pain. They are shown together and counted once: a day has one [level],
/// the highest recorded, and says where it came from.
class PainDay {
  const PainDay({required this.date, this.log, this.entries = const []});

  final DateTime date;

  /// The day's log, when it records a pain level or a pain place.
  final DailyLog? log;

  /// Diary entries for the day, newest first.
  final List<PainEntry> entries;

  /// Highest level recorded that day, 0 to 10. Null when places or activity
  /// were recorded without a level.
  int? get level {
    int? highest = log?.painLevel;
    for (final entry in entries) {
      if (highest == null || entry.severity > highest) highest = entry.severity;
    }
    return highest;
  }

  List<String> get locations => {
    ...?log?.painLocations.map(painLocationName),
    for (final entry in entries) ...entry.locations.map(painLocationName),
  }.toList();

  List<String> get contexts => {
    ...?log?.painContexts,
    for (final entry in entries) ...entry.contexts,
  }.toList();

  /// The most limiting answer given that day, ignoring 'Not sure'.
  String? get interference {
    const rank = [
      'No interference',
      'Some activities harder',
      'Unable to do usual activities',
    ];
    final answers = [
      log?.painInterference,
      for (final entry in entries) entry.painInterference,
    ];
    var best = -1;
    for (final answer in answers) {
      final value = answer == null ? -1 : rank.indexOf(answer);
      if (value > best) best = value;
    }
    if (best >= 0) return rank[best];
    return answers.contains('Not sure') ? 'Not sure' : null;
  }

  bool get fromLog => log != null;
  bool get fromDiary => entries.isNotEmpty;

  String get sourceLabel => fromLog && fromDiary
      ? 'Daily log and pain diary'
      : fromDiary
      ? 'Pain diary'
      : 'Daily log';
}

/// The diary called this place something else before the two lists were joined.
String painLocationName(String stored) =>
    stored == 'Lower abdomen' ? 'Lower belly' : stored;

/// One [PainDay] per calendar day with anything recorded, newest first.
List<PainDay> buildPainHistory(
  Iterable<PainEntry> entries,
  Iterable<DailyLog> logs, {
  DateTime? start,
  DateTime? end,
}) {
  bool inRange(DateTime day) =>
      (start == null || !day.isBefore(calendarDay(start))) &&
      (end == null || !day.isAfter(calendarDay(end)));

  final byDay = <DateTime, List<PainEntry>>{};
  for (final entry in entries) {
    final day = calendarDay(entry.date);
    if (inRange(day)) byDay.putIfAbsent(day, () => []).add(entry);
  }
  final logByDay = <DateTime, DailyLog>{};
  for (final log in logs) {
    final day = calendarDay(log.date);
    final recorded =
        log.painLevel != null ||
        log.painLocations.isNotEmpty ||
        log.painInterference != null ||
        log.painContexts.isNotEmpty;
    if (recorded && inRange(day)) logByDay[day] = log;
  }
  return [
    for (final day in {...byDay.keys, ...logByDay.keys})
      PainDay(date: day, log: logByDay[day], entries: byDay[day] ?? const []),
  ]..sort((a, b) => b.date.compareTo(a.date));
}

class PainSummary {
  PainSummary(List<PainDay> history) {
    final locations = <String, int>{};
    for (final day in history) {
      final level = day.level;
      if (level != null) {
        assessedDays++;
        if (level > 0) {
          painDays++;
          _total += level;
          if (level > worst) worst = level;
        }
      }
      for (final place in day.locations) {
        locations[place] = (locations[place] ?? 0) + 1;
      }
      final interference = day.interference;
      if (interference != null && interference != 'Not sure') {
        interferenceAssessed++;
        if (interference != 'No interference') interfered++;
      }
      if (day.contexts.contains('Missed work or school')) missedDays++;
    }
    for (final entry in locations.entries) {
      if (topLocation == null || entry.value > locations[topLocation]!) {
        topLocation = entry.key;
      }
    }
  }

  /// Days with a level recorded, including "no pain".
  int assessedDays = 0;

  /// Days with a level above 0.
  int painDays = 0;
  int worst = 0;
  int _total = 0;
  int interferenceAssessed = 0;
  int interfered = 0;
  int missedDays = 0;
  String? topLocation;

  /// Mean of the highest level on days with pain.
  double? get average => painDays == 0 ? null : _total / painDays;
}

/// Pain levels recorded on one day of the cycle, across cycles.
class PainByCycleDay {
  const PainByCycleDay(this.cycleDay, this.levels);
  final int cycleDay;

  /// One level per recorded day, 0 included.
  final List<int> levels;

  double get average => levels.reduce((a, b) => a + b) / levels.length;
}

/// Days without a recorded level are left out, never counted as no pain.
List<PainByCycleDay> painByCycleDay(
  List<PainDay> history,
  List<CycleEvent> periods, {
  int lastDay = 45,
}) {
  final starts = [for (final p in periods) calendarDay(p.startDate)]..sort();
  final levels = <int, List<int>>{};
  for (final day in history) {
    final level = day.level;
    if (level == null) continue;
    final index = starts.lastIndexWhere((s) => !s.isAfter(day.date));
    if (index < 0) continue;
    final cycleDay = calendarDaysBetween(starts[index], day.date) + 1;
    if (cycleDay > lastDay) continue;
    levels.putIfAbsent(cycleDay, () => []).add(level);
  }
  return [
    for (final day in levels.keys.toList()..sort())
      PainByCycleDay(day, levels[day]!),
  ];
}

/// How often pain was lower after using something. A count, never a claim that
/// it works: pain also eases on its own.
class ReliefSummary {
  const ReliefSummary(this.remedy, this.lower, this.rated, this.unrated);
  final String remedy;
  final int lower;

  /// Uses with a rating before and after.
  final int rated;

  /// Uses still missing the rating after.
  final int unrated;

  String get sentence => rated == 0
      ? '$remedy: no ratings after use yet'
      : '$remedy: lower pain after $lower of $rated '
            '${rated == 1 ? 'use' : 'uses'}';
}

List<ReliefSummary> summariseRelief(Iterable<PainEntry> entries) {
  final counts = <String, (int, int, int)>{};
  for (final entry in entries) {
    for (final use in entry.relief) {
      final (lower, rated, unrated) = counts[use.remedy] ?? (0, 0, 0);
      final after = use.after;
      counts[use.remedy] = after == null
          ? (lower, rated, unrated + 1)
          : (lower + (after < use.before ? 1 : 0), rated + 1, unrated);
    }
  }
  return [
    for (final MapEntry(:key, :value) in counts.entries)
      ReliefSummary(key, value.$1, value.$2, value.$3),
  ]..sort((a, b) => b.rated.compareTo(a.rated));
}
