import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../domain/fertility_chart.dart';

/// Colours and sizes for one chart, so the same painter draws on screen and
/// into an exported picture.
class FertilityChartStyle {
  const FertilityChartStyle({
    required this.ink,
    required this.muted,
    required this.line,
    required this.surface,
    required this.accent,
    required this.shift,
    this.textScale = 1,
    this.fahrenheit = false,
  });

  factory FertilityChartStyle.of(
    BuildContext context, {
    bool fahrenheit = false,
  }) => FertilityChartStyle(
    ink: context.inkColor,
    muted: context.mutedColor,
    line: context.lineColor,
    surface: context.cardColor,
    accent: context.accent.text,
    shift: AppTone.honey.of(context).ink,
    textScale: MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.4),
    fahrenheit: fahrenheit,
  );

  final Color ink, muted, line, surface, accent, shift;
  final double textScale;
  final bool fahrenheit;

  static const double temperatureHeight = 150;
  static const double laneHeight = 34;

  double get axis => 46 * textScale;
  double get lanes => laneHeight * textScale * 3;
  double get height => temperatureHeight + lanes + 24 * textScale;
}

/// Temperature on top; a lane each for ovulation tests, mucus and sex below,
/// on the same days. Every mark has its own shape, so nothing relies on
/// colour alone.
class FertilityChartPainter extends CustomPainter {
  FertilityChartPainter({
    required this.cycle,
    required this.style,
    required this.showShift,
    this.selected,
  });

  final FertilityChartCycle cycle;
  final FertilityChartStyle style;

  /// Draw the cover line and the shift. Off when the estimate policy does
  /// not allow fertility estimates.
  final bool showShift;
  final int? selected;

  double _shown(double c) => style.fahrenheit ? c * 9 / 5 + 32 : c;

  @override
  void paint(Canvas canvas, Size size) {
    final left = style.axis;
    const tempHeight = FertilityChartStyle.temperatureHeight;
    final lane = FertilityChartStyle.laneHeight * style.textScale;
    final length = math.max(cycle.length, 1);
    final step = (size.width - left) / length;
    double x(int day) => left + (day - 0.5) * step;
    final lanesBottom = tempHeight + lane * 3;

    if (selected case final day?) {
      canvas.drawLine(
        Offset(x(day), 0),
        Offset(x(day), lanesBottom),
        Paint()
          ..color = style.muted
          ..strokeWidth = 1,
      );
    }

    final range = cycle.temperatureRange;
    if (range == null) {
      _text(canvas, 'No temperatures', Offset(left + 8, tempHeight / 2 - 8));
    } else {
      double y(double c) =>
          tempHeight -
          12 -
          (c - range.low) / (range.high - range.low) * (tempHeight - 24);
      _text(canvas, _shown(range.high).toStringAsFixed(1), const Offset(0, 4));
      _text(
        canvas,
        _shown(range.low).toStringAsFixed(1),
        const Offset(0, tempHeight - 20),
      );

      final cover = cycle.coverline;
      if (showShift && cover != null) {
        final paint = Paint()
          ..color = style.shift
          ..strokeWidth = 1.5;
        for (var dx = left; dx < size.width; dx += 9) {
          canvas.drawLine(
            Offset(dx, y(cover)),
            Offset(math.min(dx + 5, size.width), y(cover)),
            paint,
          );
        }
      }

      final readings = [
        for (final d in cycle.days)
          if (d.celsius != null) d,
      ];
      final stroke = Paint()
        ..color = style.accent
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round;
      for (var i = 1; i < readings.length; i++) {
        // A missing day stays a gap.
        if (readings[i].cycleDay - readings[i - 1].cycleDay != 1) continue;
        canvas.drawLine(
          Offset(x(readings[i - 1].cycleDay), y(readings[i - 1].celsius!)),
          Offset(x(readings[i].cycleDay), y(readings[i].celsius!)),
          stroke,
        );
      }
      final shift = showShift ? cycle.shiftDays : const <int>{};
      for (final d in readings) {
        final c = Offset(x(d.cycleDay), y(d.celsius!));
        if (shift.contains(d.cycleDay)) {
          // A ring around each of the three higher readings.
          canvas.drawCircle(
            c,
            7.5,
            Paint()
              ..color = style.shift
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2,
          );
        }
        canvas.drawCircle(c, 4.5, Paint()..color = style.surface);
        canvas.drawCircle(
          c,
          3.5,
          Paint()
            ..color = style.accent
            ..strokeWidth = 1.5
            ..style = d.undisturbed ? PaintingStyle.fill : PaintingStyle.stroke,
        );
      }
    }

    final rule = Paint()
      ..color = style.line
      ..strokeWidth = 1;
    for (final (i, label) in const ['Test', 'Mucus', 'Sex'].indexed) {
      final top = tempHeight + lane * i;
      canvas.drawLine(Offset(0, top), Offset(size.width, top), rule);
      _text(canvas, label, Offset(0, top + lane / 2 - 7 * style.textScale));
      final mid = top + lane / 2;
      for (final d in cycle.days) {
        final c = Offset(x(d.cycleDay), mid);
        switch (i) {
          case 0 when d.lh != null:
            if (d.lhPositive) {
              canvas.drawPath(
                Path()
                  ..moveTo(c.dx, c.dy - 6)
                  ..lineTo(c.dx + 6, c.dy + 5)
                  ..lineTo(c.dx - 6, c.dy + 5)
                  ..close(),
                Paint()..color = style.ink,
              );
            } else {
              canvas.drawLine(
                c.translate(-3, 0),
                c.translate(3, 0),
                Paint()
                  ..color = style.muted
                  ..strokeWidth = 2,
              );
            }
          case 1 when d.mucus != null:
            final h = (lane - 10) * mucusRank(d.mucus) / mucusOrder.length;
            canvas.drawRRect(
              RRect.fromLTRBR(
                c.dx - 2.5,
                top + lane - 4 - h,
                c.dx + 2.5,
                top + lane - 4,
                const Radius.circular(2),
              ),
              Paint()..color = style.accent,
            );
          case 2 when d.intimacy:
            canvas.drawCircle(c, 4, Paint()..color = style.ink);
        }
      }
    }
    canvas.drawLine(
      Offset(0, lanesBottom),
      Offset(size.width, lanesBottom),
      rule,
    );
    for (var day = 1; day <= length; day += 7) {
      _text(canvas, '$day', Offset(x(day), lanesBottom + 6), centre: true);
    }
  }

  void _text(Canvas canvas, String text, Offset at, {bool centre = false}) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: AppTextStyles.body(
          fontSize: 11 * style.textScale,
        ).copyWith(color: style.muted),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    painter.paint(canvas, centre ? at.translate(-painter.width / 2, 0) : at);
    painter.dispose();
  }

  @override
  bool shouldRepaint(FertilityChartPainter old) =>
      old.cycle != cycle ||
      old.selected != selected ||
      old.showShift != showShift ||
      old.style.textScale != style.textScale ||
      old.style.ink != style.ink ||
      old.style.fahrenheit != style.fahrenheit;
}
