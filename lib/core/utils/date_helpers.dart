import 'package:intl/intl.dart';

import 'calendar_day.dart';

export 'calendar_day.dart';

DateTime dateOnly(DateTime value) =>
    DateTime(value.year, value.month, value.day);

bool isSameDate(DateTime a, DateTime b) => dateOnly(a) == dateOnly(b);

/// Every calendar day from [start] to [end], both included.
Iterable<DateTime> daysInclusive(DateTime start, DateTime end) =>
    calendarDayRange(start, end);

String monthLabel(DateTime value) => DateFormat('MMMM yyyy').format(value);

String shortDate(DateTime value) => DateFormat('MMM d').format(value);
