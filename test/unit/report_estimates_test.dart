import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/tracking/domain/cycle_health_report.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/cycle_prediction_service.dart';
import 'package:cyclecare/features/tracking/domain/cycle_report.dart';
import 'package:flutter_test/flutter_test.dart';

// Sweep after review 3.1: the appointment report gave a date when none can be
// estimated, and a new date for a late period.
void main() {
  final today = DateTime(2026, 10, 3);

  ({List<CycleEvent> periods, CyclePrediction prediction}) at(int cycleDay) {
    final last = addCalendarDays(today, 1 - cycleDay);
    final periods = [
      for (var i = 0; i <= 6; i++)
        CycleEvent(
          id: 'p$i',
          startDate: addCalendarDays(last, -28 * i),
          endDate: addCalendarDays(last, -28 * i + 4),
        ),
    ];
    return (
      periods: periods,
      prediction: const CyclePredictionService().buildPrediction(
        periods: periods,
        preferences: const CyclePreferences(),
        referenceDate: today,
      )!,
    );
  }

  final options = HealthReportOptions(
    start: addCalendarDays(today, -200),
    end: today,
    includeEstimates: true,
  );

  String pdfWords(int cycleDay) {
    final h = at(cycleDay);
    final report = buildCycleReport(
      periods: h.periods,
      logs: const [],
      options: options,
      today: today,
      prediction: h.prediction,
    );
    return [
      for (final section in report.sections)
        if (section.title == 'Estimate')
          for (final block in section.blocks)
            if (block is ReportLines) ...block.lines,
    ].join(' ');
  }

  String textWords(int cycleDay) {
    final h = at(cycleDay);
    final text = buildCycleHealthReport(
      periods: h.periods,
      logs: const [],
      options: options,
      prediction: h.prediction,
    );
    return text.substring(text.indexOf('ESTIMATES'));
  }

  test('an ordinary day gives the estimated range', () {
    expect(pdfWords(10), contains('Next period, estimated'));
    expect(textWords(10), contains('Next period estimate'));
  });

  test('late: said to be late, no new date', () {
    expect(pdfWords(36), contains('later than estimated'));
    expect(pdfWords(36), isNot(contains('Next period, estimated')));
    expect(textWords(36), contains('later than estimated'));
  });

  test('timing unknown: no date', () {
    expect(pdfWords(61), contains('No date can be estimated'));
    expect(textWords(61), contains('No date can be estimated'));
    expect(textWords(61), isNot(contains('Next period estimate')));
  });
}
