import 'package:cyclecare/features/settings/application/csv_export.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/period_csv_import.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final today = DateTime(2026, 9, 20);
  PeriodCsvResult parse(String csv, {DateOrder? order}) =>
      parsePeriodCsv(csv, today: today, order: order);

  test('CycleCare exports read back exactly', () {
    final periods = [
      CycleEvent(
        id: 'a',
        startDate: DateTime(2026, 7, 1),
        endDate: DateTime(2026, 7, 5),
        notes: 'line one\nline, "two"',
      ),
      CycleEvent(id: 'b', startDate: DateTime(2026, 7, 29)),
    ];
    final csv = buildCsv(
      [
        DailyLog(date: DateTime(2026, 7, 2), flow: FlowIntensity.heavy),
        DailyLog(date: DateTime(2026, 7, 14), notes: '=formula, text'),
      ],
      periods,
      const CsvExportOptions(includeNotes: true, includePrivate: true),
    );
    final result = parse('﻿$csv');
    expect(result.error, isNull);
    expect(result.skipped, isEmpty);
    expect(result.periods.map((p) => (p.start, p.end)), [
      (DateTime(2026, 7, 1), DateTime(2026, 7, 5)),
      (DateTime(2026, 7, 29), null),
    ]);
  });

  test('start and end columns in other separators and formats', () {
    final result = parse(
      'Period Start;Period End;Note\n'
      '2026-01-05;2026-01-09;x\n'
      '"3 Feb 2026";"Feb 7, 2026";\n',
    );
    expect(result.periods.map((p) => p.days), [5, 5]);
    expect(result.periods.last.start, DateTime(2026, 2, 3));
  });

  test('one row a day becomes periods; spotting and gaps are handled', () {
    final result = parse(
      'date,flow\n'
      '2026-03-01,spotting\n'
      '2026-03-02,light\n'
      '2026-03-03,heavy\n'
      '2026-03-05,light\n'
      '2026-03-10,none\n'
      '2026-03-30,medium\n',
    );
    expect(result.periods.map((p) => (p.start, p.end)), [
      (DateTime(2026, 3, 2), DateTime(2026, 3, 5)),
      (DateTime(2026, 3, 30), DateTime(2026, 3, 30)),
    ]);
  });

  test('ambiguous dates ask; a day over 12 settles it', () {
    const ambiguous = 'start date\n03/04/2026\n05/06/2026\n';
    expect(parse(ambiguous).needsDateOrder, isTrue);
    expect(
      parse(ambiguous, order: DateOrder.monthFirst).periods.first.start,
      DateTime(2026, 3, 4),
    );
    expect(
      parse('start date\n03/04/2026\n25/04/2026\n').periods.first.start,
      DateTime(2026, 4, 3),
    );
  });

  test('bad rows are skipped with a reason, good ones kept', () {
    final result = parse(
      'start,end\n'
      '2026-02-31,\n'
      '2027-01-01,\n'
      '2026-05-01,2026-04-01\n'
      ',2026-04-01\n'
      '2026-06-01,2026-06-04\n'
      '2026-06-01,\n',
    );
    expect(result.periods.map((p) => (p.start, p.end)), [
      (DateTime(2026, 5, 1), null),
      (DateTime(2026, 6, 1), DateTime(2026, 6, 4)),
    ]);
    expect(result.skipped.map((s) => (s.line, s.reason)), [
      (2, 'Unreadable date'),
      (3, 'In the future'),
      (4, 'End date does not fit, start kept'),
      (5, 'No date'),
    ]);
  });

  test('files without period columns or content say so', () {
    expect(parse('').error, 'This file is empty.');
    expect(parse('name,age\na,3').error, contains('No period columns'));
    expect(parse('start\n').error, contains('No periods found'));
  });

  test('recorded periods win over imported ones that overlap', () {
    final plan = ImportPlan(
      [
        ImportedPeriod(DateTime(2026, 7, 2), DateTime(2026, 7, 6)),
        ImportedPeriod(DateTime(2026, 6, 3), DateTime(2026, 6, 7)),
      ],
      [CycleEvent(id: 'a', startDate: DateTime(2026, 7, 1))],
    );
    expect(plan.alreadyRecorded, hasLength(1));
    expect(plan.toAdd.single.start, DateTime(2026, 6, 3));
  });
}
