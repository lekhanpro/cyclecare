import 'dart:async';
import 'dart:convert';

import '../../../core/utils/calendar_day.dart';
import 'cycle_models.dart';
import 'period_csv_import.dart';

// ─────────────────────────────────────────────────────────────────────────────
// History from other apps' files
//
// Reads the files other period trackers give people and turns them into
// periods and a few day details: flow, basal temperature and cervical mucus.
// The format is found from the content, never from the file name. Nothing is
// saved here; [HistoryPlan] says what an import would do next to what is
// recorded, and the person chooses.
//
// Formats and where their shape comes from. None of these apps publishes a
// schema, so each reader accepts the variations seen in open-source readers
// and skips what it does not recognise, with a reason.
//
// • Clue, measurements.json (2020 and later "Download my data"): a list of
//   {"date": "YYYY-MM-DD", "type": "period", "value": {"option": "heavy"}}.
//   Options light, medium, heavy, very_heavy; type "spotting". Shape from the
//   Clue importers of simonvanlierde/tide (PR #44) and naviadepu/clutch-mobile
//   (PR #2) on GitHub; Clue's own help centre, "What about the data on my
//   current tracker?", describes the export as JSON in a password ZIP.
// • Clue, legacy .cluedata backup: {"data": [{"day": "2015-04-22T00:00:00Z",
//   "period": "medium"}]}. From isosphere/Clue-Period-Tracker-Backup-Converter
//   (clue-to-excel.py) on GitHub.
// • Flo, "Request my data" JSON: a list of cycles holding period start and end
//   dates (period_start_date / period_end_date and close variants), with flow
//   kept as a JSON string we do not read. Flo help centre, "How do I export my
//   data?"; field handling from simonvanlierde/tide PR #44 and the reader in
//   BOBER3r/flo-export-mcp. Only dates are taken from Flo.
// • Apple Health, export.xml from "Export All Health Data": <Record> elements
//   with type HKCategoryTypeIdentifierMenstrualFlow (values
//   HKCategoryValueMenstrualFlowUnspecified/Light/Medium/Heavy/None),
//   HKCategoryTypeIdentifierIntermenstrualBleeding (shown as Spotting in the
//   Health app), HKQuantityTypeIdentifierBasalBodyTemperature (unit degC or
//   degF) and HKCategoryTypeIdentifierCervicalMucusQuality (Dry, Sticky,
//   Creamy, Watery, EggWhite), each with startDate "2024-01-02 07:00:00
//   +0100". Apple Developer documentation for HKCategoryTypeIdentifier,
//   HKCategoryValueMenstrualFlow and HKCategoryValueCervicalMucusQuality; the
//   record layout as read by the Go package opendroid/hk. It can be hundreds
//   of MB, so it is read as a stream.
// • Samsung Health, "Download personal data" CSV: the first line names the
//   data type ("com.samsung.health.…"), the second is the header with
//   columns that may carry the same prefix, times as "2024-01-02 07:00:00.000"
//   or milliseconds since 1970. Samsung Health help, "Download personal
//   data". Cycle file and column names vary by version and are not
//   documented, so columns are matched by their last part.
// • Period Tracker (GP Apps and similar) and any spreadsheet: CSV with start
//   and end dates, or a date and a flow column, read by [parsePeriodCsv].
// ─────────────────────────────────────────────────────────────────────────────

enum HistoryFormat { clue, clueLegacy, flo, appleHealth, samsungHealth, csv }

String historyFormatName(HistoryFormat format) => switch (format) {
  HistoryFormat.clue => 'Clue',
  HistoryFormat.clueLegacy => 'Clue backup',
  HistoryFormat.flo => 'Flo',
  HistoryFormat.appleHealth => 'Apple Health',
  HistoryFormat.samsungHealth => 'Samsung Health',
  HistoryFormat.csv => 'Spreadsheet',
};

/// What a file says about one day. Null means the file says nothing.
class ImportedDay {
  const ImportedDay(
    this.date, {
    this.flow,
    this.temperatureCelsius,
    this.cervicalMucus,
  });

  final DateTime date;
  final FlowIntensity? flow;
  final double? temperatureCelsius;

  /// A `cervicalMucus` option label.
  final String? cervicalMucus;

