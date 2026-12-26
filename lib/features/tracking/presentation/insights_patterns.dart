import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/units.dart';
import '../../../widgets/widgets.dart';
import '../domain/cycle_analytics.dart';
import '../domain/insights_extras.dart';
import '../domain/insights_summary.dart';
import 'insights_charts.dart';
import 'insights_section.dart';
import 'temperature_chart.dart';

String _dayRange(int from, int to) =>
    from == to ? 'day $from' : 'days $from to $to';

String _when(TimingRow row) => row.peakCycles >= minCyclesForInsight
    ? 'Most often on ${_dayRange(row.peakFrom, row.peakTo)}, in '
          '${row.peakCycles} of ${row.peakLogged} cycles'
    : 'In ${countOf(row.cycles, 'cycle')} so far';

/// What came when, in words. Each symptom has a [SymptomStrip] of its own
/// after it, so a long list is only built as it is reached.
class SymptomTimingSection extends StatelessWidget {
  const SymptomTimingSection({
    super.key,
    required this.rows,
    required this.summary,
  });

  final List<TimingRow> rows;
  final InsightsSummary summary;

  @override
  Widget build(BuildContext context) {
    final before = [
      for (final row in [...summary.symptoms, ...summary.moodsBefore])
        if (row.repeatsBefore) row,
    ];
    final steady = [
      for (final row in rows)
        if (row.repeatsAtPeak) row,
    ];
    final steadiest = steady.isEmpty
        ? null
        : steady.reduce((a, b) => b.peakCycles > a.peakCycles ? b : a);
    return InsightSection(
      title: 'Symptoms by cycle day',
      answer: switch (steadiest) {
        final row? =>
          '${row.label} came most often on '
              '${_dayRange(row.peakFrom, row.peakTo)}.',
        null when summary.completed < minCyclesForInsight =>
          'Too few cycles to see a pattern yet.',
        null => 'Nothing keeps to the same cycle days so far.',
      },
      note:
          'Taller bars mean more cycles, and the rose line is your usual '
          'period. A cycle counts only where you logged those days.',
      children: [
        if (before.isNotEmpty) ...[
          Text(
            'What repeats before a period',
            style: insightBody(context).copyWith(fontWeight: FontWeight.w700),
          ),
          for (final row in before)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.md),
              child: MergeSemantics(
                child: Row(
                  children: [
                    WordSymbol(row.label, size: 40),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            row.label,
                            style: insightBody(
                              context,
                            ).copyWith(fontWeight: FontWeight.w600),
                          ),
                          Text(
                            '${row.beforeCycles} of ${row.beforeLogged} cycles, '
                            'usually from '
                            '${countOf(row.beforeUsually!, 'day')} before',
                            style: insightNote(context),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ],
    );
  }
}

/// One symptom, a bar for each cycle day. A tap gives every day in words.
class SymptomStrip extends StatelessWidget {
  const SymptomStrip({
    super.key,
    required this.row,
    required this.most,
    required this.periodDays,
  });

  final TimingRow row;

  /// The tallest bar of any symptom, so they can be compared.
  final int most;

  /// Days underlined as the usual period.
  final int periodDays;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(20);
    final tone = AppTone.violet.of(context);
    return SpringPressable(
      key: ValueKey('insights-symptom-${row.label}'),
      onTap: () => _table(context),
      growth: -4,
      semanticLabel: row.label,
      semanticValue: _when(row),
      semanticHint: 'Tap for every day',
      excludeChildSemantics: true,
      borderRadius: radius,
      child: DecoratedBox(
        decoration: GlassDecoration.of(
          context,
          material: GlassMaterial.thick,
          borderRadius: radius,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  WordSymbol(row.label, size: 40),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          row.label,
                          style: insightBody(
                            context,
                          ).copyWith(fontWeight: FontWeight.w600),
                        ),
                        Text(_when(row), style: insightNote(context)),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              DayStrip(
                values: [
                  for (final count in row.byDay) count == 0 ? null : count,
                ],
                max: most,
                periodDays: periodDays,
                color: tone.solid,
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _table(BuildContext context) => showAppSheet<void>(
    context: context,
    title: row.label,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Logged on ${countOf(row.days, 'day')} in '
          '${countOf(row.cycles, 'cycle')}.',
          style: insightBody(context),
        ),
        const SizedBox(height: AppSpacing.md),
        for (final (i, count) in row.byDay.indexed)
          if (count > 0)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Text(
                'Day ${i + 1}: ${countOf(count, 'cycle')}',
                style: insightBody(context),
              ),
            ),
      ],
    ),
  );
}

/// Sleep, energy and mood during periods, before them, and in between.
class PartsSection extends StatelessWidget {
  const PartsSection({super.key, required this.summary});
  final InsightsSummary summary;

  static bool _enough(
    InsightsSummary summary,
    int Function(PartSummary part) days,
  ) =>
      summary.parts.values
          .where((part) => days(part) >= kMinDaysPerPart)
          .length >=
      2;

  static bool hasEnough(InsightsSummary summary) =>
      summary.completed >= 2 &&
      (_enough(summary, (p) => p.sleepDays) ||
          _enough(summary, (p) => p.energyDays) ||
          _enough(summary, (p) => p.moodDays));

  String _answer() {
    final sleep = [
      for (final MapEntry(key: part, value: s) in summary.parts.entries)
        if (s.sleepDays >= kMinDaysPerPart) (part, s.sleep!),
    ];
    if (sleep.length >= 2) {
      sleep.sort((a, b) => a.$2.compareTo(b.$2));
      final gap = sleep.last.$2 - sleep.first.$2;
      if (gap >= 0.5) {
        return 'You slept least ${_when(sleep.first.$1)}: '
            '${sleep.first.$2.toStringAsFixed(1)} hours a night.';
      }
      return 'Your sleep stayed much the same all cycle.';
    }
    return 'How you logged feeling, by part of your cycle.';
  }

  static String _when(CyclePart part) => switch (part) {
    CyclePart.period => 'during your period',
    CyclePart.between => 'between periods',
    CyclePart.weekBefore => 'in the week before your period',
  };

  @override
  Widget build(BuildContext context) {
    final accent = context.accent.fill;
    final steps = [
      for (final alpha in const [0.35, 0.65, 1.0])
        Color.alphaBlend(accent.withValues(alpha: alpha), context.cardColor),
    ];
    const answers = ['Low', 'Steady', 'High'];
    Widget metric(
      String symbol,
      String title,
      int Function(PartSummary part) days,
      String Function(PartSummary part) value,
      Widget? Function(PartSummary part) bar,
    ) => _enough(summary, days)
        ? _Metric(
            symbol: symbol,
            title: title,
            rows: [
              for (final MapEntry(key: part, value: s) in summary.parts.entries)
                (
                  part.label,
                  days(s) < kMinDaysPerPart
                      ? 'Only ${countOf(days(s), 'day')}'
                      : value(s),
                  countOf(days(s), 'day'),
                  days(s) < kMinDaysPerPart ? null : bar(s),
                ),
            ],
          )
        : const SizedBox.shrink();

    return InsightSection(
      title: 'Across your cycle',
      answer: _answer(),
      note:
          'From finished cycles in your last $kRecentCycles. '
          '“Week before” is the $kWeekBefore days before the next period.',
      children: [
        metric(
          'sleep',
          'Sleep a night',
          (p) => p.sleepDays,
          (p) => '${p.sleep!.toStringAsFixed(1)} h',
          (p) => LengthBar(fraction: p.sleep! / 10, color: accent),
        ),
        metric(
          'energy_high',
          'Energy',
          (p) => p.energyDays,
          (p) {
            final top = answers.reduce(
              (a, b) => (p.energy[b] ?? 0) > (p.energy[a] ?? 0) ? b : a,
            );
            return '$top on ${p.energy[top]}';
          },
          (p) => ShareBar(
            parts: [for (final answer in answers) p.energy[answer] ?? 0],
            colors: steps,
          ),
        ),
        if (_enough(summary, (p) => p.energyDays))
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: Wrap(
              spacing: AppSpacing.md,
              children: [
                for (final (i, answer) in answers.indexed)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: steps[i],
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(answer, style: insightNote(context)),
                    ],
                  ),
              ],
            ),
          ),
        if (_enough(summary, (p) => p.moodDays)) ...[
          const _MetricTitle(symbol: 'mood', title: 'Moods logged most'),
          for (final MapEntry(key: part, value: s) in summary.parts.entries)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    s.moodDays < kMinDaysPerPart
                        ? '${part.label}, only ${countOf(s.moodDays, 'day')}'
                        : '${part.label}, ${countOf(s.moodDays, 'day')}',
                    style: insightNote(context),
                  ),
                  if (s.moodDays >= kMinDaysPerPart) ...[
                    const SizedBox(height: 6),
                    RecordedCounts(counts: s.moods),
                  ],
                ],
              ),
            ),
        ],
      ],
    );
  }
}

