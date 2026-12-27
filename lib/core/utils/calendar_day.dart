/// Calendar-day arithmetic. Use these for anything measured in days.
///
/// `a.difference(b).inDays` on local dates loses a day when the clocks go
/// forward (a 23-hour day), and `date.add(Duration(days: n))` leaves midnight.
/// Both have shown people the wrong cycle day, so neither belongs in health
/// code.
library;

/// [value] at local midnight.
DateTime calendarDay(DateTime value) =>
    DateTime(value.year, value.month, value.day);

/// [day] moved by [days] calendar days.
DateTime addCalendarDays(DateTime day, int days) =>
    DateTime(day.year, day.month, day.day + days);

/// Whole calendar days from [from] to [to]; negative when [to] is earlier.
int calendarDaysBetween(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

/// Every calendar day from [start] to [end], both included.
Iterable<DateTime> calendarDayRange(DateTime start, DateTime end) sync* {
  final count = calendarDaysBetween(start, end);
  for (var i = 0; i <= count; i++) {
    yield addCalendarDays(start, i);
  }
}
