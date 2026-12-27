import 'dart:math' as math;
import 'dart:ui' show PointMode;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../core/providers/app_settings_provider.dart';
import '../core/services/haptics.dart';
import '../core/theme/app_accents.dart';
import '../core/theme/app_contrast.dart';
import '../core/theme/app_icons.dart';
import '../core/theme/app_motion.dart';
import '../core/theme/app_springs.dart';
import '../core/theme/app_text_styles.dart';
import '../core/theme/app_tokens.dart';
import '../core/theme/app_tones.dart';
import '../core/theme/phase_colors.dart';
import '../core/utils/date_helpers.dart';
import '../features/tracking/domain/cycle_models.dart';
import 'app_card.dart';
import 'motion.dart';

/// What a day says out loud, shared by the month grid and the week strip.
String cycleDateSemanticLabel({
  required DateTime day,
  required DayStatus status,
  required bool selected,
  required bool today,
  bool? hasLog,
  double? likelihood,
}) => [
  DateFormat.yMMMMEEEEd().format(day),
  if (selected) 'selected',
  if (today) 'today',
  ?switch (status) {
    DayStatus.period => 'period recorded',
    DayStatus.spotting => 'spotting recorded',
    DayStatus.predictedPeriod => switch (likelihood) {
      null => 'period estimated',
      >= 0.6 => 'period estimated, likely',
      >= 0.3 => 'period estimated, possible',
      _ => 'period estimated, less likely',
    },
    DayStatus.fertile => 'most likely fertile, estimated',
    DayStatus.fertilePossible => 'possibly fertile, estimated',
    DayStatus.ovulation => 'estimated ovulation day',
    DayStatus.pms => 'estimated premenstrual day',
    DayStatus.normal => null,
  },
  if (hasLog ?? false) 'has a log',
].join(', ');

// ─────────────────────────────────────────────────────────────────────────────
// Day marks
//
// One painter for the month grid, the week strip and the key, so the key can
// never explain a mark the grid does not draw. Each mark has its own shape, so
// none of them depends on telling two colours apart:
//
//   period recorded     a solid disc
//   spotting recorded   a solid bar under the number
//   period estimated    a dotted ring, its inside darker the likelier the day
//   most likely fertile a soft disc in a dashed ring
//   possibly fertile    a faint dashed ring
//   ovulation, est.     the same as most likely fertile, with a dot on it
//   premenstrual, est.  a dashed bar under the number
//
// Solid means recorded; a broken line means estimated. Something logged is a
// small dot under the day.
// ─────────────────────────────────────────────────────────────────────────────

abstract final class DayMarks {
  static const double _largest = 38;

  /// Width of the disc in a [cell]. A selection ring fits around it.
  static double diameterIn(Size cell) =>
      math.min(_largest, math.min(cell.width - 6, cell.height - 4));

  /// A recorded day. Deep enough for the number on it to be white.
  static Color recorded(PhaseColors colors) =>
      colors.brightness == Brightness.dark
      ? colors.period.fillStrong
      : _recordedLight;
  static final Color _recordedLight = AppContrast.adjust(
    AppTone.rose.seed,
    toward: Colors.black,
    against: Colors.white,
  );

  /// The colour of the number on a day.
  static Color ink(DayStatus status, PhaseColors colors, Color page) =>
      status == DayStatus.period ? colors.period.onFillStrong : page;