  ImportedDay merge(ImportedDay other) => ImportedDay(
    date,
    // The heaviest flow of the day, as Clue's own importers do.
    flow: flow == null
        ? other.flow
        : other.flow == null
        ? flow
        : (other.flow!.index > flow!.index ? other.flow : flow),
    temperatureCelsius: temperatureCelsius ?? other.temperatureCelsius,
    cervicalMucus: cervicalMucus ?? other.cervicalMucus,
  );
}

class HistoryFile {
  const HistoryFile({
    this.format,
    this.periods = const [],
    this.days = const [],
    this.skipped = const [],
    this.needsDateOrder = false,
    this.error,
    this.truncated = false,
  });

  final HistoryFormat? format;

  /// Oldest first.
  final List<ImportedPeriod> periods;

  /// Oldest first, one per day.
  final List<ImportedDay> days;
  final List<SkippedRow> skipped;
  final bool needsDateOrder;

  /// Why nothing can be imported.
  final String? error;

  /// The file held more than [maxHistoryDays] days; the newest were kept.
  final bool truncated;

  DateTime? get first {
    final dates = [
      if (periods.isNotEmpty) periods.first.start,
      if (days.isNotEmpty) days.first.date,
    ];
    return dates.isEmpty ? null : dates.reduce((a, b) => a.isBefore(b) ? a : b);
  }

  DateTime? get last {
    final dates = [
      for (final p in periods) p.end ?? p.start,
      if (days.isNotEmpty) days.last.date,
    ];
    return dates.isEmpty ? null : dates.reduce((a, b) => a.isAfter(b) ? a : b);
  }

  int get flowDays => days.where((d) => d.flow != null).length;
  int get temperatures =>
      days.where((d) => d.temperatureCelsius != null).length;
  int get mucusDays => days.where((d) => d.cervicalMucus != null).length;
}

/// Text files bigger than this are refused. An Apple Health export is read
/// as a stream and may be up to [maxStreamBytes].
const int maxTextBytes = 20 * 1000 * 1000;
const int maxStreamBytes = 4 * 1000 * 1000 * 1000;

/// The most days of details one file may hold.
const int maxHistoryDays = 20000;

const _flowWords = {
  'spotting': FlowIntensity.spotting,
  'light': FlowIntensity.light,
  'medium': FlowIntensity.medium,
  'heavy': FlowIntensity.heavy,
  'very_heavy': FlowIntensity.veryHeavy,
  'veryheavy': FlowIntensity.veryHeavy,
  'very heavy': FlowIntensity.veryHeavy,
  'super_heavy': FlowIntensity.veryHeavy,
};

const _mucusWords = {
  'dry': 'Dry',
  'sticky': 'Sticky',
  'creamy': 'Creamy',
  'watery': 'Watery',
  'egg_white': 'Egg-white',
  'eggwhite': 'Egg-white',
  'egg white': 'Egg-white',
  'egg-white': 'Egg-white',
};

