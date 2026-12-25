import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/units.dart';
import '../domain/cycle_analytics.dart';

/// Temperature chart with the fertility-awareness coverline drawn across it.
class TemperatureChart extends StatelessWidget {
  const TemperatureChart({
    super.key,
    required this.analysis,
    required this.unit,
    required this.readingTone,
    required this.aboveTone,
  });

  final TemperatureAnalysis analysis;
  final TemperatureUnit unit;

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

    return LineChart(
      duration: motion(AppDurations.normal),
      curve: AppCurves.out,
      LineChartData(
        minX: points.first.cycleDay.toDouble() - (points.length == 1 ? 0.5 : 0),
        maxX: points.last.cycleDay.toDouble() + (points.length == 1 ? 0.5 : 0),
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
              reservedSize: 40,
              getTitlesWidget: (value, meta) {
                if (value != meta.min && value != meta.max) {
                  return const SizedBox.shrink();
                }
                return Text(value.toStringAsFixed(1), style: tickStyle);
              },
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 26,
              interval: max(
                1.0,
                (points.last.cycleDay - points.first.cycleDay) / 5,
              ).ceilToDouble(),
              getTitlesWidget: (value, _) {
                final day = value.toInt();
                if (value != day.toDouble()) {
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
            tooltipRoundedRadius: AppRadii.compact,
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
