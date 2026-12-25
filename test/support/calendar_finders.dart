import 'package:cyclecare/widgets/cycle_calendar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

/// The cell of [day] in the month grid, found by the label a screen reader
/// hears.
Finder calendarDayCell(DateTime day) {
  final label = DateFormat.yMMMMEEEEd().format(day);
  return find.descendant(
    of: find.byType(CycleCalendar),
    matching: find.byWidgetPredicate(
      (widget) =>
          widget is Semantics &&
          (widget.properties.label?.startsWith(label) ?? false),
    ),
  );
}

/// Taps [day] where a finger would. The label sits over the painted grid, so
/// the grid takes the touch, not the finder's own widget.
Future<void> tapCalendarDay(WidgetTester tester, DateTime day) =>
    tester.tapAt(tester.getCenter(calendarDayCell(day)));
