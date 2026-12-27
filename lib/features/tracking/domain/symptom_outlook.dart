import '../../../core/utils/calendar_day.dart';
import 'cycle_models.dart';
import 'cycle_samples.dart';
import 'tracking_options.dart';

// ─────────────────────────────────────────────────────────────────────────────
// What usually comes next
//
// Counted from the person's own records, never from what is common for others.
// Today is matched to the same day of past cycles, and the days after it there
// are read. A symptom is named only when it was logged in at least three of
// those cycles and at least half of the ones with notes on those days. A cycle
// with no notes there counts neither way: a blank day is unknown.
//
// Nothing is said otherwise. It is a count, not a forecast of its own.
// ─────────────────────────────────────────────────────────────────────────────

/// Past cycles looked at, newest first, and how many must agree.
const int kOutlookCycles = 6;
const int kOutlookMinimum = 3;

/// How far ahead is looked, in days.
const int kOutlookDays = 5;

class SymptomOutlook {
  const SymptomOutlook({
    required this.symptom,
    required this.cycles,
    required this.outOf,
    required this.inDays,
  });

  final String symptom;

  /// Cycles it was logged in on these days, of those with notes on them.
  final int cycles;
  final int outOf;

  /// Days from today until it usually first came. Zero is about now.
  final int inDays;

  String get when => switch (inDays) {
    0 => 'Around now',
    1 => 'Usually about tomorrow',
    _ => 'Usually in about $inDays days',
  };

  /// "4 of 5 cycles": every claim carries its count.
  String get count => '$cycles of $outOf cycles';
}

/// Signs that say ovulation is near. Naming one ahead of time is an
/// ovulation estimate under another name, so they are only named where
/// ovulation may be estimated.
const ovulationSigns = {'Ovulation pain'};

/// Symptoms that came in the days from [today] in past cycles, soonest first.
/// What is already logged today is left out, and so is [leaveOut].
List<SymptomOutlook> symptomOutlook({
  required List<CycleEvent> periods,
  required DailyLog? Function(DateTime day) logFor,
  required DateTime today,
  Set<String> leaveOut = const {},
  int limit = 3,
}) {
  final samples = CycleSamples(periods, through: today);
  if (samples.ordered.isEmpty) return const [];
  final offset = calendarDaysBetween(samples.ordered.first.startDate, today);
  Set<String> symptomsOn(DateTime day) => {
    for (final symptom in logFor(day)?.symptoms ?? const <String>[])
      if (symptom.trim().isNotEmpty && symptom != 'None')
        canonicalOption('symptoms', symptom),
  };

  final firstSeen = <String, List<int>>{};
  var watched = 0;
  for (final sample in samples.included.take(kOutlookCycles)) {
    // Today is past the end of that cycle, so it has no matching day.
    if (offset > sample.length) continue;
    final match = addCalendarDays(sample.event.startDate, offset);
    var logged = false;
    final first = <String, int>{};
    for (var ahead = 0; ahead <= kOutlookDays; ahead++) {
      final day = addCalendarDays(match, ahead);
      if (!day.isBefore(today)) break;
      logged |= logFor(day)?.hasObservations ?? false;
      for (final symptom in symptomsOn(day)) {
        first.putIfAbsent(symptom, () => ahead);
      }
    }
    if (logged) watched++;
    first.forEach((symptom, ahead) => (firstSeen[symptom] ??= []).add(ahead));
  }

  final already = symptomsOn(today);
  final found = [
    for (final MapEntry(key: symptom, value: days) in firstSeen.entries)
      if (days.length >= kOutlookMinimum &&
          days.length * 2 >= watched &&
          !already.contains(symptom) &&
          !leaveOut.contains(symptom))
        SymptomOutlook(
          symptom: symptom,
          cycles: days.length,
          outOf: watched,
          inDays: (days..sort())[days.length ~/ 2],
        ),
  ];
  // The steadiest are kept, then told in the order they come.
  found.sort((a, b) => b.cycles.compareTo(a.cycles));
  return found.take(limit).toList()
    ..sort((a, b) => a.inDays.compareTo(b.inDays));
}
