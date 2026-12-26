import 'dart:convert';
import 'dart:io';

import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/history_import.dart';
import 'package:cyclecare/features/tracking/domain/history_import_plan.dart';
import 'package:cyclecare/features/tracking/domain/period_csv_import.dart';
import 'package:flutter_test/flutter_test.dart';

final _today = DateTime(2026, 12, 26);

List<int> _bytes(String name) =>
    File('test/fixtures/history/$name').readAsBytesSync();

/// The file as a phone gives it: in small pieces.
Stream<List<int>> _stream(String name, {int chunk = 7}) async* {
  final bytes = _bytes(name);
  for (var i = 0; i < bytes.length; i += chunk) {
    yield bytes.sublist(i, i + chunk > bytes.length ? bytes.length : i + chunk);
  }
}

Future<HistoryFile> _read(String name, {int chunk = 7}) =>
    readHistoryStream(_stream(name, chunk: chunk), today: _today);

String _range(ImportedPeriod p) =>
    '${p.start.month}/${p.start.day}-${p.end == null ? '' : '${p.end!.month}/${p.end!.day}'}';

ImportedDay _day(HistoryFile file, int month, int day) =>
    file.days.firstWhere((d) => d.date == DateTime(2026, month, day));

void main() {
  group('Clue measurements.json', () {
    test('periods, flow, temperature and mucus', () async {
      final file = await _read('clue_measurements.json');
      expect(file.format, HistoryFormat.clue);
      expect(file.error, isNull);
      expect(file.periods.map(_range), ['10/2-10/5', '10/30-10/30']);
      expect(_day(file, 10, 4).flow, FlowIntensity.veryHeavy);
      expect(_day(file, 10, 6).flow, FlowIntensity.spotting);
      expect(_day(file, 10, 16).temperatureCelsius, 36.45);
      expect(_day(file, 10, 17).cervicalMucus, 'Egg-white');
      expect(file.first, DateTime(2026, 10, 2));
      expect(file.last, DateTime(2026, 10, 30));
    });

    test(
      'an unknown option and a future date are skipped, with reasons',
      () async {
        final file = await _read('clue_measurements.json');
        final reasons = file.skipped.map((s) => s.reason).toList();
        expect(reasons, contains('Unknown flow'));
        expect(reasons, contains('1 entry in the future'));
        expect(file.days.any((d) => d.date.year == 2027), isFalse);
      },
    );
  });

  test('Clue legacy backup', () async {
    final file = await _read('clue_backup.cluedata');
    expect(file.format, HistoryFormat.clueLegacy);
    expect(file.periods.map(_range), ['8/1-8/3', '8/29-8/29']);
    expect(_day(file, 8, 2).flow, FlowIntensity.heavy);
  });

  group('Flo', () {
    test('period dates from the cycles', () async {
      final file = await _read('flo_export.json');
      expect(file.format, HistoryFormat.flo);
      expect(file.periods.map(_range), [
        '6/3-6/7',
        '7/1-7/5',
        '7/29-',
        '8/26-',
      ]);
      expect(file.days, isEmpty);
    });

    test('an end before the start keeps the start and says so', () async {
      final file = await _read('flo_export.json');
      expect(
        file.skipped.map((s) => s.reason),
        contains('End date does not fit, start kept'),
      );
    });
  });

  group('Apple Health export.xml', () {
    test('flow, spotting, temperature and mucus, read in pieces', () async {
      final file = await _read('apple_export.xml', chunk: 5);
      expect(file.format, HistoryFormat.appleHealth);
      expect(file.periods.map(_range), ['11/3-11/6']);
      expect(_day(file, 11, 3).flow, FlowIntensity.medium);
      expect(_day(file, 11, 4).flow, FlowIntensity.heavy);
      // Bleeding without an amount is a period day, and no amount is made up.
      expect(file.days.any((d) => d.date == DateTime(2026, 11, 5)), isFalse);
      expect(_day(file, 11, 18).flow, FlowIntensity.spotting);
      expect(_day(file, 11, 15).temperatureCelsius, 36.5);
      // Two on one day: the earlier one.
      expect(_day(file, 11, 16).temperatureCelsius, 36.5);
      expect(_day(file, 11, 14).cervicalMucus, 'Egg-white');
      expect(file.days.any((d) => d.date == DateTime(2026, 11, 8)), isFalse);
    });

    test('a temperature out of range and a future day are skipped', () async {
      final file = await _read('apple_export.xml');
      final reasons = file.skipped.map((s) => s.reason);
      expect(reasons, contains('Temperature out of range'));
      expect(reasons, contains('1 entry in the future'));
    });

    test('one chunk or many give the same result', () async {
      final whole = await _read('apple_export.xml', chunk: 1 << 20);
      final small = await _read('apple_export.xml', chunk: 3);
      expect(whole.periods.map(_range), small.periods.map(_range));
      expect(whole.days.length, small.days.length);
    });

    test('a large export is read without holding it', () async {
      // About 60 MB of step counts with a period at the end.
      const step =
          ' <Record type="HKQuantityTypeIdentifierStepCount" sourceName="iPhone" '
          'unit="count" startDate="2026-11-01 09:00:00 +0000" '
          'endDate="2026-11-01 09:10:00 +0000" value="1200"/>\n';
      Stream<List<int>> big() async* {
        yield utf8.encode('<?xml version="1.0"?>\n<HealthData locale="en">\n');
        final block = utf8.encode(step * 2000);
        for (var i = 0; i < 200; i++) {
          yield block;
        }
        yield utf8.encode(
          ' <Record type="HKCategoryTypeIdentifierMenstrualFlow" '
          'startDate="2026-12-01 00:00:00 +0000" '
          'value="HKCategoryValueMenstrualFlowLight"/>\n</HealthData>\n',
        );
      }

      final file = await readHistoryStream(big(), today: _today);
      expect(file.periods.map(_range), ['12/1-12/1']);
    });

    test('cut short, it reports what it read and does not crash', () async {
      final file = await _read('apple_cut_short.xml');
      expect(file.periods, isEmpty);
      expect(file.error, isNotNull);
    });
  });

  group('Samsung Health', () {
    test('a flow file: bleeding days make periods', () async {
      final file = await _read('samsung_cycle.csv');
      expect(file.format, HistoryFormat.samsungHealth);
      expect(file.periods.map(_range), ['9/4-9/6', '10/2-10/2']);
      expect(file.skipped.single.reason, 'Unreadable date');
      expect(file.skipped.single.line, 8);
    });

    test('a period file with times in milliseconds', () async {
      final file = await _read('samsung_periods.csv');
      expect(file.periods.map(_range), ['9/3-9/7', '10/3-']);
    });
  });

  test('Period Tracker and other spreadsheets', () async {
    final file = await _read('period_tracker.csv');
    expect(file.format, HistoryFormat.csv);
    expect(file.periods.map(_range), ['4/1-4/5', '4/29-5/3', '5/28-']);
    expect(file.skipped.single.reason, 'In the future');
  });

  group('broken files never crash', () {
    test('a ZIP is named as one', () async {
      final file = await _read('clue_download.zip');
      expect(file.error, contains('ZIP'));
    });

    test('JSON cut short', () async {
      final file = await _read('broken.json');
      expect(file.error, contains('damaged'));
    });

    test('empty, binary and unknown files', () async {
      expect(
        (await readHistoryStream(const Stream.empty(), today: _today)).error,
        isNotNull,
      );
      final binary = await readHistoryStream(
        Stream.value(List.generate(4000, (i) => (i * 37) % 256)),
        today: _today,
      );
      expect(binary.error, isNotNull);
      expect(
        readHistoryText('{"hello": 1}', today: _today).error,
        contains('not one CycleCare knows'),
      );
      expect(
        readHistoryText('<html></html>', today: _today).error,
        contains('not an Apple Health export'),
      );
      expect(
        readHistoryText('[1, 2, {"type": 3}]', today: _today).error,
        isNotNull,
      );
    });

    test('a CycleCare backup is sent to Restore', () {
      final file = readHistoryText(
        jsonEncode({'format': 'cyclecare-backup', 'version': 1}),
        today: _today,
      );
      expect(file.error, contains('Restore'));
    });

    test('too large a text file is refused', () async {
      Stream<List<int>> huge() async* {
        yield utf8.encode('start date\n');
        final line = utf8.encode('2026-01-01\n' * 100000);
        for (var i = 0; i < 25; i++) {
          yield line;
        }
      }

      final file = await readHistoryStream(huge(), today: _today);
      expect(file.error, contains('too large'));
    });

    test('random cuts of every sample are safe', () async {
      for (final name in [
        'clue_measurements.json',
        'clue_backup.cluedata',
        'flo_export.json',
        'apple_export.xml',
        'samsung_cycle.csv',
        'period_tracker.csv',
      ]) {
        final bytes = _bytes(name);
        for (var cut = 0; cut < bytes.length; cut += 37) {
          final file = await readHistoryStream(
            Stream.value(bytes.sublist(0, cut)),
            today: _today,
          );
          expect(file.error != null || file.format != null, isTrue);
        }
      }
    });
  });

  group('plan', () {
    test('new, the same, and clashes, never overwritten silently', () async {
      final file = await _read('clue_measurements.json');
      final plan = HistoryPlan(
        file,
        today: _today,
        periods: [
          CycleEvent(
            id: 'mine',
            startDate: DateTime(2026, 10, 1),
            endDate: DateTime(2026, 10, 5),
          ),
        ],
        logs: [
          DailyLog(date: DateTime(2026, 10, 3), flow: FlowIntensity.heavy),
          DailyLog(date: DateTime(2026, 10, 4), flow: FlowIntensity.medium),
          DailyLog(date: DateTime(2026, 10, 16), temperatureCelsius: 36.7),
        ],
      );
      expect(plan.newPeriods.map(_range), ['10/30-10/30']);
      expect(plan.periodClashes.single.mine.id, 'mine');
      expect(plan.sameValues, 1);
      expect(
        plan.valueClashes.map(
          (v) => '${v.day.day} ${v.field} ${v.mine}>${v.value}',
        ),
        [
          '4 flow FlowIntensity.medium>FlowIntensity.veryHeavy',
          '16 temperatureCelsius 36.7>36.45',
        ],
      );
      expect(plan.changes(useTheirs: false), 1 + plan.newValues.length);
      expect(plan.changes(useTheirs: true), plan.changes(useTheirs: false) + 3);
    });

    test('the same period is not a clash', () async {
      final file = await _read('flo_export.json');
      final plan = HistoryPlan(
        file,
        today: _today,
        periods: [
          CycleEvent(
            id: 'a',
            startDate: DateTime(2026, 6, 3),
            endDate: DateTime(2026, 6, 7),
          ),
        ],
        logs: const [],
      );
      expect(plan.samePeriods, 1);
      expect(plan.periodClashes, isEmpty);
      expect(plan.newPeriods, hasLength(3));
    });

    test('day details older than the limit are counted, not imported', () {
      final file = HistoryFile(
        format: HistoryFormat.clue,
        days: [
          ImportedDay(DateTime(2020, 1, 1), temperatureCelsius: 36.5),
          ImportedDay(DateTime(2026, 12, 1), temperatureCelsius: 36.5),
        ],
      );
      final plan = HistoryPlan(
        file,
        today: _today,
        periods: const [],
        logs: const [],
      );
      expect(plan.daysTooOld, 1);
      expect(plan.newValues, hasLength(1));
    });
  });
}
