import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/units.dart';
import '../../../widgets/widgets.dart';
import '../domain/cycle_analytics.dart';
import '../domain/cycle_models.dart';
import '../domain/insights_summary.dart';

/// Temperature chart with the fertility-awareness coverline drawn across it.
class TemperatureChart extends StatelessWidget {
  const TemperatureChart({
    super.key,
    required this.analysis,
    required this.unit,
    required this.readingTone,
    required this.aboveTone,
    this.days,
  });

  /// Room for the numbers at the left, and for the names of the lanes under
  /// the chart, so a day is in one place in both.
  static double axisOf(BuildContext context) =>
      34 + laneText(context).scale(12) / 12 * 52;

  /// How far the names of the lanes grow with the person's text.
  static TextScaler laneText(BuildContext context) =>
      MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);

  final TemperatureAnalysis analysis;
  final TemperatureUnit unit;

  /// First and last cycle day shown. The readings' own when null.
  final (int, int)? days;

  /// Readings under usual conditions below any descriptive coverline.
  final Color readingTone;

  /// Readings at or above the coverline, and the coverline itself.
  final Color aboveTone;

  @override
  Widget build(BuildContext context) {
    final motion = Motion.of(context);
    final text = Theme.of(context).textTheme;
    final points = analysis.points;
    final values = [
      for (final point in points) unit.fromCelsius(point.celsius),
    ];
    final coverline = analysis.coverline == null
        ? null
        : unit.fromCelsius(analysis.coverline!);
    final tickStyle = text.labelSmall?.copyWith(color: context.subtleColor);
    final byDay = {for (final point in points) point.cycleDay: point};
    final plotted = <FlSpot>[];
    for (var i = 0; i < points.length; i++) {
      if (i > 0 && points[i].cycleDay - points[i - 1].cycleDay > 1) {
        plotted.add(FlSpot.nullSpot);
      }
      plotted.add(FlSpot(points[i].cycleDay.toDouble(), values[i]));
    }

    // Padded to include the coverline, otherwise it can sit outside the
    // plotted range and simply not render.
    final lowest =
        min(values.reduce(min), coverline ?? values.reduce(min)) - 0.2;
    final highest =
        max(values.reduce(max), coverline ?? values.reduce(max)) + 0.2;

    final (first, last) = days ?? (points.first.cycleDay, points.last.cycleDay);

    return LineChart(
      duration: motion(AppDurations.normal),
      curve: AppCurves.out,
      LineChartData(
        minX: first.toDouble() - (first == last ? 0.5 : 0),
        maxX: last.toDouble() + (first == last ? 0.5 : 0),
        minY: lowest,
        maxY: highest,
        borderData: FlBorderData(show: false),
        gridData: FlGridData(
          drawVerticalLine: false,
          getDrawingHorizontalLine: (_) => FlLine(
            color: context.lineColor,
            strokeWidth: AppStrokes.hairline,
          ),
        ),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: axisOf(context),
              getTitlesWidget: (value, meta) {
                if (value != meta.min && value != meta.max) {
                  return const SizedBox.shrink();
                }
                return Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: Text(value.toStringAsFixed(1), style: tickStyle),
                  ),
                );
              },
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 26,
              interval: max(1.0, (last - first) / 5).ceilToDouble(),
              getTitlesWidget: (value, meta) {
                final day = value.toInt();
                // The last day is left out where it would run into the one
                // before it.
                final past = value % meta.appliedInterval;
                if (value != day.toDouble() ||
                    value == meta.max &&
                        past > 0 &&
                        past < meta.appliedInterval * 0.7) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xs),
                  child: Text('$day', style: tickStyle),
                );
              },
            ),
          ),
        ),
        extraLinesData: ExtraLinesData(
          horizontalLines: [
            if (coverline != null)
              HorizontalLine(
                y: coverline,
                color: aboveTone,
                strokeWidth: 1.4,
                dashArray: const [5, 4],
                label: HorizontalLineLabel(
                  show: true,
                  alignment: Alignment.topRight,
                  style: text.labelSmall?.copyWith(
                    color: PhaseColors.of(context).ovulation.text,
                    fontWeight: FontWeight.w900,
                  ),
                  labelResolver: (_) => 'Cover line',
                ),
              ),
          ],
        ),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            tooltipBorderRadius: BorderRadius.circular(AppRadii.compact),
            fitInsideHorizontally: true,
            fitInsideVertically: true,
            getTooltipColor: (_) =>
                context.isDark ? AppColors.darkCard : AppColors.ink,
            getTooltipItems: (spots) => [
              for (final spot in spots)
                if (byDay[spot.x.toInt()] case final point?)
                  LineTooltipItem(
                    '${unit.show(point.celsius)}, day ${point.cycleDay}\n'
                    '${point.context.isEmpty ? 'Conditions not logged' : point.context.join(', ')}',
                    text.labelSmall?.copyWith(color: AppColors.white) ??
                        const TextStyle(color: AppColors.white),
                  )
                else
                  null,
            ],
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: plotted,
            isCurved: false,
            color: readingTone,
            barWidth: 2.6,
            dotData: FlDotData(
              show: true,
              getDotPainter: (spot, _, __, ___) {
                final point = byDay[spot.x.toInt()];
                final usable =
                    point != null &&
                    point.context.length == 1 &&
                    point.context.single == 'Usual conditions';
                if (!usable) {
                  if (point?.context.isEmpty ?? true) {
                    return FlDotSquarePainter(
                      size: 8,
                      color: context.cardColor,
                      strokeWidth: 2,
                      strokeColor: context.subtleColor,
                    );
                  }
                  return FlDotCirclePainter(
                    radius: 4,
                    color: context.cardColor,
                    strokeWidth: 2,
                    strokeColor: context.subtleColor,
                  );
                }
                // Above-coverline is a temperature comparison, not proof of ovulation.
                final above = coverline != null && spot.y >= coverline;
                if (above) {
                  return FlDotSquarePainter(
                    size: 6,
                    color: aboveTone,
                    strokeWidth: 2,
                    strokeColor: context.cardColor,
                  );
                }
                return FlDotCirclePainter(
                  radius: 3,
                  color: readingTone,
                  strokeWidth: 2,
                  strokeColor: context.cardColor,
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// One line of marks under the temperature chart, on the same days.
@immutable
class TemperatureLane {
  const TemperatureLane({
    required this.name,
    required this.symbol,
    required this.tone,
    required this.marks,
    required this.spoken,
  });

  /// Short enough for the space beside the chart.
  final String name;
  final String symbol;
  final AppTone tone;

  /// How strongly each day is filled, 0 to 1. 0 is an open ring: something was
  /// logged, and it was not the thing the lane looks for.
  final Map<int, double> marks;

  /// Everything the lane shows, for a screen reader.
  final String spoken;

  int get lastDay => marks.keys.reduce(max);
  bool get hasOpenMarks => marks.values.contains(0);

  /// The lanes with anything in them, top to bottom.
  static List<TemperatureLane> of(
    List<LaneDay> days, {
    required bool showPrivate,
  }) {
    TemperatureLane? lane(
      String name,
      String symbol,
      AppTone tone,
      double? Function(LaneDay day) fill,
      String Function(LaneDay day) say,
    ) {
      final marks = <int, double>{};
      final said = <String>[];
      for (final day in days) {
        final value = fill(day);
        if (value == null) continue;
        marks[day.day] = value;
        said.add('day ${day.day}${say(day)}');
      }
      return marks.isEmpty
          ? null
          : TemperatureLane(
              name: name,
              symbol: symbol,
              tone: tone,
              marks: marks,
              spoken: '$name: ${said.join(', ')}',
            );
    }

    return [
      if (showPrivate) ...[
        ?lane(
          'Test',
          'ovulation_test_positive',
          AppTone.teal,
          (d) => d.ovulationTest == null ? null : (d.positiveTest ? 1 : 0),
          (d) => ' ${d.ovulationTest!.toLowerCase()}',
        ),
        ?lane(
          'Mucus',
          'discharge_egg_white',
          AppTone.blue,
          (d) => d.mucus == null ? null : (d.wetMucus ? 1 : 0),
          (d) => ' ${d.mucus!.toLowerCase()}',
        ),
        ?lane(
          'Intimacy',
          'intimacy_partnered',
          AppTone.magenta,
          (d) => d.intimacy ? 1 : null,
          (_) => '',
        ),
      ],
      ?lane(
        'Flow',
        'flow_medium',
        AppTone.rose,
        (d) => switch (d.flow) {
          null || FlowIntensity.none => null,
          FlowIntensity.spotting || FlowIntensity.light => 0.4,
          FlowIntensity.medium => 0.7,
          FlowIntensity.heavy || FlowIntensity.veryHeavy => 1,
        },
        (d) => ' ${d.flow!.label.toLowerCase()}',
      ),
    ];
  }
}

class TemperatureLaneRow extends StatelessWidget {
  const TemperatureLaneRow({super.key, required this.lane, required this.days});

  final TemperatureLane lane;

  /// The first and last day of the chart above.
  final (int, int) days;

  @override
  Widget build(BuildContext context) {
    final roles = lane.tone.of(context);
    return Semantics(
      container: true,
      label: lane.spoken,
      excludeSemantics: true,
      child: Container(
        height: 36,
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: context.lineColor)),
        ),
        child: Row(
          children: [
            SizedBox(
              width: TemperatureChart.axisOf(context),
              child: Row(
                children: [
                  AppSymbol(lane.symbol, size: 28),
                  const SizedBox(width: 6),
                  Text(
                    lane.name,
                    textScaler: TemperatureChart.laneText(context),
                    maxLines: 1,
                    style: AppTextStyles.body(
                      fontSize: 12,
                      height: 1.2,
                      fontWeight: FontWeight.w600,
                    ).copyWith(color: context.mutedColor),
                  ),
                ],
              ),
            ),
            Expanded(
              child: CustomPaint(
                size: Size.infinite,
                painter: _LanePainter(
                  marks: lane.marks,
                  days: days,
                  color: roles.solid,
                  edge: roles.border,
                  card: context.cardColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LanePainter extends CustomPainter {
  const _LanePainter({
    required this.marks,
    required this.days,
    required this.color,
    required this.edge,
    required this.card,
  });

  final Map<int, double> marks;
  final (int, int) days;
  final Color color;
  final Color edge;
  final Color card;

  @override
  void paint(Canvas canvas, Size size) {
    final (first, last) = days;
    // The chart puts its first day on the axis and its last on the far edge.
    final from = first - (first == last ? 0.5 : 0);
    final span = first == last ? 1.0 : (last - first).toDouble();
    final r = (size.width / span * 0.42).clamp(3.2, 6.0);
    for (final MapEntry(key: day, value: fill) in marks.entries) {
      final center = Offset(size.width * (day - from) / span, size.height / 2);
      canvas.drawCircle(
        center,
        r - 0.7,
        Paint()..color = Color.lerp(card, color, fill)!,
      );
      canvas.drawCircle(
        center,
        r - 0.7,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.4
          ..color = edge,
      );
    }
  }

  @override
  bool shouldRepaint(_LanePainter old) =>
      old.marks != marks || old.days != days || old.color != color;
}

enum LegendMark { line, dash, dot, square, hollowDot, hollowSquare }

/// Names every series. A chart that can only be read by matching hues is not
/// readable by everyone.
class ChartLegend extends StatelessWidget {
  const ChartLegend({super.key, required this.items});

  final List<({LegendMark mark, Color color, String label})> items;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    // A Row nested in a Wrap is handed unbounded width, so at 200% text scale
    // a label like "At or above coverline" would run off the card instead of
    // wrapping. Each item is bounded to the card width and its label made
    // flexible, so long labels wrap in place and short ones still pack
    // several to a line.
    return LayoutBuilder(
      builder: (context, constraints) => Wrap(
        spacing: AppSpacing.md,
        runSpacing: AppSpacing.sm,
        children: [
          for (final item in items)
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: constraints.maxWidth),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ExcludeSemantics(
                    child: _LegendMarker(mark: item.mark, color: item.color),
                  ),
                  const SizedBox(width: AppSpacing.xs + 2),
                  Flexible(
                    child: Text(
                      item.label,
                      style: text.labelSmall?.copyWith(
                        color: context.mutedColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _LegendMarker extends StatelessWidget {
  const _LegendMarker({required this.mark, required this.color});

  final LegendMark mark;
  final Color color;

  @override
  Widget build(BuildContext context) {
    switch (mark) {
      case LegendMark.line:
        return _bar(14, 3, AppRadii.connected);
      case LegendMark.dash:
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _bar(6, 2, AppRadii.connected),
            const SizedBox(width: 3),
            _bar(6, 2, AppRadii.connected),
          ],
        );
      case LegendMark.dot:
        return _bar(9, 9, AppRadii.pill);
      case LegendMark.square:
        return _bar(9, 9, 2);
      case LegendMark.hollowDot:
      case LegendMark.hollowSquare:
        return Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(
            border: Border.all(color: color, width: 2),
            borderRadius: BorderRadius.circular(
              mark == LegendMark.hollowDot ? AppRadii.pill : 2,
            ),
          ),
        );
    }
  }

  Widget _bar(double width, double height, double radius) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(radius),
    ),
  );
}