  /// Draws the mark of [status] centred in [cell].
  static void paint(
    Canvas canvas,
    Rect cell,
    DayStatus status,
    PhaseColors colors, {
    double? likelihood,
  }) {
    if (status == DayStatus.normal) return;
    final center = cell.center;
    final r = diameterIn(cell.size) / 2;
    final rose = colors.period.fill;
    switch (status) {
      case DayStatus.period:
        canvas.drawCircle(
          center,
          r,
          Paint()..color = DayMarks.recorded(colors),
        );
      case DayStatus.predictedPeriod:
        final dark = colors.brightness == Brightness.dark;
        canvas.drawCircle(
          center,
          r,
          Paint()
            ..color = rose.withValues(
              alpha:
                  (dark ? 0.10 : 0.06) +
                  (dark ? 0.34 : 0.28) * (likelihood ?? 0.5).clamp(0.0, 1.0),
            ),
        );
        _ring(canvas, center, r, colors.period.text, 2, dots: true);
      case DayStatus.fertile || DayStatus.ovulation:
        canvas.drawCircle(center, r, Paint()..color = colors.fertile.surface);
        _ring(canvas, center, r, colors.fertile.text, 1.3);
        if (status == DayStatus.ovulation) {
          canvas.drawCircle(
            Offset(center.dx, center.dy - r),
            math.max(2.6, r * 0.2),
            Paint()..color = colors.ovulation.fill,
          );
        }
      case DayStatus.fertilePossible:
        _ring(
          canvas,
          center,
          r,
          colors.fertile.text.withValues(alpha: 0.42),
          1,
        );
      case DayStatus.spotting:
        _bar(canvas, center, r, rose, dashed: false);
      case DayStatus.pms:
        _bar(canvas, center, r, colors.luteal().text, dashed: true);
      case DayStatus.normal:
        break;
    }
  }

  static void _bar(
    Canvas canvas,
    Offset center,
    double r,
    Color color, {
    required bool dashed,
  }) {
    final y = center.dy + r - 3;
    final half = r * 0.42;
    final paint = Paint()
      ..color = color
      ..strokeWidth = dashed ? 2 : 3.6
      ..strokeCap = StrokeCap.round;
    if (!dashed) {
      canvas.drawLine(
        Offset(center.dx - half, y),
        Offset(center.dx + half, y),
        paint,
      );
      return;
    }
    for (final x in const [-1.0, 0.0, 1.0]) {
      final at = center.dx + x * half;
      canvas.drawLine(Offset(at - 0.8, y), Offset(at + 0.8, y), paint);
    }
  }

