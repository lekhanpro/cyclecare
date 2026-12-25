import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/cyclecare_theme.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Small charts for Insights
//
// Each draws recorded counts and nothing between them. None speaks to a screen
// reader: the sentence beside it carries the same numbers, and the sheet
// behind it lists every value.
// ─────────────────────────────────────────────────────────────────────────────

Color _track(BuildContext context) => context.isDark
    ? Colors.white.withValues(alpha: 0.17)
    : AppColors.ink.withValues(alpha: 0.11);

/// One cycle as a bar, one unit of width per day. Period days are filled, days
/// still to come are only outlined, and a cycle left out of estimates is
/// hatched, so nothing rests on colour alone.
class CycleBar extends StatelessWidget {
  const CycleBar({
    super.key,
    required this.days,
    required this.periodDays,
    required this.scaleDays,
    this.estimate,
    this.hatched = false,
    this.height = 14,
  });

  final int days;
  final int periodDays;

  /// Days the full width stands for. A longer cycle is cut, with a gap.
  final int scaleDays;

  /// First and last day of the cycle the next period may start on.
  final (int, int)? estimate;
  final bool hatched;
  final double height;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size(double.infinity, height),
      painter: _CycleBarPainter(
        days: days,
        periodDays: periodDays,
        scaleDays: scaleDays,
        estimate: estimate,
        hatched: hatched,
        track: _track(context),
        period: PhaseColors.of(context).period.fill,
        ink: context.mutedColor,
      ),
    ),
  );
}

class _CycleBarPainter extends CustomPainter {
  const _CycleBarPainter({
    required this.days,
    required this.periodDays,
    required this.scaleDays,
    required this.estimate,
    required this.hatched,
    required this.track,
    required this.period,
    required this.ink,
  });

  final int days;
  final int periodDays;
  final int scaleDays;
  final (int, int)? estimate;
  final bool hatched;
  final Color track;
  final Color period;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.width / scaleDays;
    final radius = Radius.circular(size.height / 2);
    final cut = days > scaleDays;
    final width = math.min(days, scaleDays) * unit;
    if (cut) {
      // A gap near the end: the cycle is longer than the page. Clipped out, so
      // whatever is behind the bar shows through.
      final x = width - 26;
      canvas
        ..save()
        ..clipPath(
          Path()
            ..fillType = PathFillType.evenOdd
            ..addRect(Offset.zero & size)
            ..addPolygon([
              Offset(x + 5, 0),
              Offset(x + 10, 0),
              Offset(x + 5, size.height),
              Offset(x, size.height),
            ], true),
        );
    }
    final bar = RRect.fromLTRBR(0, 0, width, size.height, radius);
    canvas.drawRRect(bar, Paint()..color = track);
    if (hatched) {
      canvas
        ..save()
        ..clipRRect(bar);
      final line = Paint()
        ..color = ink.withValues(alpha: 0.55)
        ..strokeWidth = 1.2;
      for (var x = -size.height; x < width; x += 6) {
        canvas.drawLine(
          Offset(x, size.height),
          Offset(x + size.height, 0),
          line,
        );
      }
      canvas.restore();
    }
    canvas.drawRRect(
      RRect.fromLTRBR(
        0,
        0,
        math.min(math.max(periodDays * unit, size.height), width),
        size.height,
        radius,
      ),
      Paint()..color = period,
    );
    if (cut) canvas.restore();
    if (estimate case (final from, final to)?) {
      final left = (from - 1) * unit;
      final right = math.min(to * unit, size.width);
      if (right > left) {
        canvas.drawRRect(
          RRect.fromLTRBR(
            left + 0.8,
            0.8,
            math.max(right, left + size.height) - 0.8,
            size.height - 0.8,
            radius,
          ),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6
            ..color = period,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_CycleBarPainter old) =>
      old.days != days ||
      old.periodDays != periodDays ||
      old.scaleDays != scaleDays ||
      old.estimate != estimate ||
      old.hatched != hatched ||
      old.track != track ||
      old.period != period;
}

/// Every value as a dot on a line, stacked where they repeat. Shows how spread
/// out a handful of numbers is without pretending they form a trend.
class DotLine extends StatelessWidget {
  const DotLine({
    super.key,
    required this.values,
    required this.label,
    this.minSpan = 10,
    this.zeroLabel,
  });

  final List<int> values;

  /// Names the values at both ends: "27 days".
  final String Function(int value) label;

  /// The line is at least this many units long, so a one-day difference does
  /// not look like a wide spread.
  final int minSpan;

  /// Marks zero, for values either side of it.
  final String? zeroLabel;

  @override
  Widget build(BuildContext context) {
    var low = values.reduce(math.min);
    var high = values.reduce(math.max);
    final first = low;
    final last = high;
    if (zeroLabel != null) {
      final reach = math.max(low.abs(), high.abs());
      low = -reach;
      high = reach;
    }
    final short = minSpan - (high - low);
    if (short > 0) {
      low -= (short / 2).floor();
      high += (short / 2).ceil();
    }
    final counts = <int, int>{};
    for (final value in values) {
      counts[value] = (counts[value] ?? 0) + 1;
    }
    final style = AppTextStyles.body(
      fontSize: 13,
      height: 1.3,
      fontWeight: FontWeight.w600,
    ).copyWith(color: context.inkColor);
    return ExcludeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CustomPaint(
            size: Size(
              double.infinity,
              counts.values.reduce(math.max) * 14 + 12,
            ),
            painter: _DotLinePainter(
              counts: counts,
              low: low,
              high: high,
              zero: zeroLabel != null,
              dot: context.accent.fill,
              line: _track(context),
              ink: context.mutedColor,
            ),
          ),
          const SizedBox(height: 2),
          if (zeroLabel != null)
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: AppSpacing.sm,
              children: [
                Text('Earlier', style: _soft(context)),
                // Without room under its line it would sit under a dot.
                if (MediaQuery.textScalerOf(context).scale(10) <= 14)
                  Text(zeroLabel!, style: _soft(context)),
                Text('Later', style: _soft(context)),
              ],
            )
          else
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              children: [
                Text('Shortest ${label(first)}', style: style),
                if (last != first) Text('Longest ${label(last)}', style: style),
              ],
            ),
        ],
      ),
    );
  }

  static TextStyle _soft(BuildContext context) => AppTextStyles.body(
    fontSize: 13,
    height: 1.3,
  ).copyWith(color: context.mutedColor);
}

