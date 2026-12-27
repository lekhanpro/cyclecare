import '../../../core/utils/calendar_day.dart';
import 'reminder_planner.dart';

// ─────────────────────────────────────────────────────────────────────────────
// What an iPhone does differently with a schedule
//
//   * A repeating notice there only knows a time of day. It starts with the
//     next one, whatever first date was asked for: a pill already taken today
//     would be asked for again tonight.
//   * At most 64 notices may wait at once. More are dropped without a word.
// ─────────────────────────────────────────────────────────────────────────────

/// Below the limit of 64, which leaves room for snoozes and a test.
const int iosMaxWaiting = 54;

/// How far ahead single notices reach when they stand in for a repeating one.
/// They are set again each time the app opens.
const int iosHorizonDays = 30;

/// [notices] in a form an iPhone delivers on the days that were meant.
List<PlannedNotice> iosNotices(List<PlannedNotice> notices, DateTime now) => [
  for (final n in notices)
    if (_startsTooSoon(n, now))
      for (
        var day = 0;
        day < iosHorizonDays;
        day += n.repeat == NoticeRepeat.weekly ? 7 : 1
      )
        PlannedNotice(
          when: _plusDays(n.when, day),
          title: n.title,
          body: n.body,
        )
    else
      n,
];

/// Whether an earlier match lies between now and the first notice.
bool _startsTooSoon(PlannedNotice n, DateTime now) => switch (n.repeat) {
  NoticeRepeat.daily => _plusDays(n.when, -1).isAfter(now),
  NoticeRepeat.weekly => _plusDays(n.when, -7).isAfter(now),
  NoticeRepeat.monthly || NoticeRepeat.never => false,
};

DateTime _plusDays(DateTime when, int days) {
  final day = addCalendarDays(calendarDay(when), days);
  return DateTime(day.year, day.month, day.day, when.hour, when.minute);
}

/// Which of [waiting] fit on an iPhone: every repeating one, then the soonest.
Set<T> iosFitting<T>(
  Iterable<T> waiting, {
  required bool Function(T) repeats,
  required DateTime Function(T) when,
}) {
  final sorted = waiting.toList()
    ..sort((a, b) {
      if (repeats(a) != repeats(b)) return repeats(a) ? -1 : 1;
      return when(a).compareTo(when(b));
    });
  return sorted.take(iosMaxWaiting).toSet();
}