  /// A broken ring: round dots, or short dashes.
  static void _ring(
    Canvas canvas,
    Offset center,
    double radius,
    Color color,
    double width, {
    bool dots = false,
  }) {
    final r = radius - width / 2;
    final count = (2 * math.pi * r / (dots ? 4.6 : 7)).round();
    final step = 2 * math.pi / count;
    final paint = Paint()..color = color;
    if (dots) {
      paint
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round;
      canvas.drawPoints(PointMode.points, [
        for (var i = 0; i < count; i++)
          center + Offset.fromDirection(i * step, r),
      ], paint);
      return;
    }
    paint
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    final box = Rect.fromCircle(center: center, radius: r);
    for (var i = 0; i < count; i++) {
      canvas.drawArc(box, i * step, step * 0.55, false, paint);
    }
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Month grid
//
// Painted, not built: a month is one picture with a light semantic node per
// day, so months can run past each other without a frame dropped. Only the days
// of the month are shown. The neighbours' days said the same thing twice and
// could be tapped by mistake.
//
// It comes in two shapes. [CycleCalendar] is a card with arrows, for a page
// that shows one month at a time. [CycleCalendar.page] is a bare month, one of
// many running down a page.
// ─────────────────────────────────────────────────────────────────────────────

class CycleCalendar extends StatefulWidget {
  const CycleCalendar({
    required this.month,
    required this.selectedDate,
    required this.statusFor,
    required this.onSelected,
    required ValueChanged<DateTime> this.onMonthChanged,
    this.hasLogFor,
    this.likelihoodFor,
    this.today,
    this.weekStart = WeekStart.monday,
    this.onPaint,
    super.key,
  });

  /// A bare month under its own name, exactly [heightOf] tall.
  const CycleCalendar.page({
    required this.month,
    required this.selectedDate,
    required this.statusFor,
    required this.onSelected,
    required DateTime this.today,
    this.hasLogFor,
    this.likelihoodFor,
    this.weekStart = WeekStart.monday,
    this.onPaint,
    super.key,
  }) : onMonthChanged = null;

  final DateTime month;
  final DateTime? selectedDate;
  final DayStatus Function(DateTime day) statusFor;
  final ValueChanged<DateTime> onSelected;

  /// Null for a bare month.
  final ValueChanged<DateTime>? onMonthChanged;
  final bool Function(DateTime day)? hasLogFor;

  /// The chance of an estimated period day, 0 to 1, or null when unknown.
  final double? Function(DateTime day)? likelihoodFor;
  final DateTime? today;
  final WeekStart weekStart;

  /// Set while period days are being edited: called for the day a finger lands
  /// on ([start] true) and for each new day it reaches. Every day up to today
  /// then has a ring to fill. A sideways drag draws; up and down still scrolls.
  final void Function(DateTime day, {required bool start})? onPaint;

  /// The most rows a month needs.
  static const int weekRows = 6;
  static const double rowHeight = 54;

  static const double _titleSize = 21;
  static const double _weekdaySize = 12;

  static double _headerHeight(BuildContext context) => math.max(
    AppLayout.minTouchTarget,
    MediaQuery.textScalerOf(context).scale(_titleSize) * 1.3,
  );

  /// Rows [month] needs.
  static int rowsOf(DateTime month, WeekStart weekStart) {
    final lead =
        (DateTime.utc(month.year, month.month).weekday -
            weekStart.weekday +
            7) %
        7;
    return (lead + DateTime.utc(month.year, month.month + 1, 0).day + 6) ~/ 7;
  }

  /// The row [day] is in, from 0.
  static int rowOf(DateTime day, WeekStart weekStart) {
    final lead =
        (DateTime.utc(day.year, day.month).weekday - weekStart.weekday + 7) % 7;
    return (lead + day.day - 1) ~/ 7;
  }

  /// Height of a bare month's name: a row, so where a month of six weeks fits,
  /// a shorter one leaves room for exactly the next month's name.
  static double nameHeight(BuildContext context) => math.max(
    rowHeight,
    MediaQuery.textScalerOf(context).scale(18) * 1.3 + 22,
  );

  /// Height of a bare month with [rows] rows.
  static double heightOf(BuildContext context, int rows) =>
      nameHeight(context) + rows * rowHeight;

  /// Six complete weeks around [month].
  static List<DateTime> visibleDays(DateTime month, WeekStart weekStart) {
    final first = DateTime(month.year, month.month);
    final offset = (first.weekday - weekStart.weekday + 7) % 7;
    final start = addCalendarDays(first, -offset);
    return List.generate(42, (index) => addCalendarDays(start, index));
  }

  @override
  State<CycleCalendar> createState() => _CycleCalendarState();
}

class _CycleCalendarState extends State<CycleCalendar>
    with SingleTickerProviderStateMixin {
  late final SpringValue _press;
  int? _pressed;
  int? _painted;

  // Not where it is first used: a month can go before it was ever drawn.
  @override
  void initState() {
    super.initState();
    _press = SpringValue(vsync: this);
  }

  @override
  void dispose() {
    _press.dispose();
    super.dispose();
  }

  void _down(int? index) {
    if (index == null) return;
    setState(() => _pressed = index);
    if (Motion.of(context).reduced) {
      _press.jumpTo(1);
    } else {
      _press.animateTo(1, AppSprings.press);
    }
  }

  void _up() {
    if (Motion.of(context).reduced) {
      _press.jumpTo(0);
    } else {
      _press.animateTo(0, AppSprings.release);
    }
  }

  @override
  Widget build(BuildContext context) {
    final today = widget.today ?? calendarDay(DateTime.now());
    final onMonthChanged = widget.onMonthChanged;
    final rows = CycleCalendar.rowsOf(widget.month, widget.weekStart);
    final cells = [
      for (final day in CycleCalendar.visibleDays(
        widget.month,
        widget.weekStart,
      ).take(rows * 7))
        day.month != widget.month.month
            ? null
            : _Cell(
                day: day,
                status: widget.statusFor(day),
                likelihood: widget.likelihoodFor?.call(day),
                hasLog: widget.hasLogFor?.call(day) ?? false,
                today: isSameDate(day, today),
                selected:
                    widget.selectedDate != null &&
                    isSameDate(day, widget.selectedDate!),
                dim: widget.onPaint != null && day.isAfter(today),
              ),
    ];
    final grid = LayoutBuilder(
      builder: (context, constraints) => _grid(
        context,
        cells,
        Size(constraints.maxWidth / 7, CycleCalendar.rowHeight),
      ),
    );
    if (onMonthChanged == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: CycleCalendar.nameHeight(context),
            child: _MonthName(month: widget.month, thisYear: today.year),
          ),
          grid,
        ],
      );
    }
    return AppCard(
      emphasis: CardEmphasis.floating,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.md,
      ),
      child: Column(
        children: [
          SizedBox(
            height: CycleCalendar._headerHeight(context),
            child: _MonthHeader(
              month: widget.month,
              onPrevious: () => onMonthChanged(
                DateTime(widget.month.year, widget.month.month - 1),
              ),
              onNext: () => onMonthChanged(
                DateTime(widget.month.year, widget.month.month + 1),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          CalendarWeekdays(weekStart: widget.weekStart),
          const SizedBox(height: AppSpacing.xs),
          grid,
        ],
      ),
    );
  }

  Widget _grid(BuildContext context, List<_Cell?> cells, Size cell) {
    int? indexAt(Offset p) {
      if (p.dx < 0 || p.dy < 0) return null;
      final column = p.dx ~/ cell.width;
      final row = p.dy ~/ cell.height;
      final index = row * 7 + column;
      if (column > 6 || index >= cells.length) return null;
      return cells[index] == null ? null : index;
    }

    void paintAt(Offset p, {required bool start}) {
      final index = indexAt(p);
      if (start) _painted = null;
      if (index == null || index == _painted) return;
      final cell = cells[index]!;
      final first = start || _painted == null;
      // A stroke cannot begin on a day ahead, but one that runs past today
      // still fills up to today: the session stops it there.
      if (cell.dim && first) return;
      _painted = index;
      if (!first) Haptics.scrub();
      widget.onPaint!(cell.day, start: first);
    }

    final painting = widget.onPaint != null;
    final text = AppTextStyles.body(fontSize: 16, height: 1.1);
    return RawGestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      gestures: {
        // Sideways draws a run of days; up and down is left to the page.
        if (painting)
          _DrawRecognizer:
              GestureRecognizerFactoryWithHandlers<_DrawRecognizer>(
                _DrawRecognizer.new,
                (r) => r
                  // From where the finger landed, not where it was recognised.
                  ..dragStartBehavior = DragStartBehavior.down
                  ..onStart = ((d) {
                    Haptics.selection();
                    paintAt(d.localPosition, start: true);
                  })
                  ..onUpdate = (d) => paintAt(d.localPosition, start: false),
              ),
        TapGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
              TapGestureRecognizer.new,
              (r) => r
                ..onTapDown = ((d) => _down(indexAt(d.localPosition)))
                ..onTapCancel = _up
                ..onTapUp = (d) {
                  _up();
                  final index = indexAt(d.localPosition);
                  if (index == null) return;
                  Haptics.selection();
                  painting
                      ? paintAt(d.localPosition, start: true)
                      : widget.onSelected(cells[index]!.day);
                },
            ),
      },
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _MonthPainter(
            cells: cells,
            cell: cell,
            colors: PhaseColors.of(context),
            page: context.inkColor,
            accent: context.accent,
            scaler: MediaQuery.textScalerOf(context),
            style: text,
            muted: context.mutedColor,
            editing: painting,
            pressed: _pressed,
            press: _press,
          ),
          child: SizedBox(
            height: cell.height * (cells.length ~/ 7),
            child: Stack(
              children: [
                for (final (i, day) in cells.indexed)
                  if (day != null)
                    Positioned(
                      left: i % 7 * cell.width,
                      top: i ~/ 7 * cell.height,
                      width: cell.width,
                      height: cell.height,
                      child: Semantics(
                        button: true,
                        enabled: !day.dim,
                        selected: painting
                            ? day.status == DayStatus.period
                            : day.selected,
                        label: cycleDateSemanticLabel(
                          day: day.day,
                          status: day.status,
                          selected: false,
                          today: day.today,
                          hasLog: day.hasLog,
                          likelihood: day.likelihood,
                        ),
                        hint: painting
                            ? 'Turns this period day on or off'
                            : 'Opens this day',
                        onTap: day.dim
                            ? null
                            : painting
                            ? () => widget.onPaint!(day.day, start: true)
                            : () => widget.onSelected(day.day),
                        child: const SizedBox.expand(),
                      ),
                    ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Takes a drag that starts out more sideways than up or down, and then follows
/// it anywhere. The page keeps the rest, so months still scroll while editing.
class _DrawRecognizer extends PanGestureRecognizer {
  Offset _from = Offset.zero;
  Offset _at = Offset.zero;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    _from = _at = event.position;
    super.addAllowedPointer(event);
  }

  @override
  void handleEvent(PointerEvent event) {
    _at = event.position;
    super.handleEvent(event);
  }

  @override
  bool hasSufficientGlobalDistanceToAccept(
    PointerDeviceKind pointerDeviceKind,
    double? deviceTouchSlop,
  ) {
    final moved = _at - _from;
    return moved.dx.abs() >
            computeHitSlop(pointerDeviceKind, gestureSettings) &&
        moved.dx.abs() * 1.5 > moved.dy.abs();
  }
}

@immutable
class _Cell {
  const _Cell({
    required this.day,
    required this.status,
    required this.likelihood,
    required this.hasLog,
    required this.today,
    required this.selected,
    required this.dim,
  });

  final DateTime day;
  final DayStatus status;
  final double? likelihood;
  final bool hasLog;
  final bool today;
  final bool selected;
  final bool dim;

  @override
  bool operator ==(Object other) =>
      other is _Cell &&
      other.day == day &&
      other.status == status &&
      other.likelihood == likelihood &&
      other.hasLog == hasLog &&
      other.today == today &&
      other.selected == selected &&
      other.dim == dim;

  @override
  int get hashCode =>
      Object.hash(day, status, likelihood, hasLog, today, selected, dim);
}

class _MonthPainter extends CustomPainter {
  _MonthPainter({
    required this.cells,
    required this.cell,
    required this.colors,
    required this.page,
    required this.muted,
    required this.accent,
    required this.scaler,
    required this.style,
    required this.editing,
    required this.pressed,
    required this.press,
  }) : super(repaint: press);

  final List<_Cell?> cells;
  final Size cell;
  final PhaseColors colors;
  final Color page;
  final Color muted;
  final AccentRoles accent;
  final TextScaler scaler;
  final TextStyle style;

  /// Period days are being changed: a ring to fill under every number.
  final bool editing;
  final int? pressed;
  final SpringValue press;

  /// Radius of the ring under a number while editing.
  static const double _tickRadius = 11;

  @override
  void paint(Canvas canvas, Size size) {
    for (final (i, day) in cells.indexed) {
      if (day == null) continue;
      final rect = Rect.fromLTWH(
        i % 7 * cell.width,
        i ~/ 7 * cell.height,
        cell.width,
        cell.height,
      );
      // The mark sits a little high, with the logged dot under it.
      final mark = Rect.fromLTRB(
        rect.left,
        rect.top,
        rect.right,
        rect.bottom - 10,
      );
      final held = i == pressed ? press.value.clamp(0.0, 1.0) : 0.0;
      if (held > 0.001 && !day.dim) {
        canvas.drawCircle(
          (editing ? rect : mark).center,
          DayMarks.diameterIn(mark.size) * (0.56 + 0.08 * held),
          Paint()..color = page.withValues(alpha: 0.10 * held),
        );
      }
      editing ? _choice(canvas, rect, day) : _day(canvas, mark, day);
    }
  }

  void _day(Canvas canvas, Rect mark, _Cell day) {
    DayMarks.paint(
      canvas,
      mark,
      day.status,
      colors,
      likelihood: day.likelihood,
    );
    final ink = DayMarks.ink(day.status, colors, page);
    if (day.selected || day.today) {
      canvas.drawCircle(
        mark.center,
        DayMarks.diameterIn(mark.size) / 2 + 3,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = day.selected ? 2.2 : 1.6
          ..color = day.selected ? page : accent.text,
      );
    }
    _number(
      canvas,
      mark.center,
      Size(DayMarks.diameterIn(mark.size) - 6, mark.height - 14),
      day,
      day.today && day.status != DayStatus.period ? accent.text : ink,
    );
    if (day.hasLog) {
      canvas.drawCircle(
        Offset(mark.center.dx, mark.bottom + 4.5),
        2.3,
        Paint()..color = muted,
      );
    }
  }

  /// A number over a ring: empty, or filled and ticked.
  void _choice(Canvas canvas, Rect rect, _Cell day) {
    final center = Offset(rect.center.dx, rect.bottom - _tickRadius - 4);
    _number(
      canvas,
      Offset(rect.center.dx, rect.top + 13),
      Size(rect.width - 12, 21),
      day,
      day.dim
          ? page.withValues(alpha: 0.38)
          : day.today
          ? accent.text
          : page,
    );
    if (day.dim) return;
    if (day.status != DayStatus.period) {
      canvas.drawCircle(
        center,
        _tickRadius - 0.8,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = muted.withValues(alpha: 0.7),
      );
      return;
    }
    canvas
      ..drawCircle(
        center,
        _tickRadius,
        Paint()..color = DayMarks.recorded(colors),
      )
      ..drawPath(
        Path()
          ..moveTo(center.dx - 4.4, center.dy + 0.2)
          ..lineTo(center.dx - 1.3, center.dy + 3.4)
          ..lineTo(center.dx + 4.6, center.dy - 3.4),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = colors.period.onFillStrong,
      );
  }

  /// The widest date, so every number is drawn at one size.
  late final Size _widest = () {
    final text = _text('30', style.copyWith(fontWeight: FontWeight.w800));
    final size = text.size;
    text.dispose();
    return size;
  }();

  TextPainter _text(String text, TextStyle style) => TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    textScaler: scaler,
  )..layout();

  /// A two-digit date stays on one line in [room] at any text size.
  void _number(Canvas canvas, Offset center, Size room, _Cell day, Color ink) {
    final text = _text(
      '${day.day.day}',
      style.copyWith(
        color: ink,
        fontWeight: day.today ? FontWeight.w800 : FontWeight.w500,
      ),
    );
    final fit = math.min(
      1.0,
      math.min(room.width / _widest.width, room.height / _widest.height),
    );
    canvas
      ..save()
      ..translate(
        center.dx - text.width * fit / 2,
        center.dy - text.height * fit / 2,
      )
      ..scale(fit);
    text.paint(canvas, Offset.zero);
    canvas.restore();
    text.dispose();
  }

  @override
  bool shouldRepaint(_MonthPainter old) {
    if (old.cell != cell ||
        old.colors.brightness != colors.brightness ||
        old.accent != accent ||
        old.page != page ||
        old.scaler != scaler ||
        old.editing != editing ||
        old.cells.length != cells.length ||
        old.pressed != pressed) {
      return true;
    }
    for (var i = 0; i < cells.length; i++) {
      if (old.cells[i] != cells[i]) return true;
    }
    return false;
  }
}

class _MonthName extends StatelessWidget {
  const _MonthName({required this.month, required this.thisYear});
  final DateTime month;
  final int thisYear;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    label: monthLabel(month),
    excludeSemantics: true,
    child: Align(
      alignment: const Alignment(0, 0.4),
      child: Text.rich(
        TextSpan(
          text: DateFormat.MMMM().format(month),
          children: [
            if (month.year != thisYear)
              TextSpan(
                text: ' ${month.year}',
                style: TextStyle(
                  color: context.mutedColor,
                  fontWeight: FontWeight.w500,
                ),
              ),
          ],
        ),
        maxLines: 1,
        style: AppTextStyles.heading(
          fontSize: 18,
          letterSpacing: -0.3,
        ).copyWith(color: context.inkColor),
      ),
    ),
  );
}

class _MonthHeader extends StatelessWidget {
  const _MonthHeader({
    required this.month,
    required this.onPrevious,
    required this.onNext,
  });

  final DateTime month;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final style = AppTextStyles.heading(
      fontSize: CycleCalendar._titleSize,
      letterSpacing: -0.4,
    );
    final previous = DateTime(month.year, month.month - 1);
    final next = DateTime(month.year, month.month + 1);
    return Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            label: monthLabel(month),
            excludeSemantics: true,
            child: Padding(
              padding: const EdgeInsetsDirectional.only(start: AppSpacing.sm),
              // One line, scaled down if needed: "December 2026" at 200% on a
              // small phone otherwise breaks inside the word.
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: Text.rich(
                  TextSpan(
                    text: DateFormat.MMMM().format(month),
                    children: [
                      TextSpan(
                        text: ' ${DateFormat.y().format(month)}',
                        style: TextStyle(
                          color: context.mutedColor,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                  maxLines: 1,
                  softWrap: false,
                  style: style.copyWith(color: context.inkColor),
                ),
              ),
            ),
          ),
        ),
        _NavButton(
          icon: AppIcons.back,
          label: 'Previous month, ${monthLabel(previous)}',
          onTap: onPrevious,
        ),
        _NavButton(
          icon: AppIcons.forward,
          label: 'Next month, ${monthLabel(next)}',
          onTap: onNext,
        ),
      ],
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: () {
      Haptics.selection();
      onTap();
    },
    haptic: false,
    semanticLabel: label,
    excludeChildSemantics: true,
    borderRadius: BorderRadius.circular(AppRadii.pill),
    child: SizedBox.square(
      dimension: AppLayout.minTouchTarget,
      child: Icon(icon, size: 20, color: context.accent.text),
    ),
  );
}

/// The letters over the columns.
class CalendarWeekdays extends StatelessWidget {
  const CalendarWeekdays({super.key, required this.weekStart});

  final WeekStart weekStart;

  static double heightOf(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(CycleCalendar._weekdaySize) * 1.5;

  @override
  Widget build(BuildContext context) {
    // Any week will do: only the names of its days are shown.
    final first = addCalendarDays(DateTime(2024), weekStart.weekday - 1);
    final style = AppTextStyles.body(
      fontSize: CycleCalendar._weekdaySize,
      height: 1.5,
      fontWeight: FontWeight.w600,
    ).copyWith(color: context.mutedColor);
    return ExcludeSemantics(
      child: Row(
        children: [
          for (var i = 0; i < 7; i++)
            Expanded(
              child: Text(
                DateFormat.E().format(addCalendarDays(first, i))[0],
                textAlign: TextAlign.center,
                style: style,
              ),
            ),
        ],
      ),
    );
  }
}
