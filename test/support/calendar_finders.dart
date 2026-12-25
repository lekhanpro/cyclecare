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
