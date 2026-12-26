import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals, mapEquals;
import 'package:flutter/material.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/cycle_calendar.dart' show DayMarks;
import '../domain/cycle_models.dart';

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

/// How dark a period day is drawn, by how heavy it was. A day recorded without
/// saying so gets the middle one.
Color flowShade(BuildContext context, FlowIntensity? flow) {
  final colors = PhaseColors.of(context);
  final full = DayMarks.recorded(colors);
  return switch (flow) {
    FlowIntensity.spotting ||
    FlowIntensity.light => Color.lerp(full, colors.period.surface, 0.62)!,
    FlowIntensity.heavy || FlowIntensity.veryHeavy => full,
    _ => Color.lerp(full, colors.period.surface, 0.32)!,
  };
}

/// What a [CycleBar] says besides how long the cycle and its period were.
@immutable
class CycleBarMarks {
  const CycleBarMarks({
    this.flow = const {},
    this.fertile,
    this.ovulation,
    this.nextPeriod,
    this.symptom = const [],
  });

  /// Bleeding logged by day of the cycle.
  final Map<int, FlowIntensity> flow;

  /// Estimated, first and last day of the cycle.
  final (int, int)? fertile;
  final int? ovulation;

  /// Days the next period may start on.
  final (int, int)? nextPeriod;

  /// Days the chosen symptom was logged on. Null leaves the lane out.
  final List<int>? symptom;

  @override
  bool operator ==(Object other) =>
      other is CycleBarMarks &&
      mapEquals(other.flow, flow) &&
      other.fertile == fertile &&
      other.ovulation == ovulation &&
      other.nextPeriod == nextPeriod &&
      listEquals(other.symptom, symptom);

  @override
  int get hashCode =>
      Object.hash(flow.length, fertile, ovulation, nextPeriod, symptom?.length);
}

/// One cycle as a bar, one unit of width per day.
///
/// Period days are filled, darker where bleeding was heavier. The fertile days
/// are only outlined and ovulation is a ring, because both are estimates. A
/// cycle left out of estimates is hatched, so nothing rests on colour alone.
/// Under it, a dot for each day the chosen symptom was logged.
class CycleBar extends StatelessWidget {
  const CycleBar({
    super.key,
    required this.days,
    required this.periodDays,
    required this.scaleDays,
    this.marks = const CycleBarMarks(symptom: null),
    this.hatched = false,
  });

  final int days;
  final int periodDays;

  /// Days the full width stands for. A longer cycle is cut, with a gap.
  final int scaleDays;
  final CycleBarMarks marks;
  final bool hatched;

  static const double height = 16;
  static const double lane = 11;

  @override
  Widget build(BuildContext context) {
    final phases = PhaseColors.of(context);
    return ExcludeSemantics(
      child: CustomPaint(
        size: Size(
          double.infinity,
          height + (marks.symptom == null ? 0 : lane),
        ),
        painter: _CycleBarPainter(
          days: days,
          periodDays: periodDays,
          scaleDays: scaleDays,
          marks: marks,
          hatched: hatched,
          track: _track(context),
          shades: [
            for (final flow in FlowIntensity.values) flowShade(context, flow),
          ],
          period: phases.period.text,
          fertile: phases.fertile.text,
          ovulation: phases.ovulation.text,
          symptom: AppTone.violet.of(context).solid,
          ink: context.mutedColor,
          card: context.cardColor,
        ),
      ),
    );
  }
}

class _CycleBarPainter extends CustomPainter {
  const _CycleBarPainter({
    required this.days,
    required this.periodDays,
    required this.scaleDays,
    required this.marks,
    required this.hatched,
    required this.track,
    required this.shades,
    required this.period,
    required this.fertile,
    required this.ovulation,
    required this.symptom,
    required this.ink,
    required this.card,
  });

  final int days;
  final int periodDays;
  final int scaleDays;
  final CycleBarMarks marks;
  final bool hatched;
  final Color track;

  /// By [FlowIntensity.index].
  final List<Color> shades;
  final Color period;
  final Color fertile;
  final Color ovulation;
  final Color symptom;
  final Color ink;
  final Color card;