class _MetricTitle extends StatelessWidget {
  const _MetricTitle({required this.symbol, required this.title});
  final String symbol;
  final String title;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      AppSymbol(symbol, size: 30),
      const SizedBox(width: AppSpacing.sm),
      Expanded(
        child: Text(
          title,
          style: insightBody(context).copyWith(fontWeight: FontWeight.w600),
        ),
      ),
    ],
  );
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.symbol,
    required this.title,
    required this.rows,
  });
  final String symbol;
  final String title;
  final List<(String part, String value, String days, Widget? bar)> rows;

  static Widget _value(
    BuildContext context,
    String value,
    String days,
    TextAlign align,
  ) => Text.rich(
    TextSpan(
      text: value,
      style: AppTextStyles.body(
        fontSize: 14,
        height: 1.35,
        fontWeight: FontWeight.w700,
      ).copyWith(color: context.inkColor),
      children: [
        // An average has days behind it; a count is out of them.
        if (!value.startsWith('Only'))
          TextSpan(
            text: value.endsWith(' h') ? ', $days' : ' of $days',
            style: insightNote(context).copyWith(fontWeight: FontWeight.w400),
          ),
      ],
    ),
    textAlign: align,
  );

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.textScalerOf(context).scale(10) <= 13;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _MetricTitle(symbol: symbol, title: title),
          for (final (part, value, days, bar) in rows)
            MergeSemantics(
              child: Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (wide)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(part, style: insightNote(context)),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: _value(context, value, days, TextAlign.end),
                          ),
                        ],
                      )
                    else ...[
                      Text(part, style: insightNote(context)),
                      _value(context, value, days, TextAlign.start),
                    ],
                    if (bar != null) ...[const SizedBox(height: 3), bar],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Basal temperature for one cycle at a time. Missing days stay gaps.