/// Reads a whole file from [bytes]. Apple Health exports are read as they
/// arrive; anything else is collected up to [maxTextBytes] first. Never
/// throws: a broken file gives a [HistoryFile] with an error.
Future<HistoryFile> readHistoryStream(
  Stream<List<int>> bytes, {
  required DateTime today,
  DateOrder? order,
}) async {
  try {
    final head = <int>[];
    final rest = StreamController<List<int>>();
    final sniffed = Completer<List<int>>();
    late final StreamSubscription<List<int>> sub;
    var total = 0;
    var tooBig = false;
    sub = bytes.listen(
      (chunk) {
        total += chunk.length;
        if (total > maxStreamBytes) {
          tooBig = true;
          sub.cancel();
          if (!sniffed.isCompleted) sniffed.complete(head);
          rest.close();
          return;
        }
        if (!sniffed.isCompleted) {
          head.addAll(chunk);
          if (head.length >= 512) sniffed.complete(List.of(head));
        } else {
          rest.add(chunk);
        }
      },
      onError: (Object e) {
        if (!sniffed.isCompleted) sniffed.completeError(e);
        rest.addError(e);
        rest.close();
      },
      onDone: () {
        if (!sniffed.isCompleted) sniffed.complete(List.of(head));
        rest.close();
      },
      cancelOnError: true,
    );
    final first = await sniffed.future;
    if (tooBig) return const HistoryFile(error: _tooLarge);
    if (first.length >= 2 && first[0] == 0x50 && first[1] == 0x4b) {
      await sub.cancel();
      return const HistoryFile(
        error:
            'This is a ZIP file. Open it in your Files app first, then '
            'choose the file inside it.',
      );
    }
    Stream<List<int>> all() async* {
      yield first;
      yield* rest.stream;
    }

    final start = utf8
        .decode(first, allowMalformed: true)
        .replaceFirst('\uFEFF', '')
        .trimLeft();
    if (start.startsWith('<')) {
      final result = await _readAppleHealth(
        utf8.decoder.bind(all()),
        today: today,
      );
      return tooBig ? const HistoryFile(error: _tooLarge) : result;
    }
    final collected = <int>[];
    await for (final chunk in all()) {
      collected.addAll(chunk);
      if (collected.length > maxTextBytes) {
        await sub.cancel();
        return const HistoryFile(error: _tooLarge);
      }
    }
    return readHistoryText(
      utf8.decode(collected, allowMalformed: true),
      today: today,
      order: order,
    );
  } catch (_) {
    return const HistoryFile(error: _broken);
  }
}

const _tooLarge = 'This file is too large to read.';
const _broken = 'This file could not be read. It may be damaged or cut short.';

/// Reads a file already in memory. Never throws.
HistoryFile readHistoryText(
  String source, {
  required DateTime today,
  DateOrder? order,
}) {
  try {
    if (source.length > maxTextBytes) {
      return const HistoryFile(error: _tooLarge);
    }
    final text = source.replaceFirst('\uFEFF', '').trim();
    if (text.isEmpty) return const HistoryFile(error: 'This file is empty.');
    if (text.startsWith('{') || text.startsWith('[')) {
      final Object? json;
      try {
        json = jsonDecode(text);
      } on FormatException {
        return const HistoryFile(error: _broken);
      }
      return _readJson(json, today: today);
    }
    if (text.startsWith('<')) {
      return _readAppleHealthText(text, today: today);
    }
    final firstLine = text.split(RegExp(r'[\r\n]')).first.toLowerCase();
    if (firstLine.startsWith('com.samsung')) {
      return _readSamsung(text, today: today, order: order);
    }
    return _fromCsv(
      parsePeriodCsv(text, today: today, order: order),
      HistoryFormat.csv,
    );
  } catch (_) {
    return const HistoryFile(error: _broken);
  }
}

HistoryFile _fromCsv(PeriodCsvResult result, HistoryFormat format) =>
    HistoryFile(
      format: format,
      periods: result.periods,
      skipped: result.skipped,
      needsDateOrder: result.needsDateOrder,
      error: result.error,
    );

// ── Days to a file ──────────────────────────────────────────────────────────

/// Collects days, checks every date and makes periods from bleeding days.
class _Days {
  _Days(this.today, this.format);

  final DateTime today;
  final HistoryFormat format;
  final days = <DateTime, ImportedDay>{};
  final bleeding = <DateTime>{};
  final skipped = <SkippedRow>[];
  final periods = <ImportedPeriod>[];
  var future = 0;
  var line = 0;

  /// A calendar date from the first ten characters, "YYYY-MM-DD". Apple and
  /// Samsung write local time; Clue writes midnight UTC of the day. Reading
  /// the digits as written keeps the day the person saw.
  DateTime? date(Object? raw) {
    if (raw is num && raw > 100000000000) {
      final t = DateTime.fromMillisecondsSinceEpoch(raw.toInt(), isUtc: true);
      return DateTime(t.year, t.month, t.day);
    }
    if (raw is! String) return null;
    final m = RegExp(r'^\s*(\d{4})-(\d{1,2})-(\d{1,2})').firstMatch(raw);
    if (m == null) {
      final millis = int.tryParse(raw.trim());
      return millis != null && raw.trim().length >= 12 ? date(millis) : null;
    }
    final y = int.parse(m[1]!), mo = int.parse(m[2]!), d = int.parse(m[3]!);
    final value = DateTime(y, mo, d);
    return value.year == y && value.month == mo && value.day == d
        ? value
        : null;
  }

