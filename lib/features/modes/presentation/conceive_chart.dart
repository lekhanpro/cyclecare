import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../pregnancy/presentation/care_widgets.dart';
import '../domain/conceive_guidance.dart';

/// One cycle, one time axis: temperature on top, then a lane each for LH,
/// mucus and sex. Every lane is named and every mark has its own shape, so
/// nothing depends on colour. The same data is available as a list.
class ConceiveChartCard extends StatefulWidget {
  const ConceiveChartCard({super.key, required this.chart});

  final ConceiveChart chart;

  @override
  State<ConceiveChartCard> createState() => _ConceiveChartCardState();
}

class _ConceiveChartCardState extends State<ConceiveChartCard> {
  int? _selected;
  bool _asList = false;

  static const double _tempHeight = 130;
  static const double _laneHeight = 34;

  /// Room for "Mucus" at the current text size.
  static double _axisFor(double scale) => 42 * scale;

  void _select(Offset position, double width, double axis) {
    final plot = width - axis;
    final day = ((position.dx - axis) / plot * widget.chart.length).floor() + 1;
    setState(() => _selected = day.clamp(1, widget.chart.length));
  }

  @override
  Widget build(BuildContext context) {
    final chart = widget.chart;
    final byDay = {for (final d in chart.days) d.cycleDay: d};
    final selected = _selected == null ? null : byDay[_selected];
    final scale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.4);
    final height = _tempHeight + _laneHeight * 3 * scale + 24 * scale;
    return CareCard(
      icon: AppIcons.temperature,
      tone: AppTone.teal,
      title: 'This cycle',
      children: [
        const SizedBox(height: AppSpacing.md),
        SegmentedTabs<bool>(
          semanticLabel: 'This cycle as',
          segments: const [
            SegmentOption(value: false, label: 'Chart'),
            SegmentOption(value: true, label: 'List'),
          ],
          value: _asList,
          onChanged: (list) => setState(() => _asList = list),
        ),
        const SizedBox(height: AppSpacing.lg),
        if (_asList)
          for (final day in chart.days.reversed)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              child: Text(
                'Day ${day.cycleDay}, ${DateFormat.MMMd().format(day.date)}: '
                '${day.summary}',
                style: careBody(context),
              ),
            )
        else ...[
          LayoutBuilder(
            builder: (context, constraints) => Semantics(
              image: true,
              label:
                  'Chart of this cycle, ${chart.days.length} days recorded. '
                  'Use the list for each day.',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: (d) => _select(
                  d.localPosition,
                  constraints.maxWidth,
                  _axisFor(scale),
                ),
                onHorizontalDragUpdate: (d) => _select(
                  d.localPosition,
                  constraints.maxWidth,
                  _axisFor(scale),
                ),
                child: CustomPaint(
                  size: Size(constraints.maxWidth, height),
                  painter: _ConceivePainter(
                    chart: chart,
                    selected: _selected,
                    textScale: scale,
                    ink: context.inkColor,
                    muted: context.mutedColor,
                    line: context.lineColor,
                    surface: context.cardColor,
                    accent: context.accent.text,
                    fertile: PhaseColors.of(context).fertile.surface,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            _selected == null
                ? 'Tap a day to read it.'
                : 'Day $_selected: ${selected?.summary ?? 'nothing recorded'}.',
            style: careBody(context, size: 13),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            [
              if (chart.fertile != null)
                'Shaded: days that could be fertile, estimated.',
              if (chart.coverline != null)
                'Dashed: cover line. A rise above it can follow ovulation, but '
                    'does not confirm it.',
              'Hollow dots: conditions were unusual or not noted.',
            ].join(' '),
            style: careBody(context, size: 12),
          ),
        ],
      ],
    );
  }
}

class _ConceivePainter extends CustomPainter {
  _ConceivePainter({
    required this.chart,
    required this.selected,
    required this.textScale,
    required this.ink,
    required this.muted,
    required this.line,
    required this.surface,
    required this.accent,
    required this.fertile,
  });

  final ConceiveChart chart;
  final int? selected;
  final double textScale;
  final Color ink;
  final Color muted;
  final Color line;
  final Color surface;
  final Color accent;
  final Color fertile;

  static const _mucusOrder = ['Dry', 'Sticky', 'Creamy', 'Watery', 'Egg-white'];