class TemperatureSection extends StatefulWidget {
  const TemperatureSection({
    super.key,
    required this.cycles,
    required this.unit,
    required this.coverLine,
    this.lanes = const {},
    this.showPrivate = true,
  });

  /// Newest first.
  final List<(DateTime, TemperatureAnalysis)> cycles;

  /// What else was logged in each cycle, by its start.
  final Map<DateTime, List<LaneDay>> lanes;

  /// Tests, mucus and intimacy are private sections of the log. Where those are
  /// hidden, only bleeding is under the chart.
  final bool showPrivate;
  final TemperatureUnit unit;
  final bool coverLine;

  @override
  State<TemperatureSection> createState() => _TemperatureSectionState();
}

class _TemperatureSectionState extends State<TemperatureSection> {
  int _index = 0;

  /// Most days in a row with a reading in usual conditions. A missed day
  /// hides a rise as easily as it hides the lack of one.
  static int _longestRun(List<TemperaturePoint> points) {
    var longest = 0;
    var run = 0;
    int? last;
    for (final point in points) {
      if (point.context.isEmpty ||
          point.context.any((c) => c != 'Usual conditions')) {
        continue;
      }
      run = last != null && point.cycleDay - last == 1 ? run + 1 : 1;
      last = point.cycleDay;
      longest = math.max(longest, run);
    }
    return longest;
  }

