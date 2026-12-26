import 'dart:convert';

import 'package:cyclecare/core/storage/storage_registry.dart';
import 'package:cyclecare/features/settings/application/csv_export.dart';
import 'package:cyclecare/features/settings/application/full_backup.dart';
import 'package:cyclecare/features/settings/application/full_backup_service.dart';
import 'package:cyclecare/features/tracking/domain/cycle_health_report.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/cycle_report.dart';
import 'package:cyclecare/features/tracking/domain/daily_log_patch.dart';
import 'package:cyclecare/features/tracking/domain/log_edit.dart';
import 'package:cyclecare/features/tracking/domain/logging_catalog.dart';
import 'package:cyclecare/features/tracking/presentation/log_fields.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

// How strong a symptom was: optional, additive, and gone with its symptom.

final _day = DateTime(2026, 10, 3);
final _body = LoggingCatalog.field('symptomsBody')!;

DailyLog _log([Map<String, int> levels = const {'Cramps': 3}]) => DailyLog(
  date: _day,
  symptoms: const ['Cramps', 'Headache'],
  symptomLevels: levels,
);

void main() {
  test('reads back as written, and older records have none', () {
    final json = jsonDecode(jsonEncode(_log().toJson())) as Map;
    expect(DailyLog.fromJson(json.cast<String, Object?>()).symptomLevels, {
      'Cramps': 3,
    });
    final older = {..._log().toJson()}..remove('symptomLevels');
    final read = DailyLog.fromJson(older);
    expect(read.symptoms, ['Cramps', 'Headache']);
    expect(read.symptomLevels, isEmpty);
    // Still schema 2, which every installed version reads.
    expect(json['schema'], 2);
  });

  test('holds only this day’s symptoms, from light to strong', () {
    expect(
      _log({'Cramps': 0, 'Headache': 4, 'Acne': 2}).symptomLevels,
      isEmpty,
    );
    final without = _log().copyWith(symptoms: const ['Headache']);
    expect(without.symptomLevels, isEmpty);
    // Back again later, it starts without a strength.
    expect(
      without.copyWith(symptoms: const ['Headache', 'Cramps']).symptomLevels,
      isEmpty,
    );
    expect(_log().copyWith(painLevel: 2).symptomLevels, {'Cramps': 3});
    expect(_log().observationCount, 2, reason: 'not an observation by itself');
  });

  test('an edit sets it, clears it and is undone', () {
    final before = _log({'Cramps': 1});
    final edit = LogEdit.level(_body, 'Cramps', 2);
    final after = edit.apply(before);
    expect(after.symptomLevels, {'Cramps': 2});
    DailyLog undo(DailyLog log, List<LogEdit> steps) =>
        steps.fold(log, (log, step) => step.apply(log));
    expect(undo(after, edit.inverse(before)).symptomLevels, {'Cramps': 1});

    final off = LogEdit.toggle(_body, 'Cramps', on: false);
    final gone = off.apply(before);
    expect(gone.symptoms, ['Headache']);
    final back = undo(gone, off.inverse(before));
    expect(back.symptoms, containsAll(['Cramps', 'Headache']));
    expect(back.symptomLevels, {'Cramps': 1});

    // Never records a symptom by itself.
    const empty = LogEdit.level;
    expect(
      empty(_body, 'Cramps', 2).apply(DailyLog(date: _day)).hasObservations,
      isFalse,
    );
  });

  test('an older name for a symptom keeps its strength', () {
    final log = DailyLog(date: _day, symptoms: const ['Backache']);
    final edited = LogEdit.level(_body, 'Back pain', 3).apply(log);
    expect(edited.symptoms, ['Backache']);
    expect(edited.symptomLevels, {'Backache': 3});
    final option = _body.options.firstWhere((o) => o.label == 'Back pain');
    expect(logOptionLevel(_body, option, edited), 3);
  });

  test('two screens saying different strengths both keep theirs', () {
    final base = _log({'Cramps': 1});
    final merged = mergeLogEdits(
      base: base,
      edited: base.copyWith(symptomLevels: const {'Cramps': 2}),
      latest: base.copyWith(symptomLevels: const {'Cramps': 1, 'Headache': 3}),
    );
    expect(merged.symptomLevels, {'Cramps': 2, 'Headache': 3});
  });

  test('the spreadsheet says it in words', () {
    final lines = buildCsv(
      [
        _log({'Cramps': 3, 'Headache': 1}),
      ],
      const [],
      const CsvExportOptions(),
    ).split('\r\n');
    final column = lines.first.split(',').indexOf('symptomLevels');
    expect(lines[1].split(',')[column], 'Cramps: strong; Headache: light');
  });

  test('both reports carry it for the chosen symptoms only', () {
    final logs = [
      _log({'Cramps': 3, 'Headache': 1}),
      DailyLog(
        date: DateTime(2026, 10, 4),
        symptoms: const ['Cramps'],
        symptomLevels: const {'Cramps': 3},
      ),
      DailyLog(date: DateTime(2026, 10, 5), symptoms: const ['Cramps']),
    ];
    final periods = [CycleEvent(id: 'p', startDate: DateTime(2026, 10, 1))];
    final options = HealthReportOptions(
      start: DateTime(2026, 10, 1),
      end: DateTime(2026, 10, 9),
      symptoms: const {'Cramps'},
    );
    final text = buildCycleHealthReport(
      periods: periods,
      logs: logs,
      options: options,
    );
    expect(text, contains('selected symptoms: Cramps (strong)'));
    expect(text, isNot(contains('(light)')));
    final report = buildCycleReport(
      periods: periods,
      logs: logs,
      painEntries: const [],
      checkIns: const [],
      options: options,
      today: DateTime(2026, 10, 9),
    );
    final lines = [
      for (final section in report.sections)
        for (final block in section.blocks)
          if (block is ReportLines) ...block.lines,
    ];
    expect(
      lines,
      contains('Cramps, where a strength was given: strong on 2 days.'),
    );
    expect(lines.join(), isNot(contains('Headache')));
  });

  test('a backup brings it back', () async {
    SharedPreferences.setMockInitialValues({
      dailyLogsKey: jsonEncode([_log().toJson()]),
    });
    final service = FullBackupService(clock: () => DateTime(2026, 12, 26));
    final bytes = await BackupFile.encode(await service.create());
    SharedPreferences.setMockInitialValues({});
    final opening = await BackupFile.open(bytes);
    await service.restore(
      (opening as BackupOpened).backup,
      RestoreMode.replace,
    );
    final prefs = await SharedPreferences.getInstance();
    final logs = jsonDecode(prefs.getString(dailyLogsKey)!) as List;
    expect(
      DailyLog.fromJson(
        (logs.single as Map).cast<String, Object?>(),
      ).symptomLevels,
      {'Cramps': 3},
    );
  });
}