  /// Null and a reason when the day cannot be used.
  bool usable(DateTime? day, String what) {
    if (day == null) {
      skipped.add(SkippedRow(line, 'Unreadable date'));
      return false;
    }
    if (day.isAfter(calendarDay(today))) {
      future++;
      return false;
    }
    if (day.year < 1950) {
      skipped.add(SkippedRow(line, 'Too long ago'));
      return false;
    }
    return true;
  }

  void add(ImportedDay day, {bool bleeds = false}) {
    if (bleeds) bleeding.add(day.date);
    if (!day.hasValue) return;
    final known = days[day.date];
    days[day.date] = known == null ? day : known.merge(day);
  }

  HistoryFile finish({String? emptyError}) {
    if (future > 0) {
      skipped.add(
        SkippedRow(
          0,
          '$future ${future == 1 ? 'entry' : 'entries'} in the future',
        ),
      );
    }
    final all = [...periods, ...groupBleedingDays(bleeding)]
      ..sort((a, b) => a.start.compareTo(b.start));
    final merged = <ImportedPeriod>[];
    for (final period in all) {
      final last = merged.lastOrNull;
      final lastEnd = last?.end ?? last?.start;
      if (last != null && calendarDaysBetween(lastEnd!, period.start) <= 1) {
        final end = [
          lastEnd,
          period.end ?? period.start,
        ].reduce((a, b) => a.isAfter(b) ? a : b);
        merged.last = ImportedPeriod(last.start, end);
      } else {
        merged.add(period);
      }
    }
    var list = days.values.toList()..sort((a, b) => a.date.compareTo(b.date));
    final truncated = list.length > maxHistoryDays;
    if (truncated) list = list.sublist(list.length - maxHistoryDays);
    final empty = merged.isEmpty && list.isEmpty;
    return HistoryFile(
      format: format,
      periods: merged,
      days: list,
      skipped: skipped,
      truncated: truncated,
      error: empty
          ? (emptyError ?? 'No period dates found in this file.')
          : null,
    );
  }
}

extension on ImportedDay {
  bool get hasValue =>
      flow != null || temperatureCelsius != null || cervicalMucus != null;
}

/// Consecutive bleeding days are one period; a single day without a record in
/// between does not start another. Spotting alone is never a period.
List<ImportedPeriod> groupBleedingDays(Set<DateTime> days) {
  final sorted = days.toList()..sort();
  final periods = <ImportedPeriod>[];
  for (final day in sorted) {
    final last = periods.lastOrNull;
    if (last != null && calendarDaysBetween(last.end!, day) <= 2) {
      periods.last = ImportedPeriod(last.start, day);
    } else {
      periods.add(ImportedPeriod(day, day));
    }
  }
  return periods;
}

/// A body temperature in Celsius from a number in C or F, or null.
double? _celsius(num value, {String? unit}) {
  final scale = unit == null
      ? (value >= 34 && value <= 43
            ? 'c'
            : value >= 93.2 && value <= 109.4
            ? 'f'
            : null)
      : unit.toLowerCase().contains('f')
      ? 'f'
      : 'c';
  if (scale == null) return null;
  final c = scale == 'f' ? (value - 32) * 5 / 9 : value.toDouble();
  if (c < 34 || c > 43) return null;
  return (c * 100).round() / 100;
}

// ── JSON: Clue and Flo ──────────────────────────────────────────────────────

HistoryFile _readJson(Object? json, {required DateTime today}) {
  if (json is Map && json['format'] == CycleBackupFormat.identifier) {
    return const HistoryFile(
      error: 'This is a CycleCare backup. Use Restore in Settings instead.',
    );
  }
  // Clue: a list of measurements, or a map holding one.
  final measurements = json is List
      ? json
      : json is Map && json['measurements'] is List
      ? json['measurements'] as List
      : null;
  if (measurements != null &&
      measurements.any((m) => m is Map && m.containsKey('type'))) {
    return _readClue(measurements, today: today);
  }
  if (json is Map && json['data'] is List) {
    final data = json['data'] as List;
    if (data.any((d) => d is Map && d.containsKey('day'))) {
      return _readClueLegacy(data, today: today);
    }
  }
  final cycles = <Map>[];
  _findCycles(json, cycles, 0);
  if (cycles.isNotEmpty) return _readFlo(cycles, today: today);
  return const HistoryFile(
    error:
        'This file is not one CycleCare knows. It reads Clue, Flo, Apple '
        'Health, Samsung Health and spreadsheet files.',
  );
}

