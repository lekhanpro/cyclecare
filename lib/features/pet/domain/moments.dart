import '../../../core/utils/calendar_day.dart';
import '../pet_models.dart';
import 'companion_record.dart';
import 'found_things.dart';

/// The most an earlier history can bring with it: the first eight things.
const int maxImportedMoments = 36;

/// Quiet moments so far. The number is never shown.
///
/// A recorded day is one, whatever was recorded and whenever it was written
/// down, so catching up is worth the same and nobody gains by recording more
/// than they want to. Breathing and a small thing add one each per day.
int totalMoments(CompanionState state, Iterable<CompanionRecord> records) {
  final since = state.since;
  final days = <DateTime>{
    for (final r in records)
      if (since == null || !calendarDay(r.date).isBefore(since))
        calendarDay(r.date),
  };
  var bonus = 0;
  for (final bits in state.bonus.values) {
    if (bits & CompanionState.breathBit != 0) bonus++;
    if (bits & CompanionState.smallThingBit != 0) bonus++;
  }
  return state.importedMoments + days.length + bonus;
}

/// The next thing the companion has brought back, if one is due.
///
/// One at a time: another waits for a later visit. Nothing says it is coming.
FoundThing? dueFind(CompanionState state, Iterable<CompanionRecord> records) {
  final waiting = foundThingsById[state.pendingFind];
  if (waiting != null) return waiting;
  if (thingsForMoments(totalMoments(state, records)) <= state.found.length) {
    return null;
  }
  for (final thing in foundThings) {
    if (!state.found.contains(thing.id)) return thing;
  }
  return null;
}
