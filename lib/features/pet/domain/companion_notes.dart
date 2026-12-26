import '../../../core/utils/calendar_day.dart';
import '../../../core/utils/date_helpers.dart' show shortDate;
import '../../tracking/domain/cycle_models.dart';
import '../../tracking/domain/life_stage.dart';
import '../pet_models.dart';
import 'companion_day.dart';
import 'garden.dart';

/// Every reason the companion has to say something, first one first.
///
/// Rules for the words: a note about the person quotes their own records and
/// says how many. It never gives a cause, never asks them to come back, never
/// counts what is missing, and never mentions food, weight or fertility.
enum NoteRule {
  hardDay,
  welcomeBack,
  symptomPattern,
  periodDay,
  sleep,
  nextPeriod,
  careLastTime,
  newBed,
  cycleDone,

  /// About the companion, not the person. Always possible.
  idle,
}

class CompanionNote {
  const CompanionNote(this.rule, this.text);
  final NoteRule rule;
  final String text;
}

/// Days before the same reason may be used again.
const int noteRest = 7;

/// Days away before the return is greeted. The length is never mentioned.
const int awayDays = 14;

/// Today's note, or null when notes are off.
///
/// The first rule that applies and has not been used for a week wins. The one
/// already shown today stays for the day, unless today turned out to be hard.
CompanionNote? buildNote(CompanionDay day, CompanionState state) {
  if (!state.showsNotes) return null;
  final name = state.name;
  // After a loss nothing is quoted, compared or cheered.
  if (day.loss) return CompanionNote(NoteRule.idle, '$name is here with you.');
  if (day.isNew) {
    return const CompanionNote(
      NoteRule.idle,
      'This is your garden. Each day you record adds something to it.',
    );
  }

  String? textOf(NoteRule rule) => switch (rule) {
    NoteRule.hardDay =>
      day.highPain
          ? 'That sounds like a hard day. The comfort page is one tap away.'
          : null,
    NoteRule.welcomeBack => _welcomeBack(day, state),
    // Notes that quote records stay off screen in privacy mode.
    _ when day.privacyMode && rule != NoteRule.idle => null,
    NoteRule.symptomPattern => _symptomPattern(day),
    NoteRule.periodDay =>
      !day.periodRecorded
          ? null
          : 'Day ${day.periodDay} of your period. Slow is allowed.',
    NoteRule.sleep => _sleep(day),
    NoteRule.nextPeriod => _nextPeriod(day),
    NoteRule.careLastTime => _careLastTime(day),
    NoteRule.newBed => _newBed(day),
    NoteRule.cycleDone => _cycleDone(day),
    NoteRule.idle => _idle(day, name),
  };

  final todayKey = dayKey(day.today);
  if (textOf(NoteRule.hardDay) case final text?) {
    return CompanionNote(NoteRule.hardDay, text);
  }
  for (final rule in NoteRule.values) {
    if (state.noteHistory[rule.name] != todayKey) continue;
    if (textOf(rule) case final text?) return CompanionNote(rule, text);
  }
  for (final rule in NoteRule.values) {
    final last = daysSinceKey(state.noteHistory[rule.name], day.today);
    if (rule != NoteRule.idle && last != null && last.abs() < noteRest) {
      continue;
    }
    if (textOf(rule) case final text?) return CompanionNote(rule, text);
  }
  return null;
}

String? _welcomeBack(CompanionDay day, CompanionState state) {
  final away = daysSinceKey(state.lastVisit, day.today);
  final greeted =
      state.noteHistory[NoteRule.welcomeBack.name] == dayKey(day.today);
  if (!greeted && (away == null || away < awayDays)) return null;
  return 'Good to see you. Nothing here needed looking after.';
}

/// The same symptom around this cycle day in at least two of the last three
/// cycles.
String? _symptomPattern(CompanionDay day) {
  final at = day.cycleDay;
  if (at == null) return null;
  final cycles = day.comparableCycles.take(3).toList();
  if (cycles.length < 2) return null;
  final counts = <String, int>{};
  for (final cycle in cycles) {
    final here = <String>{};
    for (var d = at - 1; d <= at + 1; d++) {
      if (d < 1 || d > cycle.length) continue;
      final record = day.records[addCalendarDays(cycle.start, d - 1)];
      if (record != null) here.addAll(record.symptoms);
    }
    for (final symptom in here) {
      counts[symptom] = (counts[symptom] ?? 0) + 1;
    }
  }
  if (counts.isEmpty) return null;
  final best = counts.entries.reduce((a, b) => b.value > a.value ? b : a);
  if (best.value < 2) return null;
  return 'You noted ${best.key.toLowerCase()} around now in ${best.value} of '
      'your last ${cycles.length} cycles.';
}