String? _option(Object? value) {
  if (value is String) return value.toLowerCase();
  if (value is Map) {
    for (final key in const ['option', 'value', 'selected']) {
      if (value[key] is String) return (value[key] as String).toLowerCase();
    }
  }
  if (value is List && value.isNotEmpty) return _option(value.first);
  return null;
}

num? _number(Object? value) {
  if (value is num) return value;
  if (value is String) return num.tryParse(value);
  if (value is Map) {
    for (final v in value.values) {
      final n = _number(v);
      if (n != null) return n;
    }
  }
  return null;
}

HistoryFile _readClue(List measurements, {required DateTime today}) {
  final out = _Days(today, HistoryFormat.clue);
  for (final (i, m) in measurements.indexed) {
    out.line = i + 1;
    if (m is! Map) continue;
    final type = '${m['type'] ?? ''}'.toLowerCase();
    final known =
        type == 'period' ||
        type == 'spotting' ||
        type == 'bbt' ||
        type.contains('temperature') ||
        type == 'fluid' ||
        type == 'discharge' ||
        type.contains('mucus');
    if (!known) continue; // Clue records much more; only these are taken.
    final day = out.date(m['date'] ?? m['day']);
    if (!out.usable(day, type)) continue;
    final value = m['value'];
    if (type == 'spotting') {
      out.add(ImportedDay(day!, flow: FlowIntensity.spotting));
    } else if (type == 'period') {
      final flow = _flowWords[_option(value) ?? ''];
      if (flow == null) {
        out.skipped.add(SkippedRow(out.line, 'Unknown flow'));
        continue;
      }
      out.add(ImportedDay(day!, flow: flow), bleeds: flow.intensity > 1);
    } else if (type == 'bbt' || type.contains('temperature')) {
      final n = _number(value);
      final c = n == null ? null : _celsius(n);
      if (c == null) {
        out.skipped.add(SkippedRow(out.line, 'Temperature out of range'));
        continue;
      }
      out.add(ImportedDay(day!, temperatureCelsius: c));
    } else {
      final mucus = _mucusWords[_option(value) ?? ''];
      if (mucus != null) out.add(ImportedDay(day!, cervicalMucus: mucus));
    }
  }
  return out.finish();
}

HistoryFile _readClueLegacy(List data, {required DateTime today}) {
  final out = _Days(today, HistoryFormat.clueLegacy);
  for (final (i, d) in data.indexed) {
    out.line = i + 1;
    if (d is! Map || d['period'] == null) continue;
    final day = out.date(d['day']);
    if (!out.usable(day, 'period')) continue;
    final flow = _flowWords[_option(d['period']) ?? ''];
    if (flow == null) {
      out.skipped.add(SkippedRow(out.line, 'Unknown flow'));
      continue;
    }
    out.add(ImportedDay(day!, flow: flow), bleeds: flow.intensity > 1);
  }
  return out.finish();
}

const _startKeys = [
  'period_start_date',
  'periodStartDate',
  'period_start',
  'periodStart',
  'start_date',
  'startDate',
  'start',
];
const _endKeys = [
  'period_end_date',
  'periodEndDate',
  'period_end',
  'periodEnd',
  'end_date',
  'endDate',
  'end',
];

Object? _first(Map map, List<String> keys) {
  for (final key in keys) {
    if (map[key] != null) return map[key];
  }
  return null;
}

/// Maps anywhere in [json] that hold a period start.
void _findCycles(Object? json, List<Map> out, int depth) {
  if (depth > 8 || out.length > maxHistoryDays) return;
  if (json is Map) {
    if (_first(json, _startKeys) != null) {
      out.add(json);
      return;
    }
    for (final value in json.values) {
      _findCycles(value, out, depth + 1);
    }
  } else if (json is List) {
    for (final value in json) {
      _findCycles(value, out, depth + 1);
    }
  }
}

