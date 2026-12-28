import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/platform/hand_out.dart';
import '../../health/domain/medicine.dart';
import '../../system/domain/app_look.dart';
import '../../tracking/domain/cycle_models.dart';
import '../../tracking/domain/logging_catalog.dart';

// ─────────────────────────────────────────────────────────────────────────────
// CSV export
//
// A spreadsheet-friendly copy of recorded data: one row per date that has a
// daily log or a recorded period start, oldest first. This is a readable
// export, not a restorable backup (the JSON backup remains that).
//
//  • RFC 4180: comma separated, CRLF line endings, fields quoted when they
//    contain a comma, quote, CR or LF, quotes doubled.
//  • Formula-injection guard: a cell starting with = + - @ tab or CR gets a
//    leading apostrophe so a spreadsheet shows it as text.
//  • A blank cell means "not logged". An explicit 0 or "None" is written.
//  • Private observations are left out unless [CsvExportOptions.includePrivate]
//    is set; notes (log and period) unless [CsvExportOptions.includeNotes].
// ─────────────────────────────────────────────────────────────────────────────

class CsvExportOptions {
  const CsvExportOptions({
    this.includePrivate = false,
    this.includeNotes = false,
    this.start,
    this.end,
  });

  /// Intimacy, protection, libido, pregnancy and ovulation tests, test note.
  final bool includePrivate;

  /// Free-text notes on logs and periods.
  final bool includeNotes;

  /// Inclusive date bounds; null means unbounded.
  final DateTime? start;
  final DateTime? end;
}

/// Period columns, written on the row of the period's start date (except
/// `inRecordedPeriod`, written on every row).
const List<String> csvPeriodColumns = [
  'periodStart',
  'periodEnd',
  'inRecordedPeriod',
  'periodFlowCategory',
  'periodSymptoms',
  'periodExcludedFromPredictions',
  'periodExclusionReason',
  'periodNotes',
];

/// Daily-log columns, by `DailyLog` JSON key, in export order.
///
/// `mood` is the primary mood (kept for readers of older exports) and
/// `moods` every mood recorded that day. Extension point: a new `DailyLog`
/// field is exported by adding its JSON key here; a unit test fails until
/// every key written by `DailyLog.toJson` is listed.
const List<String> csvLogColumns = [
  'flow',
  'mood',
  'moods',
  'symptoms',
  'symptomLevels',
  'painLevel',
  'painLocation',
  'painInterference',
  'discharge',
  'cervicalMucus',
  'cervicalPosition',
  'cervicalFirmness',
  'cervicalOpening',
  'temperatureCelsius',
  'temperatureContext',
  'weightKg',
  'heightCm',
  'sleepHours',
  'sleepQuality',
  'energy',
  'waterMl',
  'exerciseType',
  'exerciseMinutes',
  'appetite',
  'intimacy',
  'protection',
  'libido',
  'pregnancyTest',
  'ovulationTest',
  'testNote',
  'medicineTaken',
  'medicineName',
  'medicineDose',
  'careActions',
  'padCount',
  'tamponCount',
  'cupEmpties',
  'cupMl',
  'changeRate',
  'largeClots',
  'leaks',
  'nightChanges',
  'bleedingMissed',
  'painContext',
  'notes',
];

/// Everything ticked off in the medicine list that day, as the last column of
/// a file that has any. The daily log's own medicine columns stay as they were.
const String csvMedicinesColumn = 'medicinesTaken';

/// Private fields that are always left out unless asked for, whatever the
/// catalogue says. A floor, so a catalogue edit can never leak them.
const Set<String> _alwaysPrivateKeys = {
  'intimacy',
  'protection',
  'libido',
  'pregnancyTest',
  'ovulationTest',
  'testNote',
  'painContext',
};

/// JSON keys of private fields: the fixed set above plus any field the
/// logging catalogue marks private.
Set<String> get csvPrivateKeys => {
      ..._alwaysPrivateKeys,
      for (final field in LoggingCatalog.fields)
        if (field.private) field.jsonKey,
    };

const Set<String> _noteColumns = {'notes', 'periodNotes'};