class _DotLinePainter extends CustomPainter {
  const _DotLinePainter({
    required this.counts,
    required this.low,
    required this.high,
    required this.zero,
    required this.dot,
    required this.line,
    required this.ink,
  });

  final Map<int, int> counts;
  final int low;
  final int high;
  final bool zero;
  final Color dot;
  final Color line;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    const inset = 8.0;
    double x(int value) =>
        inset + (size.width - inset * 2) * (value - low) / (high - low);
    final base = size.height - 5;
    final axis = Paint()
      ..color = line
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(0, base), Offset(size.width, base), axis);
    for (var value = low; value <= high; value++) {
      canvas.drawLine(
        Offset(x(value), base - 2),
        Offset(x(value), base + 2),
        axis,
      );
    }
    if (zero) {
      canvas.drawLine(
        Offset(x(0), 0),
        Offset(x(0), size.height),
        Paint()
          ..color = ink
          ..strokeWidth = 1.4,
      );
    }
    final fill = Paint()..color = dot;
    for (final MapEntry(key: value, value: count) in counts.entries) {
      for (var i = 0; i < count; i++) {
        canvas.drawCircle(Offset(x(value), base - 9 - i * 14), 5.5, fill);
      }
    }
  }

  @override
  bool shouldRepaint(_DotLinePainter old) =>
      old.counts != counts || old.dot != dot || old.line != line;
}

/// One bar for each cycle day. The height is how many cycles, so the strip
/// reads in grey as well as in colour. An empty day has no bar at all.
class DayStrip extends StatelessWidget {
  const DayStrip({
    super.key,
    required this.values,
    required this.max,
    this.height = 34,
    this.periodDays = 0,
    this.showAxis = true,
    this.color,
  });

  /// A value for each cycle day from day 1. Null is not recorded.
  final List<num?> values;
  final num max;
  final double height;

