import '../../../core/utils/calendar_day.dart';
import '../../tracking/domain/cycle_models.dart';

/// How long a positive test keeps counting when no pregnancy is set up. The
/// same span Home and the conceive dashboard use for a positive test.
const positiveTestCountsDays = 60;

/// Whether someone may be pregnant on [day], for urgent advice and nothing
/// else. It leans towards yes: a card shown without need costs a tap, a
/// missed one can cost much more (NHS "Ectopic pregnancy", "Miscarriage").
///
/// Yes while a pregnancy is followed ([pregnant]), and from a positive test
/// for [positiveTestCountsDays] days, unless the pregnancy was recorded as
/// ended ([endedOn]) on or after the test and before [day]. Bleeding after a
/// positive test does not end it, though it may be recorded as a period:
/// that bleeding is what the advice is for.
bool mayBePregnantOn(
  DateTime day, {
  required bool pregnant,
  required Iterable<DateTime> positiveTests,
  DateTime? endedOn,
}) {
  if (pregnant) return true;
  final on = calendarDay(day);
  final ended = endedOn == null ? null : calendarDay(endedOn);
  for (final test in positiveTests) {
    final from = calendarDay(test);
    final since = calendarDaysBetween(from, on);
    if (since < 0 || since > positiveTestCountsDays) continue;
    if (ended != null && !ended.isBefore(from) && !on.isBefore(ended)) {
      continue;
    }
    return true;
  }
  return false;
}

/// The days with a positive pregnancy test, latest first.
List<DateTime> positiveTestDays(Iterable<DailyLog> logs) => [
  for (final log in logs)
    if (log.pregnancyTest == 'Positive') calendarDay(log.date),
]..sort((a, b) => b.compareTo(a));