/// Header row for [options], in a stable order.
List<String> csvColumns(CsvExportOptions options) {
  final privateKeys = csvPrivateKeys;
  bool keep(String key) =>
      (options.includeNotes || !_noteColumns.contains(key)) &&
      (options.includePrivate || !privateKeys.contains(key));
  return [
    'date',
    for (final key in csvPeriodColumns)
      if (keep(key)) key,
    for (final key in csvLogColumns)
      if (keep(key)) key,
  ];
}

/// Builds the CSV text. Pure: no I/O.
String buildCsv(
  List<DailyLog> logs,
  List<CycleEvent> periods,
  CsvExportOptions options, {
  List<MedicineDose> medicineDoses = const [],
}) {
  DateTime day(DateTime value) => DateTime(value.year, value.month, value.day);
  final from = options.start == null ? null : day(options.start!);
  final to = options.end == null ? null : day(options.end!);
  bool inRange(DateTime value) =>
      (from == null || !value.isBefore(from)) &&
      (to == null || !value.isAfter(to));

  final logsByDay = <DateTime, List<DailyLog>>{};
  for (final log in logs) {
    final date = day(log.date);
    if (inRange(date)) logsByDay.putIfAbsent(date, () => []).add(log);
  }
  final startsByDay = <DateTime, List<CycleEvent>>{};
  for (final period in periods) {
    final date = day(period.startDate);
    if (inRange(date)) startsByDay.putIfAbsent(date, () => []).add(period);
  }
  final dosesByDay = <DateTime, List<MedicineDose>>{};
  for (final dose in medicineDoses) {
    final date = day(dose.day);
    if (inRange(date)) dosesByDay.putIfAbsent(date, () => []).add(dose);
  }
  bool inRecordedPeriod(DateTime date) => periods.any((p) {
        final start = day(p.startDate);
        final end = day(p.endDate ?? p.startDate);
        return !date.isBefore(start) && !date.isAfter(end);
      });

  final columns = csvColumns(options);
  final out = StringBuffer();
  void writeRow(List<String> cells) {
    out.write(cells.map(csvCell).join(','));
    out.write('\r\n');
  }

  final withMedicines = dosesByDay.isNotEmpty;
  writeRow([...columns, if (withMedicines) csvMedicinesColumn]);
  final dates = {
    ...logsByDay.keys,
    ...startsByDay.keys,
    ...dosesByDay.keys,
  }.toList()..sort();
  for (final date in dates) {
    final dayLogs = logsByDay[date] ?? const <DailyLog>[];
    final dayStarts = startsByDay[date] ?? const <CycleEvent>[];
    // Never drop a record: duplicates on one date get their own rows.
    var rowCount = dayLogs.length > dayStarts.length
        ? dayLogs.length
        : dayStarts.length;
    if (rowCount == 0) rowCount = 1;
    for (var i = 0; i < rowCount; i++) {
      final log = i < dayLogs.length ? dayLogs[i] : null;
      final period = i < dayStarts.length ? dayStarts[i] : null;
      final json = log?.toJson();
      writeRow([
        for (final column in columns)
          _value(column, date, json, period, inRecordedPeriod),
        if (withMedicines)
          i > 0
              ? ''
              : [
                  for (final dose in dosesByDay[date] ?? const <MedicineDose>[])
                    dose.label,
                ].join('; '),
      ]);
    }
  }
  return out.toString();
}