String? _sleep(CompanionDay day) {
  final hours = [
    for (var i = 0; i < 7; i++)
      if (day.records[addCalendarDays(day.today, -i)]?.sleepHours case final h?)
        h,
  ];
  if (hours.length < 5) return null;
  final half = (hours.reduce((a, b) => a + b) / hours.length * 2).round() / 2;
  final text = half == half.roundToDouble() ? '${half.round()}' : '$half';
  return 'You slept about $text hours a night across ${hours.length} '
      'recorded nights.';
}

String? _nextPeriod(CompanionDay day) {
  final next = day.prediction;
  if (next == null ||
      !day.policy.phases ||
      day.periodDay != null ||
      day.cycleDay == null ||
      next.isLate ||
      next.isTimingUnknown ||
      next.cyclesTracked < 2) {
    return null;
  }
  final away = calendarDaysBetween(day.today, next.nextPeriodStart);
  if (away < 0 || away > 3) return null;
  final from = next.periodRangeStart.isBefore(day.today)
      ? day.today
      : next.periodRangeStart;
  final to = next.periodRangeEnd;
  final range = !to.isAfter(from)
      ? 'around ${shortDate(from)}'
      : 'between ${shortDate(from)} and ${shortDate(to)}';
  return 'Your next period is estimated $range. It may be worth packing what '
      'you need.';
}

/// Something that was noted under care during the last period.
String? _careLastTime(CompanionDay day) {
  if (day.periodDay == null || day.comparableCycles.isEmpty) return null;
  final last = day.comparableCycles.first;
  final length = last.periodLength ?? 5;
  for (var d = 0; d < length; d++) {
    final record = day.records[addCalendarDays(last.start, d)];
    for (final action in record?.careActions ?? const <String>[]) {
      final words = switch (action) {
        'Heat pad' => 'a heat pad. Want it nearby?',
        'Rest' => 'rest. There is room for it today too.',
        'Stretching' => 'some stretching.',
        'Breathing' => 'a breathing exercise.',
        'A little walk' => 'a little walk.',
        _ => null,
      };
      if (words != null) return 'Last period you recorded $words';
    }
  }
  return null;
}

String? _newBed(CompanionDay day) {
  if (!day.loggedToday || day.cycleDay == null) return null;
  final start = addCalendarDays(day.today, 1 - day.cycleDay!);
  final here = day.records.keys.where((d) => !d.isBefore(start)).length;
  return here == 1 ? 'A new bed in the garden.' : null;
}

String? _cycleDone(CompanionDay day) {
  final at = day.cycleDay;
  if (at == null || at > 7 || day.comparableCycles.isEmpty) return null;
  final last = day.cycles.first;
  if (last.length > CompanionDay.longestBed) return null;
  return 'That cycle was ${last.length} days. It is in the garden now.';
}

String _idle(CompanionDay day, String name) {
  final bed = buildGarden(day).first;
  final lines = [
    '$name found a warm patch of sun.',
    '$name has been listening to the grass.',
    '$name is watching a very small beetle.',
    '$name moved a pebble. It looks better there.',
    '$name is counting clouds and losing track.',
    '$name smelled rain, or maybe soup.',
    '$name made friends with a snail.',
    '$name is practising sitting still.',
    '$name saved you a good spot.',
    '$name is thinking about nothing much.',
    if (bed.plants.length > 3) '$name knows every plant here by heart.',
  ];
  return lines[_seed(day.today) % lines.length];
}

int _seed(DateTime day) => day.year * 366 + day.month * 31 + day.day;

/// Something small that could be nice today. Optional, on trust.
class SmallThing {
  const SmallThing(this.id, this.text);
  final String id;
  final String text;
}

