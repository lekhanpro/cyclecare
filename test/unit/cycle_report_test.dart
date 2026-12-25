import 'dart:io';
import 'dart:typed_data';

import 'package:cyclecare/features/health/domain/pain_entry.dart';
import 'package:cyclecare/features/health/domain/premenstrual_checkin.dart';
import 'package:cyclecare/features/tracking/application/cycle_report_pdf.dart';
import 'package:cyclecare/features/tracking/domain/cycle_health_report.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/cycle_report.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final today = DateTime(2026, 9, 20);
  final periods = [
    for (final (i, start) in [
      DateTime(2026, 7, 1),
      DateTime(2026, 7, 29),
      DateTime(2026, 8, 28),
    ].indexed)
      CycleEvent(
        id: '$i',
        startDate: start,
        endDate: DateTime(start.year, start.month, start.day + 4),
        notes: 'PRIVATE-period-note',
      ),
  ];
  final logs = [
    DailyLog(
      date: DateTime(2026, 7, 1),
      flow: FlowIntensity.veryHeavy,
      changeRate: 'Every 1 to 2 hours',
      largeClots: true,
      painLevel: 8,
      symptoms: const ['Cramps', 'PRIVATE-tag'],
      moods: const ['PRIVATE-mood'],
      notes: 'PRIVATE-day-note',
      painContexts: const ['During or after sex'],
      medicineTaken: true,
      medicineName: 'PRIVATE-medicine',
      medicineDose: 'PRIVATE-dose',
      pregnancyTest: 'Positive',
      ovulationTest: 'Unclear',
      testNote: 'PRIVATE-test-note',
      temperatureCelsius: 36.71,
      intimacy: 'Partnered',
      protection: 'Condom',
      libido: 'More-libido',
      weightKg: 61.5,
    ),
    DailyLog(date: DateTime(2026, 7, 2), painLevel: 0),
    DailyLog(date: DateTime(2026, 8, 29), symptoms: const ['Bloating']),
  ];
  final diary = [
    PainEntry(
      id: 'p',
      date: DateTime(2026, 7, 1, 9),
      severity: 6,
      contexts: const ['When peeing'],
      notes: 'PRIVATE-pain-note',
      relief: const [ReliefUse(remedy: 'Heat', before: 6, after: 3)],
    ),
  ];
  HealthReportOptions options({bool everything = false}) => HealthReportOptions(
    start: DateTime(2026, 6, 21),
    end: today,
    symptoms: const {'Cramps'},
    includeMedication: everything,
    includeTests: everything,
    includeMoods: everything,
    includeNotes: everything,
    includePainContext: everything,
    includePremenstrual: everything,
    includeEstimates: everything,
    name: everything ? 'PRIVATE-name' : null,
  );
  CycleReport report({bool everything = false}) => buildCycleReport(
    periods: periods,
    logs: logs,
    painEntries: diary,
    checkIns: [
      CheckIn(DateTime(2026, 7, 28), const {CheckInItem.low: 4}),
    ],
    options: options(everything: everything),
    today: today,
  );

  /// Never in any report: there is no switch for these.
  const never = ['Partnered', 'Condom', 'More-libido', '61.5'];
  const onlyWhenChosen = [
    'PRIVATE',
    'sex',
    'peeing',
    'Positive',
    'Unclear',
    '36.71',
    'Week before',
    'Estimate',
  ];

  test(
    'private fields stay out unless chosen, in the PDF data and the text',
    () {
      final text = buildCycleHealthReport(
        periods: periods,
        logs: logs,
        painEntries: diary,
        options: options(),
        referenceDate: today,
      );
      for (final output in [report().allText, text]) {
        for (final word in [...onlyWhenChosen, ...never]) {
          expect(output, isNot(contains(word)), reason: word);
        }
      }
    },
  );

  test('chosen sections appear, and unasked-for ones still do not', () {
    final all = report(everything: true).allText;
    for (final word in [
      'PRIVATE-name',
      'PRIVATE-medicine',
      'PRIVATE-dose',
      'PRIVATE-day-note',
      'PRIVATE-pain-note',
      'PRIVATE-period-note',
      'PRIVATE-mood',
      'PRIVATE-test-note',
      'During or after sex',
      'When peeing',
      'Positive',
    ]) {
      expect(all, contains(word));
    }
    for (final word in [...never, 'PRIVATE-tag']) {
      expect(all, isNot(contains(word)), reason: word);
    }
    // One day either side of a period is not enough to compare.
    expect(all, contains('Not enough daily check-ins'));
  });

  test('counts state what they are out of', () {
    final text = report().allText;
    expect(text, contains('3 periods recorded.'));
    expect(text, contains('Cycle length: 28 to 30 days (2 cycles).'));
    expect(text, contains('Bleeding: 5 days per period.'));
    expect(text, contains('Something was logged on 3 of 92 days.'));
    // The log says 8 and the diary 6 on one day: one pain day, level 8.
    expect(text, contains('Pain on 1 of 2 days with a level.'));
    expect(text, contains('Highest 8 of 10.'));
    expect(text, contains('Heat: lower pain after 1 of 1 use.'));
    expect(text, contains('1 of 2')); // Cramps, of days with symptoms
  });

  test('the strip separates no bleeding, not logged and unknown levels', () {
    final strip = report().sections
        .expand((s) => s.blocks)
        .whereType<ReportBleedingStrip>()
        .single;
    expect(strip.rows, hasLength(3));
    final first = strip.rows.first.days;
    expect(first, hasLength(28));
    expect(first[0], BleedMark.veryHeavy);
    expect(first[1], BleedMark.period);
    expect(first[5], BleedMark.notLogged);
    // The current cycle stops today instead of drawing days to come.
    expect(strip.rows.last.days, hasLength(24));
  });

  test(
    'a PDF is made from bundled fonts, with long notes and other scripts',
    () async {
      ByteData font(String name) =>
          ByteData.sublistView(File('assets/fonts/$name').readAsBytesSync());
      final long = buildCycleReport(
        periods: periods,
        logs: [
          ...logs,
          DailyLog(
            date: DateTime(2026, 9, 1),
            notes: 'नमस्ते ${'word ' * 780}',
          ),
          for (var i = 1; i < 60; i++)
            DailyLog(
              date: DateTime(2026, 7, 2 + i),
              medicineName: 'Iron',
              medicineTaken: true,
            ),
        ],
        painEntries: diary,
        options: options(everything: true),
        today: today,
      );
      final bytes = await buildCycleReportPdf(
        long,
        regular: font('DMSans-Regular.ttf'),
        bold: font('DMSans-Bold.ttf'),
      );
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
      expect(bytes.length, greaterThan(5000));
      final out = Platform.environment['CYCLE_REPORT_OUT'];
      if (out != null) File(out).writeAsBytesSync(bytes);
    },
  );
}