  /// Days underlined as the usual period.
  final int periodDays;
  final bool showAxis;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final days = values.length;
    return ExcludeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CustomPaint(
            size: Size(double.infinity, height),
            painter: _DayStripPainter(
              values: values,
              max: max,
              periodDays: periodDays,
              bar: color ?? context.accent.fill,
              track: _track(context),
              period: PhaseColors.of(context).period.fill,
            ),
          ),
          if (showAxis) ...[
            const SizedBox(height: 3),
            LayoutBuilder(
              builder: (context, constraints) {
                final style = DotLine._soft(context).copyWith(fontSize: 12);
                final scaler = MediaQuery.textScalerOf(
                  context,
                ).clamp(maxScaleFactor: 1.5);
                final unit = constraints.maxWidth / days;
                return SizedBox(
                  height: scaler.scale(12) * 1.4,
                  child: Stack(
                    children: [
                      for (var day = 1; day <= days; day += day == 1 ? 6 : 7)
                        if (day == 1 ||
                            (day > 7 || unit * 6.5 > scaler.scale(12) * 4.6) &&
                                days - day > 1)
                          Positioned(
                            left: day == 1
                                ? 0
                                : math.min(
                                    (day - 0.5) * unit - 20,
                                    constraints.maxWidth - 40,
                                  ),
                            width: day == 1 ? 80 : 40,
                            child: Text(
                              day == 1 ? 'Day 1' : '$day',
                              textScaler: scaler,
                              textAlign: day == 1
                                  ? TextAlign.start
                                  : TextAlign.center,
                              style: style,
                            ),
                          ),
                    ],
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}

class _DayStripPainter extends CustomPainter {
  const _DayStripPainter({
    required this.values,
    required this.max,
    required this.periodDays,
    required this.bar,
    required this.track,
    required this.period,
  });

  final List<num?> values;
  final num max;
  final int periodDays;
  final Color bar;
  final Color track;
  final Color period;

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.width / values.length;
    const base = 4.0;
    final floor = size.height - base;
    canvas.drawRRect(
      RRect.fromLTRBR(
        0,
        floor + 1.5,
        size.width,
        size.height,
        const Radius.circular(2),
      ),
      Paint()..color = track,
    );
    if (periodDays > 0) {
      canvas.drawRRect(
        RRect.fromLTRBR(
          0,
          floor + 1,
          math.min(periodDays, values.length) * unit,
          size.height,
          const Radius.circular(2),
        ),
        Paint()..color = period,
      );
    }
    final paint = Paint()..color = bar;
    for (final (i, value) in values.indexed) {
      if (value == null || max <= 0) continue;
      // A recorded zero keeps a mark: it is a day that was looked at.
      final height = value == 0 ? 2.0 : 4 + (floor - 5) * value / max;
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTRB(
            i * unit + 0.9,
            floor - height,
            (i + 1) * unit - 0.9,
            floor,
          ),
          topLeft: const Radius.circular(2.5),
          topRight: const Radius.circular(2.5),
        ),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_DayStripPainter old) =>
      old.values != values || old.max != max || old.bar != bar;
}

/// Shares of a whole in steps of one hue, lightest first, with a gap between.
class ShareBar extends StatelessWidget {
  const ShareBar({super.key, required this.parts, required this.colors});
  final List<int> parts;
  final List<Color> colors;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      height: 10,
      child: Row(
        children: [
          for (final (i, part) in parts.indexed)
            if (part > 0)
              Expanded(
                flex: part,
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 1),
                  decoration: BoxDecoration(
                    color: colors[i],
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
        ],
      ),
    ),
  );
}

/// A length from zero, on a track that shows what full would be.
class LengthBar extends StatelessWidget {
  const LengthBar({super.key, required this.fraction, required this.color});
  final double fraction;
  final Color color;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      height: 10,
      alignment: AlignmentDirectional.centerStart,
      decoration: BoxDecoration(
        color: _track(context),
        borderRadius: BorderRadius.circular(3),
      ),
      child: FractionallySizedBox(
        widthFactor: fraction.clamp(0.0, 1.0),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
          child: const SizedBox.expand(),
        ),
      ),
    ),
  );
}
