import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../core/providers/app_settings_provider.dart';
import '../core/services/haptics.dart';
import '../core/theme/app_accents.dart';
import '../core/theme/app_icons.dart';
import '../core/theme/app_motion.dart';
import '../core/theme/app_springs.dart';
import '../core/theme/app_text_styles.dart';
import '../core/theme/app_tokens.dart';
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
//   period recorded     solid
//   spotting recorded   a solid bar under the number
//   period estimated    an outline, filled higher the likelier the day
//   most likely fertile a soft fill in a dashed outline
//   possibly fertile    a faint dashed outline, not filled
//   ovulation, est.     the same as most likely fertile, with a dot
//   premenstrual, est.  a dashed bar under the number
//
// Solid means recorded; an open outline or a dashed line means estimated.
// ─────────────────────────────────────────────────────────────────────────────

abstract final class DayMarks {
  static bool connects(DayStatus a, DayStatus b) {
    // Ovulation sits inside the fertile days and must not break their run.
    DayStatus run(DayStatus s) =>
        s == DayStatus.ovulation ? DayStatus.fertile : s;
    return run(a) == run(b) && a != DayStatus.normal;
  }

  /// The colour of the number on a day.
  static Color ink(DayStatus status, PhaseColors colors, Color page) =>
      status == DayStatus.period ? colors.period.onFill : page;

  static void paint(
    Canvas canvas,
    Rect cell,
    DayStatus status,
    PhaseColors colors, {
    double? likelihood,
    double? before,
    double? after,
    bool left = false,
    bool right = false,
  }) {
    if (status == DayStatus.normal) return;
    const inset = 2.0;
    final rect = Rect.fromLTRB(
      cell.left + (left ? 0 : inset),
      cell.top + inset,
      cell.right - (right ? 0 : inset),
      cell.bottom - inset,
    );
    final r = Radius.circular(
      math.min(AppRadii.calendarDay, rect.shortestSide / 2),
    );
    final shape = RRect.fromRectAndCorners(
      rect,
      topLeft: left ? Radius.zero : r,
      bottomLeft: left ? Radius.zero : r,
      topRight: right ? Radius.zero : r,
      bottomRight: right ? Radius.zero : r,
    );
    switch (status) {
      case DayStatus.period:
        // A hair of overlap, or neighbouring cells show a seam.
        canvas.drawRRect(
          right
              ? RRect.fromRectAndCorners(
                  Rect.fromLTRB(
                    rect.left,
                    rect.top,
                    rect.right + 0.5,
                    rect.bottom,
                  ),
                  topLeft: left ? Radius.zero : r,
                  bottomLeft: left ? Radius.zero : r,
                )
              : shape,
          Paint()..color = colors.period.fill,
        );
      case DayStatus.predictedPeriod:
        // The level runs on into the neighbouring days, so a run reads as one
        // rise and fall instead of steps.
        double y(double? chance) =>
            rect.bottom - rect.height * (chance ?? 0.5).clamp(0.12, 1.0);
        double between(double? other) => y(
          ((likelihood ?? 0.5) + (other ?? likelihood ?? 0.5)) / 2,
        );
        canvas
          ..save()
          ..clipRRect(shape)
          ..drawPath(
            Path()
              ..moveTo(rect.left, rect.bottom)
              ..lineTo(rect.left, left ? between(before) : y(likelihood))
              ..lineTo(rect.center.dx, y(likelihood))
              ..lineTo(rect.right, right ? between(after) : y(likelihood))
              ..lineTo(rect.right, rect.bottom)
              ..close(),
            Paint()
              ..color = colors.period.fill.withValues(
                alpha: colors.brightness == Brightness.dark ? 0.34 : 0.26,
              ),
          )
          ..restore();
        _outline(canvas, rect, r, left, right, colors.period.fill, 1.5);
      case DayStatus.fertile || DayStatus.ovulation:
        canvas.drawRRect(
          shape,
          // Told from the possible days by the fill, not by a second colour.
          Paint()..color = colors.fertile.fill.withValues(alpha: 0.24),
        );
        _outline(
          canvas,
          rect,
          r,
          left,
          right,
          colors.fertile.text,
          1.4,
          dashed: true,
        );
        if (status == DayStatus.ovulation) {
          canvas.drawCircle(
            Offset(rect.center.dx, rect.top + rect.height * 0.16),
            math.max(2.4, rect.height * 0.07),
            Paint()..color = colors.ovulation.fill,
          );
        }
      case DayStatus.fertilePossible:
        _outline(
          canvas,
          rect,
          r,
          left,
          right,
          colors.fertile.text.withValues(alpha: 0.5),
          1,
          dashed: true,
        );
      case DayStatus.spotting:
        _bar(canvas, rect, false, false, colors.period.fill, dashed: false);
      case DayStatus.pms:
        _bar(canvas, rect, left, right, colors.luteal().text, dashed: true);
      case DayStatus.normal:
        break;
    }
  }