HistoryFile _readFlo(List<Map> cycles, {required DateTime today}) {
  final out = _Days(today, HistoryFormat.flo);
  for (final (i, cycle) in cycles.indexed) {
    out.line = i + 1;
    final start = out.date(_first(cycle, _startKeys));
    if (!out.usable(start, 'start')) continue;
    var end = out.date(_first(cycle, _endKeys));
    if (end != null &&
        (end.isBefore(start!) || calendarDaysBetween(start, end) > 30)) {
      out.skipped.add(
        SkippedRow(out.line, 'End date does not fit, start kept'),
      );
      end = null;
    }
    if (end != null && end.isAfter(calendarDay(today))) end = null;
    out.periods.add(ImportedPeriod(start!, end));
  }
  return out.finish();
}

// ── Apple Health ────────────────────────────────────────────────────────────

final _recordStart = RegExp(r'<Record\s');
final _attribute = RegExp(r'(\w+)="([^"]*)"');

class _Apple {
  _Apple(DateTime today) : out = _Days(today, HistoryFormat.appleHealth);
  final _Days out;
  var records = 0;
  var sawHealth = false;

  /// Earliest time of day of each temperature kept, so the morning one wins.
  final _temperatureTime = <DateTime, String>{};

  void record(String tag) {
    records++;
    out.line = records;
    final attributes = {
      for (final m in _attribute.allMatches(tag)) m[1]!: m[2]!,
    };
    final type = attributes['type'] ?? '';
    const wanted = {
      'HKCategoryTypeIdentifierMenstrualFlow',
      'HKCategoryTypeIdentifierIntermenstrualBleeding',
      'HKQuantityTypeIdentifierBasalBodyTemperature',
      'HKCategoryTypeIdentifierCervicalMucusQuality',
    };
    if (!wanted.contains(type)) return;
    final start = attributes['startDate'];
    final day = out.date(start);
    if (!out.usable(day, type)) return;
    final value = attributes['value'] ?? '';
    switch (type) {
      case 'HKCategoryTypeIdentifierMenstrualFlow':
        final flow = switch (value) {
          'HKCategoryValueMenstrualFlowLight' => FlowIntensity.light,
          'HKCategoryValueMenstrualFlowMedium' => FlowIntensity.medium,
          'HKCategoryValueMenstrualFlowHeavy' => FlowIntensity.heavy,
          _ => null,
        };
        if (value == 'HKCategoryValueMenstrualFlowNone') return;
        // Unspecified is bleeding without an amount: it makes a period day,
        // and the amount is left unrecorded rather than guessed.
        out.add(ImportedDay(day!, flow: flow), bleeds: true);
      case 'HKCategoryTypeIdentifierIntermenstrualBleeding':
        out.add(ImportedDay(day!, flow: FlowIntensity.spotting));
      case 'HKQuantityTypeIdentifierBasalBodyTemperature':
        final n = num.tryParse(value);
        final c = n == null ? null : _celsius(n, unit: attributes['unit']);
        if (c == null) {
          out.skipped.add(SkippedRow(out.line, 'Temperature out of range'));
          return;
        }
        final time = start ?? '';
        final earlier = _temperatureTime[day!];
        if (earlier != null && earlier.compareTo(time) <= 0) return;
        _temperatureTime[day] = time;
        final known = out.days[day];
        out.days[day] = ImportedDay(
          day,
          flow: known?.flow,
          temperatureCelsius: c,
          cervicalMucus: known?.cervicalMucus,
        );
      case 'HKCategoryTypeIdentifierCervicalMucusQuality':
        final mucus = switch (value) {
          'HKCategoryValueCervicalMucusQualityDry' => 'Dry',
          'HKCategoryValueCervicalMucusQualitySticky' => 'Sticky',
          'HKCategoryValueCervicalMucusQualityCreamy' => 'Creamy',
          'HKCategoryValueCervicalMucusQualityWatery' => 'Watery',
          'HKCategoryValueCervicalMucusQualityEggWhite' => 'Egg-white',
          _ => null,
        };
        if (mucus != null) out.add(ImportedDay(day!, cervicalMucus: mucus));
    }
  }