  @override
  void paint(Canvas canvas, Size size) {
    const height = CycleBar.height;
    const radius = Radius.circular(height / 2);
    final unit = size.width / scaleDays;
    final cut = days > scaleDays;
    final width = math.min(days, scaleDays) * unit;
    canvas.save();
    if (cut) {
      // A gap near the end: the cycle is longer than the page. Clipped out, so
      // whatever is behind the bar shows through.
      final x = width - 26;
      canvas.clipPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(Offset.zero & size)
          ..addPolygon([
            Offset(x + 5, 0),
            Offset(x + 10, 0),
            Offset(x + 5, height),
            Offset(x, height),
          ], true),
      );
    }
    final bar = RRect.fromLTRBR(0, 0, width, height, radius);
    canvas.drawRRect(bar, Paint()..color = track);
    if (hatched) {
      canvas
        ..save()
        ..clipRRect(bar);
      final line = Paint()
        ..color = ink.withValues(alpha: 0.55)
        ..strokeWidth = 1.2;
      for (var x = -height; x < width; x += 6) {
        canvas.drawLine(Offset(x, height), Offset(x + height, 0), line);
      }
      canvas.restore();
    }

    // The period, a step of shade for each day.
    final bled = math.min(periodDays, scaleDays);
    canvas
      ..save()
      ..clipRRect(
        RRect.fromLTRBR(
          0,
          0,
          math.min(math.max(bled * unit, height), width),
          height,
          radius,
        ),
      );
    for (var day = 1; day <= math.max(bled, 1); day++) {
      final flow = marks.flow[day];
      canvas.drawRect(
        Rect.fromLTRB(
          (day - 1) * unit,
          0,
          day == bled ? math.max(day * unit, height) : day * unit + 0.5,
          height,
        ),
        Paint()..color = shades[(flow ?? FlowIntensity.medium).index],
      );
    }
    canvas.restore();
    for (final MapEntry(key: day, value: flow) in marks.flow.entries) {
      if (day <= periodDays || day > scaleDays) continue;
      canvas.drawCircle(
        Offset((day - 0.5) * unit, height / 2),
        2.6,
        Paint()..color = shades[flow.index],
      );
    }

    void outline((int, int) days, Color color) {
      final left = (days.$1 - 1) * unit;
      final right = math.min(days.$2 * unit, size.width);
      if (right <= left) return;
      canvas.drawRRect(
        RRect.fromLTRBR(
          left + 0.8,
          0.8,
          math.max(right, left + height) - 0.8,
          height - 0.8,
          radius,
        ),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..color = color,
      );
    }

    if (marks.fertile case final days?) outline(days, fertile);
    if (marks.ovulation case final day? when day <= scaleDays) {
      final center = Offset((day - 0.5) * unit, height / 2);
      canvas
        ..drawCircle(center, 5.6, Paint()..color = card)
        ..drawCircle(
          center,
          4.8,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6
            ..color = ovulation,
        )
        ..drawCircle(center, 1.9, Paint()..color = ovulation);
    }
    canvas.restore();
    // Past the end of the bar, so it is not cut with it.
    if (marks.nextPeriod case final days?) outline(days, period);
    for (final day in marks.symptom ?? const <int>[]) {
      if (day > scaleDays) continue;
      canvas.drawCircle(
        Offset((day - 0.5) * unit, height + CycleBar.lane - 4),
        2.8,
        Paint()..color = symptom,
      );
    }
  }

  @override
  bool shouldRepaint(_CycleBarPainter old) =>
      old.days != days ||
      old.periodDays != periodDays ||
      old.scaleDays != scaleDays ||
      old.marks != marks ||
      old.hatched != hatched ||
      old.track != track;
}

/// Day numbers over or under anything drawn one unit to a day.
class DayAxis extends StatelessWidget {
  const DayAxis({super.key, required this.days});

  final int days;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: LayoutBuilder(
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
                      textAlign: day == 1 ? TextAlign.start : TextAlign.center,
                      style: style,
                    ),
                  ),
            ],
          ),
        );
      },
    ),
  );
}

/// Cycle lengths in order, over the range usually described. The number is over
/// each point, so nothing has to be read off an axis.
class TrendLine extends StatelessWidget {
  const TrendLine({
    super.key,
    required this.values,
    required this.labels,
    required this.band,
    this.showBand = true,
  });

  /// Oldest first.
  final List<int> values;

  /// Under each point.
  final List<String> labels;
  final (int, int) band;

  /// Off where the usual range is not a comparison to make.
  final bool showBand;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: const Size(double.infinity, 148),
      painter: _TrendPainter(
        values: values,
        labels: labels,
        band: band,
        bandColor: showBand
            ? PhaseColors.of(context).fertile.surface
            : Colors.transparent,
        line: context.accent.fill,
        card: context.cardColor,
        strong: AppTextStyles.body(
          fontSize: 13,
          height: 1.2,
          fontWeight: FontWeight.w700,
        ).copyWith(color: context.inkColor),
        soft: DotLine._soft(context).copyWith(fontSize: 12),
        scaler: MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.5),
      ),
    ),
  );
}

