import 'package:flutter/material.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../health/presentation/health_widgets.dart';
import '../../health/presentation/pain_tab.dart';
import '../../period_care/presentation/body_figure.dart';
import '../domain/cycle_report.dart';

/// The report on screen. Draws the same [CycleReport] the PDF is made from.
class CycleReportPreview extends StatelessWidget {
  const CycleReportPreview({super.key, required this.report});
  final CycleReport report;

  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${reportDay(report.start)} to ${reportDay(report.end)}',
          style: healthBody(context).copyWith(fontWeight: FontWeight.w700),
        ),
        if (report.name != null)
          Text('Name: ${report.name}', style: healthBody(context)),
        Text(CycleReport.disclaimer, style: healthNote(context)),
        for (final section in report.sections) ...[
          const SizedBox(height: AppSpacing.xl),
          HealthHeading(section.title),
          for (final block in section.blocks)
            switch (block) {
              ReportLines(:final lines) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final line in lines)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                      child: Text(line, style: healthBody(context)),
                    ),
                ],
              ),
              ReportTable() => _Rows(table: block),
              ReportBleedingStrip() => _Strip(strip: block),
              ReportPainChart(:final days) => PainByCycleDayChart(days: days),
              ReportBodyMap(:final levels) => BodyPair(levels: levels),
            },
        ],
      ],
    ),
  );
}

/// A table as stacked rows: columns do not fit a phone at large text.
class _Rows extends StatelessWidget {
  const _Rows({required this.table});
  final ReportTable table;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final row in table.rows)
        MergeSemantics(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: context.lineColor)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(row.first, style: healthBody(context)),
                Text(
                  [
                    for (var i = 1; i < row.length; i++)
                      if (row[i].isNotEmpty)
                        table.headers[i].isEmpty
                            ? row[i]
                            : '${table.headers[i]}: ${row[i]}',
                  ].join(' · '),
                  style: healthNote(context),
                ),
              ],
            ),
          ),
        ),
    ],
  );
}

class _Strip extends StatelessWidget {
  const _Strip({required this.strip});
  final ReportBleedingStrip strip;

  @override
  Widget build(BuildContext context) {
    // Fixed cells in a sideways scroll: the grid is a picture, and its words
    // are in the table above and the label below.
    const cell = 18.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: MediaQuery.withNoTextScaling(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final row in strip.rows)
                  Semantics(
                    label:
                        'Cycle from ${reportDay(row.start)}: bleeding on '
                        '${row.days.where((d) => d.strength > 0).length} days',
                    excludeSemantics: true,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 84,
                            child: Text(
                              reportDay(row.start),
                              style: healthNote(context),
                            ),
                          ),
                          for (final mark in row.days)
                            Container(
                              width: cell,
                              height: cell,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: Color.alphaBlend(
                                  context.accent.fill.withValues(
                                    alpha: mark.strength,
                                  ),
                                  context.cardColor,
                                ),
                                border: Border.all(
                                  color: context.lineColor,
                                  width: 0.5,
                                ),
                              ),
                              child: Text(
                                mark.letter,
                                style: AppTextStyles.body(fontSize: 11)
                                    .copyWith(
                                      color: mark.strength > 0.5
                                          ? context.accent.onFill
                                          : context.inkColor,
                                    ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(ReportBleedingStrip.legend, style: healthNote(context)),
      ],
    );
  }
}