  HistoryFile finish() {
    if (!sawHealth) {
      return const HistoryFile(
        error: 'This XML file is not an Apple Health export.',
      );
    }
    return out.finish(
      emptyError:
          'No cycle records found in this Apple Health export. It holds '
          '$records other records.',
    );
  }
}

/// Reads export.xml as it arrives, holding only the unfinished part of a tag.
Future<HistoryFile> _readAppleHealth(
  Stream<String> text, {
  required DateTime today,
}) async {
  final apple = _Apple(today);
  var buffer = '';
  await for (final chunk in text) {
    buffer += chunk;
    if (!apple.sawHealth && buffer.contains('<HealthData')) {
      apple.sawHealth = true;
    }
    var from = 0;
    while (true) {
      final match = _recordStart.firstMatch(buffer.substring(from));
      if (match == null) {
        // Keep a little, in case "<Record" is cut between two chunks.
        from = buffer.length > 8 ? buffer.length - 8 : 0;
        break;
      }
      final start = from + match.start;
      final end = buffer.indexOf('>', start);
      if (end < 0) {
        from = start;
        break;
      }
      apple.record(buffer.substring(start, end));
      from = end + 1;
    }
    buffer = buffer.substring(from);
    if (buffer.length > 1000000) {
      // A tag this long is not a record; the file is not what it seems.
      return const HistoryFile(error: _broken);
    }
  }
  return apple.finish();
}

HistoryFile _readAppleHealthText(String text, {required DateTime today}) {
  final apple = _Apple(today)..sawHealth = text.contains('<HealthData');
  for (final match in _recordStart.allMatches(text)) {
    final end = text.indexOf('>', match.start);
    if (end < 0) break;
    apple.record(text.substring(match.start, end));
  }
  return apple.finish();
}

// ── Samsung Health ──────────────────────────────────────────────────────────

HistoryFile _readSamsung(
  String text, {
  required DateTime today,
  DateOrder? order,
}) {
  final rows = parseCsvRows(text);
  if (rows.length < 2) {
    return const HistoryFile(
      format: HistoryFormat.samsungHealth,
      error: 'No period dates found in this file.',
    );
  }
  // Line one names the data type; line two is the header.
  final header = [
    for (final cell in rows[1]) cell.split('.').last.toLowerCase().trim(),
  ];
  final hasFlow = header.any(
    (h) => h.contains('flow') || h.contains('menstrua') || h == 'type',
  );
  final names = [
    for (final h in header)
      switch (h) {
        'start_time' || 'starttime' || 'start_date' =>
          hasFlow && !header.contains('day_time') ? 'date' : 'start date',
        'end_time' ||
        'endtime' ||
        'end_date' => hasFlow ? 'ignored end' : 'end date',
        'day_time' || 'daytime' || 'date' => 'date',
        'flow' || 'flow_level' || 'menstrual_flow' || 'amount' => 'flow',
        _ => 'x_$h',
      },
  ];
  String cell(String value, String name) {
    if (name == 'date' || name == 'start date' || name == 'end date') {
      final millis = int.tryParse(value.trim());
      if (millis != null && value.trim().length >= 12) {
        final t = DateTime.fromMillisecondsSinceEpoch(millis, isUtc: true);
        return '${t.year.toString().padLeft(4, '0')}-'
            '${t.month.toString().padLeft(2, '0')}-'
            '${t.day.toString().padLeft(2, '0')}';
      }
    }
    return value.replaceAll('"', '');
  }

  final csv = StringBuffer()..writeln(names.map((n) => '"$n"').join(','));
  for (final row in rows.skip(2)) {
    csv.writeln(
      [
        for (var i = 0; i < names.length; i++)
          '"${cell(i < row.length ? row[i] : '', names[i])}"',
      ].join(','),
    );
  }
  final result = _fromCsv(
    parsePeriodCsv(csv.toString(), today: today, order: order),
    HistoryFormat.samsungHealth,
  );
  // Lines in the rewritten file are one behind the original.
  return HistoryFile(
    format: result.format,
    periods: result.periods,
    needsDateOrder: result.needsDateOrder,
    error: result.error,
    skipped: [
      for (final row in result.skipped) SkippedRow(row.line + 1, row.reason),
    ],
  );
}