  @override
  Widget build(BuildContext context) {
    final index = math.min(_index, widget.cycles.length - 1);
    final (start, full) = widget.cycles[index];
    final analysis = widget.coverLine
        ? full
        : TemperatureAnalysis(points: full.points);
    final unit = widget.unit;
    final points = analysis.points;
    final values = [for (final point in points) point.celsius];
    final low = values.reduce(math.min);
    final high = values.reduce(math.max);
    final shift = analysis.thermalShiftDay;
    final coverline = analysis.coverline;
    final phases = PhaseColors.of(context);
    final disturbed = points.any(
      (p) => p.context.any((c) => c != 'Usual conditions'),
    );
    final unknown = points.any((p) => p.context.isEmpty);
    final lanes = TemperatureLane.of(
      widget.lanes[start] ?? const [],
      showPrivate: widget.showPrivate,
    );
    // One axis for the chart and the lanes, from the first day of the cycle if
    // anything under the chart needs it.
    final days = (
      math.min(
        points.first.cycleDay,
        lanes.isEmpty ? points.first.cycleDay : 1,
      ),
      [
        points.last.cycleDay,
        for (final lane in lanes) lane.lastDay,
      ].reduce(math.max),
    );
    final name = 'Cycle from ${DateFormat('d MMM y').format(start)}';
    final answer = shift != null
        ? 'Readings stayed higher from day $shift.'
        : !widget.coverLine
        ? '${countOf(points.length, 'reading')}, from '
              '${unit.show(low)} to ${unit.show(high)}.'
        : _longestRun(points) >= 9
        ? 'No lasting rise in this cycle.'
        : analysis.hasEnoughData
        ? 'Not enough days in a row to look for a rise.'
        : '${points.length} of 9 readings needed to look for a rise.';
    return InsightSection(
      title: 'Basal temperature',
      answer: answer,
      note: widget.coverLine
          ? 'A rise is three higher readings right after six lower ones, on nine '
                'days in a row in usual conditions. It does not confirm ovulation.'
          : null,
      children: [
        if (widget.cycles.length > 1)
          Row(
            children: [
              GlassIconButton(
                icon: AppIcons.back,
                semanticLabel: 'Earlier cycle',
                size: AppLayout.minTouchTarget,
                iconSize: 16,
                onTap: index + 1 < widget.cycles.length
                    ? () => setState(() => _index = index + 1)
                    : null,
              ),
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    name,
                    textAlign: TextAlign.center,
                    style: insightNote(context),
                  ),
                ),
              ),
              GlassIconButton(
                icon: AppIcons.forward,
                semanticLabel: 'Later cycle',
                size: AppLayout.minTouchTarget,
                iconSize: 16,
                onTap: index > 0
                    ? () => setState(() => _index = index - 1)
                    : null,
              ),
            ],
          ),
        const SizedBox(height: AppSpacing.sm),
        Semantics(
          container: true,
          image: true,
          excludeSemantics: true,
          label:
              '$name. ${countOf(points.length, 'reading')} from cycle day '
              '${points.first.cycleDay} to ${points.last.cycleDay}, between '
              '${unit.show(low)} and ${unit.show(high)}.'
              '${coverline == null ? '' : ' Cover line ${unit.show(coverline)}.'}',
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.3,
            child: SizedBox(
              height: 200,
              child: TemperatureChart(
                analysis: analysis,
                unit: unit,
                days: days,
                readingTone: phases.fertile.fill,
                aboveTone: phases.ovulation.fill,
              ),
            ),
          ),
        ),
        for (final lane in lanes) TemperatureLaneRow(lane: lane, days: days),
        if (lanes.any((lane) => lane.hasOpenMarks))
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.sm),
            child: Text(
              'A filled dot is a positive test, or watery or egg-white mucus.',
              style: insightNote(context),
            ),
          ),
        const SizedBox(height: AppSpacing.md),
        ChartLegend(
          items: [
            (
              mark: LegendMark.dot,
              color: phases.fertile.fill,
              label: 'Usual conditions',
            ),
            if (disturbed)
              (
                mark: LegendMark.hollowDot,
                color: context.subtleColor,
                label: 'Disturbed conditions',
              ),
            if (unknown)
              (
                mark: LegendMark.hollowSquare,
                color: context.subtleColor,
                label: 'Conditions not logged',
              ),
            if (coverline != null)
              (
                mark: LegendMark.square,
                color: phases.ovulation.fill,
                label: 'Above the cover line',
              ),
          ],
        ),
      ],
    );
  }
}

/// Pain by cycle day, and what was used against it.
class PainSection extends StatelessWidget {
  const PainSection({super.key, required this.summary});
  final InsightsSummary summary;

