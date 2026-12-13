import 'package:cyclecare/features/settings/application/csv_export.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const privateKeys = [
    'intimacy',
    'protection',
    'libido',
    'pregnancyTest',
    'ovulationTest',
    'testNote',
  ];

  final full = DailyLog(
    date: DateTime(2026, 3, 4),
    flow: FlowIntensity.medium,
    moods: const ['Calm', 'Tired'],
    symptoms: const ['Cramps', 'Bloating'],
    painLevel: 0,
    waterMl: 0,
    temperatureCelsius: 36.55,
    weightKg: 60,
    intimacy: 'SECRET-INTIMACY',
    protection: 'SECRET-PROTECTION',
    libido: 'SECRET-LIBIDO',
    pregnancyTest: 'SECRET-PREGNANCY',
    ovulationTest: 'SECRET-OVULATION',
    testNote: 'SECRET-TESTNOTE',
    medicineTaken: false,
    medicineName: 'Iron',
    notes: 'NOTE-TEXT',
  );
  final periods = [
    CycleEvent(
      id: 'p',
      startDate: DateTime(2026, 3, 2),
      endDate: DateTime(2026, 3, 6),
      symptoms: const ['Cramps'],
      notes: 'PERIOD-NOTE',
      excludeFromPredictions: true,
      predictionExclusionReason: 'Illness',
    ),
  ];

  List<List<String>> rows(String csv) {
    expect(csv.endsWith('\r\n'), isTrue);
    return [
      for (final line in csv.split('\r\n'))
        if (line.isNotEmpty) line.split(','),
    ];
  }

  test('every DailyLog field has a column (drift guard)', () {
    final keys = DailyLog(date: DateTime(2026)).toJson().keys.toSet()
      ..remove('schema')
      ..remove('date');
    expect(csvLogColumns.toSet(), containsAll(keys));
    expect(csvLogColumns.toSet(), hasLength(csvLogColumns.length));
  });

  test('column order is stable and starts with the date', () {
    final columns = csvColumns(
      const CsvExportOptions(includePrivate: true, includeNotes: true),
    );
    expect(columns.first, 'date');
    expect(columns, ['date', ...csvPeriodColumns, ...csvLogColumns]);
  });

  test('private fields are excluded by default, headers and values', () {
    final csv = buildCsv([full], periods, const CsvExportOptions());
    final header = rows(csv).first;
    for (final key in privateKeys) {
      expect(header, isNot(contains(key)));
    }
    expect(csv, isNot(contains('SECRET')));
    expect(csvPrivateKeys, containsAll(privateKeys));
  });

  test('private fields are included only when asked for', () {
    final csv = buildCsv(
      [full],
      periods,
      const CsvExportOptions(includePrivate: true),
    );
    for (final key in privateKeys) {
      expect(rows(csv).first, contains(key));
    }
    expect(csv, contains('SECRET-TESTNOTE'));
  });

  test('notes are optional', () {
    final without = buildCsv([full], periods, const CsvExportOptions());
    expect(without, isNot(contains('NOTE-TEXT')));
    expect(without, isNot(contains('PERIOD-NOTE')));
    final withNotes = buildCsv(
      [full],
      periods,
      const CsvExportOptions(includeNotes: true),
    );
    expect(withNotes, contains('NOTE-TEXT'));
    expect(withNotes, contains('PERIOD-NOTE'));
  });

  test('values: blank is not logged, explicit zero and "no" are written', () {
    final csv = buildCsv([full], periods, const CsvExportOptions());
    final table = rows(csv);
    final header = table.first;
    final logRow = table.firstWhere((r) => r.first == '2026-03-04');
    String cell(String column) => logRow[header.indexOf(column)];
    expect(cell('flow'), 'Medium');
    expect(cell('mood'), 'Calm');
    expect(cell('moods'), 'Calm; Tired');
    expect(cell('painLevel'), '0');
    expect(cell('waterMl'), '0');
    expect(cell('temperatureCelsius'), '36.55');
    expect(cell('weightKg'), '60');
    expect(cell('medicineTaken'), 'no');
    expect(cell('sleepHours'), '');
    expect(cell('inRecordedPeriod'), 'yes');
    expect(cell('periodStart'), '');

    final startRow = table.firstWhere((r) => r.first == '2026-03-02');
    String start(String column) => startRow[header.indexOf(column)];
    expect(start('periodStart'), 'yes');
    expect(start('periodEnd'), '2026-03-06');
    expect(start('periodExcludedFromPredictions'), 'yes');
    expect(start('periodExclusionReason'), 'Illness');
    expect(start('flow'), '', reason: 'no log that day');
  });

  test('rows are oldest first; duplicate logs on a date are all kept', () {
    final a = DailyLog(date: DateTime(2026, 1, 5), energy: 'Low');
    final b = DailyLog(date: DateTime(2026, 1, 5, 20), energy: 'High');
    final c = DailyLog(date: DateTime(2026, 1, 1), energy: 'Medium');
    final table = rows(buildCsv([a, b, c], const [], const CsvExportOptions()));
    expect(
      [for (final row in table.skip(1)) row.first],
      ['2026-01-01', '2026-01-05', '2026-01-05'],
    );
  });

  test('date range is inclusive', () {
    final logs = [
      for (var day = 1; day <= 5; day++)
        DailyLog(date: DateTime(2026, 2, day), painLevel: day),
    ];
    final table = rows(buildCsv(
      logs,
      const [],
      CsvExportOptions(
        start: DateTime(2026, 2, 2),
        end: DateTime(2026, 2, 4, 23, 59),
      ),
    ));
    expect(
      [for (final row in table.skip(1)) row.first],
      ['2026-02-02', '2026-02-03', '2026-02-04'],
    );
  });

  group('escaping', () {
    test('RFC 4180 quoting', () {
      expect(csvCell('plain'), 'plain');
      expect(csvCell(''), '');
      expect(csvCell('a,b'), '"a,b"');
      expect(csvCell('say "hi"'), '"say ""hi"""');
      expect(csvCell('two\nlines'), '"two\nlines"');
      expect(csvCell('cr\rhere'), '"cr\rhere"');
    });

    test('formula injection is neutralised', () {
      expect(csvCell('=SUM(A1)'), "'=SUM(A1)");
      expect(csvCell('+1'), "'+1");
      expect(csvCell('-5'), "'-5");
      expect(csvCell('@cmd'), "'@cmd");
      expect(csvCell('\tx'), "'\tx");
      expect(csvCell('\rx'), '"\'\rx"');
      expect(csvCell('=HYPERLINK("x","y")'), '"\'=HYPERLINK(""x"",""y"")"');
      expect(csvCell('a=b'), 'a=b');
    });

    test('notes with commas, quotes and newlines stay in one cell', () {
      final log = DailyLog(
        date: DateTime(2026, 4, 1),
        notes: 'one, "two"\r\nthree',
        symptoms: const ['=cmd()'],
      );
      final csv = buildCsv(
        [log],
        const [],
        const CsvExportOptions(includeNotes: true),
      );
      expect(csv, contains('"one, ""two""\r\nthree"'));
      expect(csv, contains("'=cmd()"));
      expect(csv, isNot(contains(',=cmd()')));
    });
  });

  test('file name is dated', () {
    expect(csvFileName(DateTime(2026, 12, 6, 9)), 'cyclecare-export-2026-12-06.csv');
  });
}
