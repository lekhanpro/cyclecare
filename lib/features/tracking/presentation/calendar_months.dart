import 'package:flutter/material.dart';

import '../../../core/providers/app_settings_provider.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../domain/cycle_models.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Months down the page
//
// One list, a hundred years either way, that opens on today. Every month's
// height is known without building it, so any day can be reached at once and
// only the months near the screen exist.
// ─────────────────────────────────────────────────────────────────────────────

/// The months on screen, the one being read, and whether today is in sight.
typedef MonthsInView = ({
  DateTime first,
  DateTime focus,
  DateTime last,
  bool today,
});

class CalendarMonths extends StatefulWidget {
  const CalendarMonths({
    super.key,
    required this.today,
    required this.openOn,
    required this.selected,
    required this.weekStart,
    required this.statusFor,
    required this.onSelected,
    required this.onVisible,
    this.likelihoodFor,
    this.hasLogFor,
    this.onPaint,
    this.gutter = AppSpacing.md,
    this.bottomInset = 0,
  });

  final DateTime today;

  /// The day in the middle when the list is first shown.
  final DateTime openOn;
  final DateTime? selected;
  final WeekStart weekStart;
  final DayStatus Function(DateTime day) statusFor;
  final double? Function(DateTime day)? likelihoodFor;
  final bool Function(DateTime day)? hasLogFor;
  final ValueChanged<DateTime> onSelected;

  /// See [CycleCalendar.onPaint].
  final void Function(DateTime day, {required bool start})? onPaint;

  /// Each time any of these changes.
  final ValueChanged<MonthsInView> onVisible;
  final double gutter;

  /// Height of what floats over the bottom of the list.
  final double bottomInset;

  @override
  State<CalendarMonths> createState() => CalendarMonthsState();
}

class CalendarMonthsState extends State<CalendarMonths> {
  static const _years = 100;
  final _center = GlobalKey();

  late final DateTime _origin = DateTime(widget.today.year, widget.today.month);
  ScrollController? _scroll;
  late _Heights _heights;
  double _viewport = 0;
  double _focus = 0;
  (int, int, int, bool)? _seen;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _measure();
  }

  @override
  void didUpdateWidget(CalendarMonths old) {
    super.didUpdateWidget(old);
    if (old.weekStart != widget.weekStart) _measure();
  }

  @override
  void dispose() {
    _scroll?.dispose();
    super.dispose();
  }

  DateTime _month(int index) => DateTime(_origin.year, _origin.month + index);

  int _indexOf(DateTime day) =>
      (day.year - _origin.year) * 12 + day.month - _origin.month;

  void _measure() => _heights = _Heights(
    name: CycleCalendar.nameHeight(context),
    rows: (index) => CycleCalendar.rowsOf(_month(index), widget.weekStart),
    count: _years * 12,
  );

  double _middleOf(DateTime day) =>
      _heights.topOf(_indexOf(day)) +
      CycleCalendar.nameHeight(context) +
      (CycleCalendar.rowOf(day, widget.weekStart) + 0.5) *
          CycleCalendar.rowHeight;

  /// Where on screen the day being looked at sits. While editing it is low,
  /// because only days before it can be filled in.
  double _focusIn(double height) =>
      (height - widget.bottomInset) * (widget.onPaint == null ? 0.5 : 0.7);

  double _offsetFor(DateTime day) => _middleOf(day) - _focusIn(_viewport);

  /// Brings [day] to the middle of the list.
  void show(DateTime day, {bool animate = false}) {
    final scroll = _scroll;
    if (scroll == null || !scroll.hasClients) return;
    final to = _offsetFor(day);
    final near = (to - scroll.offset).abs() < _viewport * 6;
    if (animate && near && !Motion.of(context).reduced) {
      scroll.animateTo(to, duration: AppDurations.modal, curve: AppCurves.out);
    } else {
      scroll.jumpTo(to);
    }
  }

  void _look() {
    final scroll = _scroll;
    if (!mounted || scroll == null || !scroll.hasClients) return;
    final top = scroll.offset;
    final bottom = top + _viewport;
    final today = _middleOf(widget.today);
    final seen = (
      _heights.indexAt(top),
      _heights.indexAt(top + _focus),
      _heights.indexAt(bottom),
      today > top && today < bottom - widget.bottomInset,
    );
    if (seen == _seen) return;
    _seen = seen;
    widget.onVisible((
      first: _month(seen.$1),
      focus: _month(seen.$2),
      last: _month(seen.$3),
      today: seen.$4,
    ));
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      if (_viewport != constraints.maxHeight) {
        // The same day stays in focus when the list grows or shrinks.
        final focus = _focus;
        _viewport = constraints.maxHeight;
        _focus = _focusIn(_viewport);
        if (_scroll case final scroll? when scroll.hasClients) {
          scroll.position.correctBy(focus - _focus);
        }
        WidgetsBinding.instance.addPostFrameCallback((_) => _look());
      }
      final scroll = _scroll ??= ScrollController(
        initialScrollOffset: _offsetFor(widget.openOn),
      )..addListener(_look);
      Widget months(int Function(int i) indexOf, {Key? key}) =>
          SliverVariedExtentList.builder(
            key: key,
            itemCount: _years * 12,
            itemExtentBuilder: (i, _) =>
                i < _years * 12 ? _heights.of(indexOf(i)) : null,
            itemBuilder: (context, i) => Padding(
              padding: EdgeInsets.symmetric(horizontal: widget.gutter),
              child: CycleCalendar.page(
                month: _month(indexOf(i)),
                today: widget.today,
                selectedDate: widget.selected,
                weekStart: widget.weekStart,
                statusFor: widget.statusFor,
                likelihoodFor: widget.likelihoodFor,
                hasLogFor: widget.hasLogFor,
                onSelected: widget.onSelected,
                onPaint: widget.onPaint,
              ),
            ),
          );
      return CustomScrollView(
        controller: scroll,
        center: _center,
        slivers: [
          months((i) => -1 - i),
          months((i) => i, key: _center),
          SliverPadding(padding: EdgeInsets.only(bottom: widget.bottomInset)),
        ],
      );
    },
  );
}

/// Month heights either side of the first one, worked out once. The list asks
/// for all of them on every layout.
class _Heights {
  _Heights({
    required double name,
    required int Function(int index) rows,
    required int count,
  }) : _after = [
         for (var i = 0; i < count; i++)
           name + rows(i) * CycleCalendar.rowHeight,
       ],
       _before = [
         for (var i = 1; i <= count; i++)
           name + rows(-i) * CycleCalendar.rowHeight,
       ];

  final List<double> _after;
  final List<double> _before;

  double of(int index) => index < 0 ? _before[-1 - index] : _after[index];

  /// Where a month starts, with the current month at 0.
  double topOf(int index) {
    final from = index.clamp(-_before.length, _after.length - 1);
    var top = 0.0;
    for (var i = 0; i < from; i++) {
      top += _after[i];
    }
    for (var i = -1; i >= from; i--) {
      top -= of(i);
    }
    return top;
  }

  int indexAt(double offset) {
    var index = 0;
    var top = 0.0;
    while (offset < top && index > -_before.length) {
      index--;
      top -= of(index);
    }
    while (index < _after.length - 1 && offset >= top + of(index)) {
      top += of(index);
      index++;
    }
    return index;
  }
}
