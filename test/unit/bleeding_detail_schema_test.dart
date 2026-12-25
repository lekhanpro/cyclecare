import 'dart:convert';

import 'package:cyclecare/features/settings/application/csv_export.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/daily_log_validator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final log = DailyLog(
    date: DateTime(2026, 9, 1),
    padCount: 6,
    tamponCount: 0,
    cupEmpties: 2,
    cupMl: 40,
    changeRate: 'Every 1 to 2 hours',
    largeClots: true,
    leaks: false,
    nightChanges: 1,
    bleedingMissed: true,
    painContexts: const ['During or after sex', 'Missed work or school'],
  );

  DailyLog roundTrip(DailyLog log) =>
      DailyLog.fromJson(jsonDecode(jsonEncode(log.toJson())));

  test('bleeding detail and pain context round trip and count', () {
    final restored = roundTrip(log);
    expect(restored.toJson(), log.toJson());
    expect(restored.tamponCount, 0);
    expect(restored.leaks, isFalse);
    expect(restored.observationCount, 11);
    expect(DailyLogValidator.validate(restored), isEmpty);
  });

  test('a record from before these fields reads as not logged', () {
    final old = DailyLog.fromJson({
      'schema': 2,
      'date': '2026-01-02T00:00:00.000',
      'flow': 'heavy',
    });
    expect(old.padCount, isNull);
    expect(old.largeClots, isNull);
    expect(old.leaks, isNull);
    expect(old.painContexts, isEmpty);
    expect(old.observationCount, 1);
  });

  test('fields clear with null and reject impossible values', () {
    final cleared = log.copyWith(largeClots: null, padCount: null);
    expect(cleared.largeClots, isNull);
    expect(cleared.cupMl, 40);
    final bad = log.copyWith(padCount: 61, changeRate: 'often');
    expect(
      DailyLogValidator.validate(bad).map((i) => i.field),
      ['padCount', 'changeRate'],
    );
  });

  test('pain context is private in a spreadsheet export', () {
    final csv = buildCsv([log], const [], const CsvExportOptions());
    expect(csv, isNot(contains('sex')));
    expect(csv, isNot(contains('painContext')));
    expect(csv, contains('padCount'));
    expect(
      buildCsv([log], const [], const CsvExportOptions(includePrivate: true)),
      contains('During or after sex'),
    );
  });
}