const List<SmallThing> _restful = [
  SmallThing('feet_up', 'Put your feet up for five minutes'),
  SmallThing('warm', 'Find something warm to hold'),
  SmallThing('soft', 'Wear the softest thing you own'),
  SmallThing('one_job', 'Let one job wait'),
];
const List<SmallThing> _fresh = [
  SmallThing('outside', 'Step outside for a few minutes'),
  SmallThing('message', 'Message someone you like'),
  SmallThing('route', 'Try a different route'),
  SmallThing('song', 'Put on one good song'),
];
const List<SmallThing> _bright = [
  SmallThing('plan', 'Make a plan you look forward to'),
  SmallThing('move', 'Move in a way you enjoy'),
  SmallThing('thanks', 'Tell someone thank you'),
];
const List<SmallThing> _slow = [
  SmallThing('dim', 'Dim the lights a little early'),
  SmallThing('pouch', 'Pack a small pouch for your bag'),
  SmallThing('surface', 'Clear one surface'),
  SmallThing('slowly', 'Do one thing slowly'),
];
const List<SmallThing> _anyTime = [
  SmallThing('window', 'Look out of a window for a minute'),
  SmallThing('jaw', 'Unclench your jaw'),
  SmallThing('open_window', 'Open a window'),
  SmallThing('drink', 'Drink something you like'),
  SmallThing('line', 'Write one line about today'),
];

/// How often "Another" can be asked for in a day.
const int smallThingSwaps = 3;

/// What fits today. Empty on a day with strong pain, and after a loss: then
/// nothing is suggested at all.
List<SmallThing> smallThingsFor(CompanionDay day) {
  if (day.highPain || day.loss) return const [];
  final record = day.todayRecord;
  if (day.periodDay != null || (record?.symptoms.contains('Cramps') ?? false)) {
    return _restful;
  }
  if (day.calendarOnly || day.policy.stage == LifeStage.perimenopause) {
    return _anyTime;
  }
  return switch (day.phase) {
    CyclePhase.menstrual => _restful,
    CyclePhase.follicular => _fresh,
    CyclePhase.ovulation => _bright,
    // "Before next period" is the last week of the estimate, not all of it.
    CyclePhase.luteal
        when day.phaseModel != null &&
            day.phaseModel!.cycleLength - day.cycleDay! < 7 =>
      _slow,
    _ => _anyTime,
  };
}

/// The small thing on offer today, or null when it was done, or none fits.
SmallThing? smallThingToday(CompanionDay day, CompanionState state) {
  final today = dayKey(day.today);
  final sameDay = state.questDay == today;
  if (sameDay && state.questDone) return null;
  final fitting = smallThingsFor(day);
  if (fitting.isEmpty) return null;
  final shown = sameDay ? state.questShown : const <String>[];
  final pool = {...fitting, ..._anyTime}.toList();
  if (shown.isNotEmpty) {
    for (final thing in pool) {
      if (thing.id == shown.last) return thing;
    }
  }
  return _pick(fitting, day, state, shown);
}

/// The one to show after [smallThingToday] when another is asked for.
SmallThing? nextSmallThing(CompanionDay day, CompanionState state) {
  final sameDay = state.questDay == dayKey(day.today);
  final now = smallThingToday(day, state);
  if (now == null) return null;
  final shown = sameDay && state.questShown.isNotEmpty
      ? state.questShown
      : [now.id];
  if (shown.length > smallThingSwaps) return null;
  return _pick(
    {...smallThingsFor(day), ..._anyTime}.toList(),
    day,
    state,
    shown,
  );
}

SmallThing? _pick(
  List<SmallThing> from,
  CompanionDay day,
  CompanionState state,
  List<String> shown,
) {
  final rested = [
    for (final thing in from)
      if (!shown.contains(thing.id) &&
          !_shownThisWeek(state.questHistory[thing.id], day.today))
        thing,
  ];
  final pool = rested.isNotEmpty
      ? rested
      : [
          for (final thing in from)
            if (!shown.contains(thing.id)) thing,
        ];
  if (pool.isEmpty) return null;
  return pool[_seed(day.today) % pool.length];
}

bool _shownThisWeek(String? key, DateTime today) {
  final days = daysSinceKey(key, today);
  return days != null && days.abs() <= 7;
}