String _isoDate(DateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-'
    '${value.month.toString().padLeft(2, '0')}-'
    '${value.day.toString().padLeft(2, '0')}';

String _value(
  String column,
  DateTime date,
  Map<String, Object?>? json,
  CycleEvent? period,
  bool Function(DateTime) inRecordedPeriod,
) {
  switch (column) {
    case 'date':
      return _isoDate(date);
    case 'periodStart':
      return period == null ? '' : 'yes';
    case 'periodEnd':
      return period?.endDate == null ? '' : _isoDate(period!.endDate!);
    case 'inRecordedPeriod':
      return inRecordedPeriod(date) ? 'yes' : '';
    case 'periodFlowCategory':
      return period?.flow.label ?? '';
    case 'periodSymptoms':
      return period?.symptoms.join('; ') ?? '';
    case 'periodExcludedFromPredictions':
      if (period == null) return '';
      return period.excludeFromPredictions ? 'yes' : 'no';
    case 'periodExclusionReason':
      return period?.predictionExclusionReason ?? '';
    case 'periodNotes':
      return period?.notes ?? '';
  }
  if (json == null) return '';
  final value = json[column];
  if (column == 'flow' && value is String) {
    for (final flow in FlowIntensity.values) {
      if (flow.name == value) return flow.label;
    }
    return value;
  }
  if (column == 'symptomLevels' && value is Map) {
    return [
      for (final MapEntry(:key, value: level) in value.entries)
        '$key: ${symptomLevelLabel(level as int).toLowerCase()}',
    ].join('; ');
  }
  return _format(value);
}

String _format(Object? value) {
  if (value == null) return '';
  if (value is bool) return value ? 'yes' : 'no';
  if (value is int) return value.toString();
  if (value is double) {
    if (value == value.truncateToDouble() && value.abs() < 1e15) {
      return value.toInt().toString();
    }
    return value.toString();
  }
  if (value is List) return value.map((item) => '$item').join('; ');
  return value.toString();
}

/// One CSV field: formula guard first, then RFC 4180 quoting.
String csvCell(String value) {
  var text = value;
  if (text.isNotEmpty && '=+-@\t\r'.contains(text[0])) text = "'$text";
  final needsQuotes = text.contains(',') ||
      text.contains('"') ||
      text.contains('\r') ||
      text.contains('\n');
  if (!needsQuotes) return text;
  return '"${text.replaceAll('"', '""')}"';
}

/// Suggested file name, e.g. `cyclecare-export-2026-12-06.csv`. Follows the
/// name on the app's icon.
String csvFileName(DateTime now) =>
    '${CurrentLook.value.fileName}-export-${_isoDate(now)}.csv';

/// Writes [csv] to a temporary file and opens the share sheet.
///
/// The file is UTF-8 with a byte-order mark so spreadsheet apps read accented
/// characters correctly. Nothing leaves the device unless the person picks a
/// destination. The file holds health data, but the receiving app may still
/// be reading it when the share sheet returns, so it is not deleted here:
/// earlier exports are removed at the start of each share, and callers can
/// also run [deleteSharedCsvFiles] (for example on launch).
Future<ShareResult> shareCsv(
  String csv, {
  DateTime? now,
  Rect? sharePositionOrigin,
}) async {
  await deleteSharedCsvFiles();
  final name = csvFileName(now ?? DateTime.now());
  final bytes = Uint8List.fromList([0xEF, 0xBB, 0xBF, ...utf8.encode(csv)]);
  if (kIsWeb) {
    return await HandOut.file(bytes, name: name, mime: 'text/csv')
        ? ShareResult.unavailable
        : const ShareResult('', ShareResultStatus.dismissed);
  }
  final directory = await getTemporaryDirectory();
  final file = File('${directory.path}${Platform.pathSeparator}$name');
  await file.writeAsBytes(bytes, flush: true);
  return SharePlus.instance.share(
    ShareParams(
      files: [XFile(file.path, mimeType: 'text/csv', name: name)],
      fileNameOverrides: [name],
      subject: '${CurrentLook.value.appName} data export',
      sharePositionOrigin: sharePositionOrigin,
    ),
  );
}

/// Deletes CSV exports left in the temporary directory. Best effort.
Future<void> deleteSharedCsvFiles() async {
  if (kIsWeb) return;
  try {
    final directory = await getTemporaryDirectory();
    for (final entity in directory.listSync()) {
      final name = entity.uri.pathSegments.isEmpty
          ? ''
          : entity.uri.pathSegments.last;
      if (entity is File &&
          AppLook.values.any(
            (look) => name.startsWith('${look.fileName}-export-'),
          ) &&
          name.endsWith('.csv')) {
        entity.deleteSync();
      }
    }
  } catch (_) {
    // The OS clears its temporary directory eventually.
  }
}