  @override
  Widget build(BuildContext context) {
    final pain = summary.pain;
    final byDay = {for (final day in summary.painByDay) day.cycleDay: day};
    final enough = [
      for (final day in summary.painByDay)
        if (day.levels.length >= 2 && day.average > 0) day,
    ];
    final worst = enough.isEmpty
        ? null
        : enough.reduce((a, b) => b.average > a.average ? b : a);
    final rated = [
      for (final use in summary.relief)
        if (use.rated >= minCyclesForInsight) use,
    ];
    return InsightSection(
      title: 'Pain',
      answer: worst == null
          ? 'Pain on ${pain.painDays} of ${pain.assessedDays} days you rated it.'
          : 'Pain was strongest around day ${worst.cycleDay}: '
                '${worst.average.toStringAsFixed(1)} of 10 on average.',
      note:
          '${pain.painDays} of ${pain.assessedDays} rated days had pain. Days '
          'without a rating are left empty, not counted as no pain.',
      children: [
        if (byDay.isNotEmpty)
          Semantics(
            label: 'Average pain by cycle day',
            child: DayStrip(
              values: [
                for (var day = 1; day <= summary.chartDays; day++)
                  byDay[day]?.average,
              ],
              max: 10,
              height: 64,
            ),
          ),
        const SizedBox(height: AppSpacing.md),
        Text(
          'What helped',
          style: insightBody(context).copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: AppSpacing.xs),
        if (rated.isEmpty)
          Text(
            'Rate pain before and after something you try, 3 times or more, '
            'and it shows here.',
            style: insightNote(context),
          )
        else ...[
          for (final use in rated)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: Text('${use.sentence}.', style: insightBody(context)),
            ),
          Text(
            'Pain also eases on its own, so this shows what happened, not '
            'what caused it.',
            style: insightNote(context),
          ),
        ],
        const SizedBox(height: AppSpacing.sm),
        ListRow(
          leading: const AppSymbol('pain_diary', size: 40),
          title: 'Open pain diary',
          showChevron: true,
          showDivider: false,
          onTap: () => context.push(AppRoutes.health),
        ),
      ],
    );
  }
}

/// Weight over the last year, as recorded: dots joined by straight lines.
class WeightSection extends StatelessWidget {
  const WeightSection({super.key, required this.weights, required this.unit});
  final List<(DateTime, double)> weights;
  final WeightUnit unit;

  @override
  Widget build(BuildContext context) {
    final values = [for (final (_, kg) in weights) unit.fromKilograms(kg)];
    final low = values.reduce(math.min);
    final high = values.reduce(math.max);
    final first = weights.first.$1;
    final date = DateFormat('d MMM y');
    // At least four units tall, so half a kilo never looks like a cliff.
    final pad = math.max(0.5, (4 - (high - low)) / 2);
    final color = context.accent.fill;
    return InsightSection(
      title: 'Weight',
      answer: 'Last recorded: ${unit.show(weights.last.$2)}.',
      note:
          '${countOf(weights.length, 'entry', 'entries')} from '
          '${date.format(first)} to ${date.format(weights.last.$1)}, between '
          '${unit.show(unit.toKilograms(low))} and '
          '${unit.show(unit.toKilograms(high))}.',
      children: [
        ExcludeSemantics(
          child: SizedBox(
            height: 120,
            child: LineChart(
              duration: Duration.zero,
              LineChartData(
                minY: low - pad,
                maxY: high + pad,
                borderData: FlBorderData(show: false),
                gridData: const FlGridData(show: false),
                titlesData: const FlTitlesData(show: false),
                lineTouchData: LineTouchData(
                  touchTooltipData: LineTouchTooltipData(
                    fitInsideHorizontally: true,
                    fitInsideVertically: true,
                    getTooltipColor: (_) =>
                        context.isDark ? AppColors.darkCard : AppColors.ink,
                    getTooltipItems: (spots) => [
                      for (final spot in spots)
                        LineTooltipItem(
                          '${unit.show(weights[spot.spotIndex].$2)}\n'
                          '${date.format(weights[spot.spotIndex].$1)}',
                          AppTextStyles.body(
                            fontSize: 13,
                          ).copyWith(color: AppColors.white),
                        ),
                    ],
                  ),
                ),
                lineBarsData: [
                  LineChartBarData(
                    spots: [
                      for (final (i, (day, _)) in weights.indexed)
                        FlSpot(day.difference(first).inHours / 24, values[i]),
                    ],
                    color: color.withValues(alpha: 0.5),
                    barWidth: 2,
                    dotData: FlDotData(
                      getDotPainter: (_, __, ___, ____) => FlDotCirclePainter(
                        radius: 3.5,
                        color: color,
                        strokeWidth: 0,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