  @override
  void paint(Canvas canvas, Size size) {
    final left = _ConceiveChartCardState._axisFor(textScale);
    const tempHeight = _ConceiveChartCardState._tempHeight;
    final lane = _ConceiveChartCardState._laneHeight * textScale;
    final plot = size.width - left;
    final step = plot / chart.length;
    double x(int day) => left + (day - 0.5) * step;
    final lanesBottom = tempHeight + lane * 3;

    if (chart.fertile case (final first, final last)) {
      canvas.drawRRect(
        RRect.fromLTRBR(
          x(first) - step / 2,
          0,
          x(last) + step / 2,
          lanesBottom,
          const Radius.circular(8),
        ),
        Paint()..color = fertile,
      );
    }
    if (selected case final day?) {
      canvas.drawLine(
        Offset(x(day), 0),
        Offset(x(day), lanesBottom),
        Paint()
          ..color = muted
          ..strokeWidth = 1,
      );
    }

    // ── Temperature ──
    final readings = [
      for (final d in chart.days)
        if (d.celsius != null) d,
    ];
    if (readings.isEmpty) {
      _text(
        canvas,
        'No temperatures yet',
        Offset(left + 8, tempHeight / 2 - 8),
      );
    } else {
      final values = readings.map((d) => d.celsius!);
      final low =
          math.min(values.reduce(math.min), chart.coverline ?? 99) - 0.1;
      final high =
          math.max(values.reduce(math.max), chart.coverline ?? 0) + 0.1;
      double y(double c) =>
          tempHeight - 12 - (c - low) / (high - low) * (tempHeight - 24);
      _text(canvas, high.toStringAsFixed(1), const Offset(0, 4));
      _text(canvas, low.toStringAsFixed(1), const Offset(0, tempHeight - 20));
      if (chart.coverline case final cover?) {
        final paint = Paint()
          ..color = muted
          ..strokeWidth = 1.5;
        for (var dx = left; dx < size.width; dx += 9) {
          canvas.drawLine(
            Offset(dx, y(cover)),
            Offset(math.min(dx + 5, size.width), y(cover)),
            paint,
          );
        }
      }
      final stroke = Paint()
        ..color = accent
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round;
      for (var i = 1; i < readings.length; i++) {
        // A gap stays a gap: missing days are never drawn through.
        if (readings[i].cycleDay - readings[i - 1].cycleDay != 1) continue;
        canvas.drawLine(
          Offset(x(readings[i - 1].cycleDay), y(readings[i - 1].celsius!)),
          Offset(x(readings[i].cycleDay), y(readings[i].celsius!)),
          stroke,
        );
      }
      for (final d in readings) {
        final c = Offset(x(d.cycleDay), y(d.celsius!));
        canvas.drawCircle(c, 4.5, Paint()..color = surface);
        canvas.drawCircle(
          c,
          3.5,
          Paint()
            ..color = accent
            ..strokeWidth = 1.5
            ..style = d.usualConditions
                ? PaintingStyle.fill
                : PaintingStyle.stroke,
        );
      }
    }

    // ── Lanes ──
    final rule = Paint()
      ..color = line
      ..strokeWidth = 1;
    for (final (i, label) in const ['LH', 'Mucus', 'Sex'].indexed) {
      final top = tempHeight + lane * i;
      canvas.drawLine(Offset(0, top), Offset(size.width, top), rule);
      _text(canvas, label, Offset(0, top + lane / 2 - 7 * textScale));
      final mid = top + lane / 2;
      for (final d in chart.days) {
        final c = Offset(x(d.cycleDay), mid);
        switch (i) {
          case 0 when d.lh != null:
            // Positive is a filled triangle, anything else a short dash.
            if (d.lh == 'Positive') {
              canvas.drawPath(
                Path()
                  ..moveTo(c.dx, c.dy - 6)
                  ..lineTo(c.dx + 6, c.dy + 5)
                  ..lineTo(c.dx - 6, c.dy + 5)
                  ..close(),
                Paint()..color = ink,
              );
            } else {
              canvas.drawLine(
                c.translate(-3, 0),
                c.translate(3, 0),
                Paint()
                  ..color = muted
                  ..strokeWidth = 2,
              );
            }
          case 1 when d.mucus != null:
            // Taller means closer to the egg-white end.
            final rank = _mucusOrder.indexOf(d.mucus!);
            final h = (lane - 10) * ((rank < 0 ? 0 : rank) + 1) / 5;
            canvas.drawRRect(
              RRect.fromLTRBR(
                c.dx - 2.5,
                top + lane - 4 - h,
                c.dx + 2.5,
                top + lane - 4,
                const Radius.circular(2),
              ),
              Paint()..color = accent,
            );
          case 2 when d.sex:
            canvas.drawCircle(c, 4, Paint()..color = ink);
        }
      }
    }
    canvas.drawLine(
      Offset(0, lanesBottom),
      Offset(size.width, lanesBottom),
      rule,
    );

    // ── Days ──
    for (var day = 1; day <= chart.length; day += 7) {
      _text(canvas, '$day', Offset(x(day), lanesBottom + 6), centre: true);
    }
  }

  void _text(Canvas canvas, String text, Offset at, {bool centre = false}) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: AppTextStyles.body(
          fontSize: 11 * textScale,
        ).copyWith(color: muted),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    painter.paint(canvas, centre ? at.translate(-painter.width / 2, 0) : at);
    painter.dispose();
  }

  @override
  bool shouldRepaint(_ConceivePainter old) =>
      old.chart != chart ||
      old.selected != selected ||
      old.textScale != textScale ||
      old.ink != ink ||
      old.accent != accent;
}
