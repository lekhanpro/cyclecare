import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/today_provider.dart';
import '../../tracking/application/cycle_tracker_controller.dart';
import '../../tracking/domain/cycle_report.dart';
import '../domain/period_care_report.dart';
import 'pain_map_controller.dart';
import 'period_products_controller.dart';

/// What period care adds to the report for these dates.
final periodCareSectionsProvider =
    FutureProvider.family<
      List<ReportSection>,
      ({DateTime start, DateTime end})
    >(
      (ref, dates) async => periodCareSections(
        start: dates.start,
        end: dates.end,
        today: ref.watch(todayProvider),
        periods: (await ref.watch(
          cycleTrackerControllerProvider.future,
        )).periods,
        wears: (await ref.watch(periodProductsProvider.future)).wears,
        painDays: await ref.watch(painMapProvider.future),
      ),
    );

/// The same sections for the plain text report.
String sectionsAsText(List<ReportSection> sections) {
  final out = StringBuffer();
  for (final section in sections) {
    out.write('\n\n${section.title.toUpperCase()}\n');
    for (final block in section.blocks) {
      switch (block) {
        case ReportLines(:final lines):
          out.write('${lines.where((l) => l.isNotEmpty).join('\n')}\n');
        case ReportTable(:final headers, :final rows):
          for (final row in rows) {
            out.write(
              '${[for (final (i, cell) in row.indexed)
                if (cell.isNotEmpty) '${headers[i]}: $cell'].join(', ')}\n',
            );
          }
        default:
          break;
      }
    }
  }
  return out.toString().trimRight();
}