  static void _bar(
    Canvas canvas,
    Rect rect,
    bool left,
    bool right,
    Color color, {
    required bool dashed,
  }) {
    final y = rect.bottom - 2;
    final pad = rect.width * 0.18;
    final from = rect.left + (left ? 0 : pad);
    final to = rect.right - (right ? 0 : pad);
    final paint = Paint()
      ..color = color
      ..strokeWidth = dashed ? 2 : 4
      ..strokeCap = StrokeCap.round;
    if (!dashed) {
      canvas.drawLine(Offset(from, y), Offset(to, y), paint);
      return;
    }
    for (var x = from + 2; x < to; x += 6) {
      canvas.drawLine(
        Offset(x, y),
        Offset(math.min(x + 1.5, to), y),
        paint,
      );
    }
  }

  /// An outline left open where the next day carries on.
  static void _outline(
    Canvas canvas,
    Rect rect,
    Radius radius,
    bool left,
    bool right,
    Color color,
    double width, {
    bool dashed = false,
  }) {
    final box = rect.deflate(width / 2);
    final r = radius.x - width / 2;
    final l = left ? rect.left : box.left;
    final e = right ? rect.right : box.right;
    final path = Path();
    if (left && right) {
      path
        ..moveTo(l, box.top)
        ..lineTo(e, box.top)
        ..moveTo(l, box.bottom)
        ..lineTo(e, box.bottom);
    } else if (left) {
      path
        ..moveTo(l, box.top)
        ..lineTo(e - r, box.top)
        ..arcToPoint(Offset(e, box.top + r), radius: Radius.circular(r))
        ..lineTo(e, box.bottom - r)
        ..arcToPoint(Offset(e - r, box.bottom), radius: Radius.circular(r))
        ..lineTo(l, box.bottom);
    } else if (right) {
      path
        ..moveTo(e, box.top)
        ..lineTo(l + r, box.top)
        ..arcToPoint(
          Offset(l, box.top + r),
          radius: Radius.circular(r),
          clockwise: false,
        )
        ..lineTo(l, box.bottom - r)
        ..arcToPoint(
          Offset(l + r, box.bottom),
          radius: Radius.circular(r),
          clockwise: false,
        )
        ..lineTo(e, box.bottom);
    } else {
      path.addRRect(RRect.fromRectAndRadius(box, Radius.circular(r)));
    }
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    if (!dashed) {
      canvas.drawPath(path, paint);
      return;
    }
    for (final metric in path.computeMetrics()) {
      for (var d = 1.0; d < metric.length; d += 6.5) {
        canvas.drawPath(
          metric.extractPath(d, math.min(d + 3.5, metric.length)),
          paint,
        );
      }
    }
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Month grid
//
// Painted, not built: a month is one picture with a light semantic node per
// day, so two of them can slide past each other without a frame dropped. Only
// the days of the month are shown. The neighbours' days said the same thing
// twice and could be tapped by mistake.
// ─────────────────────────────────────────────────────────────────────────────

class CycleCalendar extends StatefulWidget {
  const CycleCalendar({
    required this.month,
    required this.selectedDate,
    required this.statusFor,
    required this.onSelected,
    required this.onMonthChanged,
    this.hasLogFor,
    this.likelihoodFor,
    this.today,
    this.weekStart = WeekStart.monday,
    this.onTitleTap,
    this.onPaint,
    super.key,
  });

  final DateTime month;
  final DateTime? selectedDate;
  final DayStatus Function(DateTime day) statusFor;
  final ValueChanged<DateTime> onSelected;
  final ValueChanged<DateTime> onMonthChanged;
  final bool Function(DateTime day)? hasLogFor;

  /// The chance of an estimated period day, 0 to 1, or null when unknown.
  final double? Function(DateTime day)? likelihoodFor;
  final DateTime? today;
  final WeekStart weekStart;

  /// Tapping the month's name.
  final VoidCallback? onTitleTap;

  /// Set while days are being painted: called for the day a finger lands on
  /// ([start] true) and for each new day it reaches. The grid then owns every
  /// drag that starts on it, and days after today are dimmed.
  final void Function(DateTime day, {required bool start})? onPaint;

  /// Always six rows, so nothing below the grid moves from month to month.
  static const int weekRows = 6;

  static const double _titleSize = 21;
  static const double _weekdaySize = 12;
  static const double _maxCell = 60;

  static double _headerHeight(BuildContext context) => math.max(
    AppLayout.minTouchTarget,
    MediaQuery.textScalerOf(context).scale(_titleSize) * 1.3,
  );

  static double _cellHeight(double width) =>
      math.min(_maxCell, (width - AppSpacing.sm * 2) / 7 / 0.9);

  /// Exact height of one month at [width], for a pager that has to be given it.
  static double pageHeight(BuildContext context, double width) =>
      AppSpacing.md * 2 +
      _headerHeight(context) +
      AppSpacing.sm +
      MediaQuery.textScalerOf(context).scale(_weekdaySize) * 1.5 +
      AppSpacing.xs +
      _cellHeight(width) * weekRows;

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
  late final SpringValue _press = SpringValue(vsync: this);
  int? _pressed;
  int? _painted;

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
    final days = CycleCalendar.visibleDays(widget.month, widget.weekStart);
    final cells = [
      for (final day in days)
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
              onTap: widget.onTitleTap,
              onPrevious: () => widget.onMonthChanged(
                DateTime(widget.month.year, widget.month.month - 1),
              ),
              onNext: () => widget.onMonthChanged(
                DateTime(widget.month.year, widget.month.month + 1),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          _WeekHeader(weekStart: widget.weekStart),
          const SizedBox(height: AppSpacing.xs),
          LayoutBuilder(
            builder: (context, constraints) => _grid(
              context,
              cells,
              Size(
                constraints.maxWidth / 7,
                CycleCalendar._cellHeight(
                  constraints.maxWidth + AppSpacing.sm * 2,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _grid(BuildContext context, List<_Cell?> cells, Size cell) {
    int? indexAt(Offset p) {
      if (p.dx < 0 || p.dy < 0) return null;
      final column = p.dx ~/ cell.width;
      final row = p.dy ~/ cell.height;
      if (column > 6 || row >= CycleCalendar.weekRows) return null;
      final index = row * 7 + column;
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
        if (painting)
          _PaintRecognizer:
              GestureRecognizerFactoryWithHandlers<_PaintRecognizer>(
                _PaintRecognizer.new,
                (r) => r
                  ..onDown = ((d) {
                    Haptics.selection();
                    paintAt(d.localPosition, start: true);
                  })
                  ..onUpdate = (d) => paintAt(d.localPosition, start: false),
              )
        else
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
                    widget.onSelected(cells[index]!.day);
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
            pressed: _pressed,
            press: _press,
          ),
          child: SizedBox(
            height: cell.height * CycleCalendar.weekRows,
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

/// Owns a touch from the moment it lands, so painting never turns into a
/// scroll or a page swipe.
class _PaintRecognizer extends PanGestureRecognizer {
  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolve(GestureDisposition.accepted);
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
    required this.accent,
    required this.scaler,
    required this.style,
    required this.pressed,
    required this.press,
  }) : super(repaint: press);

  final List<_Cell?> cells;
  final Size cell;
  final PhaseColors colors;
  final Color page;
  final AccentRoles accent;
  final TextScaler scaler;
  final TextStyle style;
  final int? pressed;
  final SpringValue press;

  @override
  void paint(Canvas canvas, Size size) {
    for (final (i, day) in cells.indexed) {
      if (day == null) continue;
      final column = i % 7;
      final rect = Rect.fromLTWH(
        column * cell.width,
        i ~/ 7 * cell.height,
        cell.width,
        cell.height,
      );
      bool joins(int other) =>
          cells[other] != null &&
          DayMarks.connects(day.status, cells[other]!.status);
      final left = column > 0 && joins(i - 1);
      final right = column < 6 && joins(i + 1);
      DayMarks.paint(
        canvas,
        rect,
        day.status,
        colors,
        likelihood: day.likelihood,
        before: left ? cells[i - 1]!.likelihood : null,
        after: right ? cells[i + 1]!.likelihood : null,
        left: left,
        right: right,
      );
      if (i == pressed && press.value > 0.001) {
        canvas.drawCircle(
          rect.center,
          cell.width * (0.42 + 0.10 * press.value),
          Paint()
            ..color = page.withValues(
              alpha: 0.10 * press.value.clamp(0.0, 1.0),
            ),
        );
      }
      final ink = DayMarks.ink(day.status, colors, page);
      if (day.selected || day.today) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            rect.deflate(4.5),
            const Radius.circular(AppRadii.compact + 1),
          ),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = day.selected ? 2.4 : 2
            ..color = day.status == DayStatus.period
                ? ink
                : day.selected
                ? page
                : accent.text,
        );
      }
      _number(canvas, rect, day, ink);
    }
  }

  void _number(Canvas canvas, Rect rect, _Cell day, Color ink) {
    final color = day.dim
        ? ink.withValues(alpha: 0.32)
        : day.today && day.status != DayStatus.period
        ? accent.text
        : ink;
    final text = TextPainter(
      text: TextSpan(
        text: '${day.day.day}',
        style: style.copyWith(
          color: color,
          fontWeight: day.today ? FontWeight.w800 : FontWeight.w500,
        ),
      ),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    // A two-digit date stays on one line in its own cell at any text size.
    final fit = math.min(
      1.0,
      math.min(
        (rect.width - 12) / text.width,
        (rect.height - 18) / text.height,
      ),
    );
    canvas
      ..save()
      ..translate(
        rect.center.dx - text.width * fit / 2,
        rect.center.dy - text.height * fit / 2 - (day.hasLog ? 1.5 : 0),
      )
      ..scale(fit);
    text.paint(canvas, Offset.zero);
    canvas.restore();
    text.dispose();
    if (day.hasLog) {
      canvas.drawCircle(
        Offset(rect.center.dx, rect.bottom - rect.height * 0.2),
        2.2,
        Paint()..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_MonthPainter old) {
    if (old.cell != cell ||
        old.colors.brightness != colors.brightness ||
        old.accent != accent ||
        old.page != page ||
        old.scaler != scaler ||
        old.pressed != pressed) {
      return true;
    }
    for (var i = 0; i < cells.length; i++) {
      if (old.cells[i] != cells[i]) return true;
    }
    return false;
  }
}

class _MonthHeader extends StatelessWidget {
  const _MonthHeader({
    required this.month,
    required this.onTap,
    required this.onPrevious,
    required this.onNext,
  });

  final DateTime month;
  final VoidCallback? onTap;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    final style = AppTextStyles.heading(
      fontSize: CycleCalendar._titleSize,
      letterSpacing: -0.4,
    );
    final title = Padding(
      padding: const EdgeInsetsDirectional.only(start: AppSpacing.sm),
      // One line, scaled down if needed: "December 2026" at 200% on a small
      // phone otherwise breaks inside the word.
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerStart,
        child: Row(
          children: [
            Text.rich(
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
            if (onTap != null) ...[
              const SizedBox(width: AppSpacing.xs),
              Icon(AppIcons.down, size: 18, color: context.mutedColor),
            ],
          ],
        ),
      ),
    );
    final previous = DateTime(month.year, month.month - 1);
    final next = DateTime(month.year, month.month + 1);
    return Row(
      children: [
        Expanded(
          child: onTap == null
              ? Semantics(
                  header: true,
                  label: monthLabel(month),
                  excludeSemantics: true,
                  child: SizedBox.expand(child: title),
                )
              : Pressable(
                  onTap: onTap,
                  scale: 0.98,
                  semanticLabel: monthLabel(month),
                  semanticHint: 'Shows the whole year',
                  excludeChildSemantics: true,
                  child: SizedBox.expand(child: title),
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

class _WeekHeader extends StatelessWidget {
  const _WeekHeader({required this.weekStart});

  final WeekStart weekStart;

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