class _TrendPainter extends CustomPainter {
  const _TrendPainter({
    required this.values,
    required this.labels,
    required this.band,
    required this.bandColor,
    required this.line,
    required this.card,
    required this.strong,
    required this.soft,
    required this.scaler,
  });

  final List<int> values;
  final List<String> labels;
  final (int, int) band;
  final Color bandColor;
  final Color line;
  final Color card;
  final TextStyle strong;
  final TextStyle soft;
  final TextScaler scaler;

  @override
  void paint(Canvas canvas, Size size) {
    final foot = scaler.scale(12) * 1.6;
    final low = math.min(band.$1, values.reduce(math.min));
    final longest = values.reduce(math.max);
    final high = math.max(band.$2, longest);
    // A number near the top of the band needs room over it.
    final head = high - longest > 6 ? 2.0 : scaler.scale(13) * 1.2 + 10;
    double y(num value) =>
        head + (size.height - foot - head - 6) * (high - value) / (high - low);
    final step = size.width / values.length;
    double x(int i) => (i + 0.5) * step;
    canvas.drawRRect(
      RRect.fromLTRBR(
        0,
        y(band.$2),
        size.width,
        y(band.$1),
        const Radius.circular(10),
      ),
      Paint()..color = bandColor,
    );
    final points = [
      for (final (i, value) in values.indexed) Offset(x(i), y(value)),
    ];
    canvas.drawPath(
      Path()..addPolygon(points, false),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = line,
    );
    // Every number that fits, always keeping the newest.
    TextPainter text(String value, TextStyle style) => TextPainter(
      text: TextSpan(text: value, style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    int skip(List<String> words, TextStyle style) {
      var widest = 0.0;
      for (final word in words) {
        final painter = text(word, style);
        widest = math.max(widest, painter.width);
        painter.dispose();
      }
      return math.max(1, ((widest + 5) / step).ceil());
    }

    final everyValue = skip([for (final v in values) '$v'], strong);
    final everyLabel = skip(labels, soft);
    void write(String word, TextStyle style, double at, double top) {
      final painter = text(word, style);
      painter
        ..paint(
          canvas,
          Offset(
            (at - painter.width / 2).clamp(0, size.width - painter.width),
            top,
          ),
        )
        ..dispose();
    }

    for (final (i, point) in points.indexed) {
      final newest = i == points.length - 1;
      canvas
        ..drawCircle(point, 6, Paint()..color = card)
        ..drawCircle(point, 4.4, Paint()..color = line);
      if (newest) {
        canvas.drawCircle(
          point,
          7.5,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6
            ..color = line,
        );
      }
      final fromEnd = points.length - 1 - i;
      if (fromEnd % everyValue == 0) {
        write(
          '${values[i]}',
          strong,
          point.dx,
          point.dy - scaler.scale(13) * 1.2 - 9,
        );
      }
      if (fromEnd % everyLabel == 0) {
        write(labels[i], soft, point.dx, size.height - foot + 4);
      }
    }
  }

  @override
  bool shouldRepaint(_TrendPainter old) =>
      !listEquals(old.values, values) ||
      !listEquals(old.labels, labels) ||
      old.band != band ||
      old.bandColor != bandColor ||
      old.line != line ||
      old.scaler != scaler;
}

/// How far each value was from zero, a dot each, stacked where they repeat.
/// Shows how spread out a handful of numbers is without pretending they form a
/// trend.
class DotLine extends StatelessWidget {
  const DotLine({super.key, required this.values, required this.zeroLabel});

  final List<int> values;
  final String zeroLabel;

  @override
  Widget build(BuildContext context) {
    // At least this wide, so one day off does not look like a lot.
    final reach = values.map((value) => value.abs()).fold(5, math.max);
    final counts = <int, int>{};
    for (final value in values) {
      counts[value] = (counts[value] ?? 0) + 1;
    }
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
              low: -reach,
              high: reach,
              dot: context.accent.fill,
              line: _track(context),
              ink: context.mutedColor,
            ),
          ),
          const SizedBox(height: 2),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: AppSpacing.sm,
            children: [
              Text('Earlier', style: _soft(context)),
              // Without room under its line it would sit under a dot.
              if (MediaQuery.textScalerOf(context).scale(10) <= 14)
                Text(zeroLabel, style: _soft(context)),
              Text('Later', style: _soft(context)),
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
    required this.dot,
    required this.line,
    required this.ink,
  });

  final Map<int, int> counts;
  final int low;
  final int high;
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
    canvas.drawLine(
      Offset(x(0), 0),
      Offset(x(0), size.height),
      Paint()
        ..color = ink
        ..strokeWidth = 1.4,
    );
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
          if (showAxis) ...[const SizedBox(height: 3), DayAxis(days: days)],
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
