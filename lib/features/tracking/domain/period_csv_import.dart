import '../../../core/utils/calendar_day.dart';
import 'cycle_models.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Period dates from a spreadsheet file
//
// Reads CycleCare's own export and the simple files other apps and people
// make. It takes dates and nothing else. It never guesses: a date that could
// be read two ways is reported as such, and every skipped row has a reason.
// Pure: text in, a plan out. Nothing is saved here.
// ─────────────────────────────────────────────────────────────────────────────

/// Which number comes first in dates like 03/04/2026.
enum DateOrder { dayFirst, monthFirst }

class ImportedPeriod {
  const ImportedPeriod(this.start, this.end);
  final DateTime start;
  final DateTime? end;

  int? get days => end == null ? null : calendarDaysBetween(start, end!) + 1;
}

class SkippedRow {
  const SkippedRow(this.line, this.reason);

  /// 1-based line in the file, header included.
  final int line;
  final String reason;
}

class PeriodCsvResult {
  const PeriodCsvResult({
    this.periods = const [],
    this.skipped = const [],
    this.needsDateOrder = false,
    this.error,
  });

  /// Oldest first, without repeats inside the file.
  final List<ImportedPeriod> periods;
  final List<SkippedRow> skipped;

  /// The dates read equally well as day first or month first. Ask, then parse
  /// again with an order.
  final bool needsDateOrder;

  /// Why nothing could be read at all.
  final String? error;
}

/// What importing a file would do next to the periods already recorded.
class ImportPlan {
  ImportPlan(List<ImportedPeriod> periods, List<CycleEvent> recorded) {
    for (final period in periods) {
      (_overlaps(period, recorded) ? alreadyRecorded : toAdd).add(period);
    }
  }

  final toAdd = <ImportedPeriod>[];

  /// Same or overlapping dates. Recorded periods always win.
  final alreadyRecorded = <ImportedPeriod>[];

  static bool _overlaps(ImportedPeriod period, List<CycleEvent> recorded) {
    final end = period.end ?? period.start;
    return recorded.any((r) {
      final from = calendarDay(r.startDate);
      final to = calendarDay(r.endDate ?? r.startDate);
      // A day either side: two apps rarely agree on the exact first day, and
      // two periods one day apart are one period.
      return calendarDaysBetween(end, from) <= 1 &&
          calendarDaysBetween(to, period.start) <= 1;
    });
  }
}

const _startNames = {
  'start',
  'startdate',
  'periodstart',
  'periodstartdate',
  'begin',
  'begindate', //
  'from', 'firstday', 'started', 'periodbegin', 'cyclestart', 'cyclestartdate',
};
const _endNames = {
  'end', 'enddate', 'periodend', 'periodenddate', 'to', 'lastday', 'finish', //
  'ended', 'until', 'finishdate',
};
const _dateNames = {'date', 'day', 'logdate'};
const _flowNames = {
  'flow', 'bleeding', 'period', 'menstruation', 'periodflow', 'type', //
  'value', 'inrecordedperiod', 'isperiod',
};

/// Flow words that mean "no bleeding on this day".
const _noFlow = {
  '', '0', 'no', 'none', 'false', 'n', 'not logged', 'spotting', 'nein', //
};

const _maxCharacters = 5 * 1000 * 1000;

PeriodCsvResult parsePeriodCsv(
  String source, {
  required DateTime today,
  DateOrder? order,
}) {
  if (source.length > _maxCharacters) {
    return const PeriodCsvResult(error: 'This file is too large to read.');
  }
  final text = source.startsWith('﻿') ? source.substring(1) : source;
  final rows = _parseRows(text);
  if (rows.isEmpty) return const PeriodCsvResult(error: 'This file is empty.');

  String key(String name) =>
      name.toLowerCase().replaceAll(RegExp('[^a-z]'), '');
  final header = [for (final cell in rows.first.cells) key(cell)];
  int column(Set<String> names) => header.indexWhere(names.contains);

  final ownPeriodStart = header.indexOf('periodstart');
  final dateColumn = column(_dateNames);
  // CycleCare's own export marks starts with "yes" beside a date column.
  final own =
      dateColumn >= 0 &&
      ownPeriodStart >= 0 &&
      header.contains('inrecordedperiod');
  final startColumn = own ? dateColumn : column(_startNames);
  final endColumn = column(_endNames);
  final flowColumn = column(_flowNames);

  final perDay = startColumn < 0;
  if (perDay && (dateColumn < 0 || flowColumn < 0)) {
    return const PeriodCsvResult(
      error:
          'No period columns found. The first line needs a "start date" '
          'column, or a "date" and a "flow" column.',
    );
  }

  final data = rows.skip(1).where((r) => r.cells.any((c) => c.isNotEmpty));
  String at(_Row row, int index) =>
      index >= 0 && index < row.cells.length ? row.cells[index] : '';

  final resolved =
      order ??
      _detectOrder([
        for (final row in data) ...[
          at(row, perDay ? dateColumn : startColumn),
          if (!perDay) at(row, endColumn),
        ],
      ]);
  if (resolved == null) return const PeriodCsvResult(needsDateOrder: true);

  final skipped = <SkippedRow>[];
  final found = <ImportedPeriod>[];
  final bleedingDays = <DateTime>{};
  final lastDay = calendarDay(today);

  for (final row in data) {
    if (own && at(row, ownPeriodStart).toLowerCase() != 'yes') continue;
    if (perDay && _noFlow.contains(at(row, flowColumn).toLowerCase())) {
      continue;
    }
    final raw = at(row, perDay ? dateColumn : startColumn);
    final start = _parseDate(raw, resolved);
    if (start == null) {
      skipped.add(
        SkippedRow(row.line, raw.isEmpty ? 'No date' : 'Unreadable date'),
      );
      continue;
    }
    if (start.isAfter(lastDay)) {
      skipped.add(SkippedRow(row.line, 'In the future'));
      continue;
    }
    if (start.year < 1950) {
      skipped.add(SkippedRow(row.line, 'Too long ago'));
      continue;
    }
    if (perDay) {
      bleedingDays.add(start);
      continue;
    }
    final rawEnd = at(row, endColumn);
    var end = _parseDate(rawEnd, resolved);
    if (rawEnd.isNotEmpty && end == null) {
      skipped.add(SkippedRow(row.line, 'End date unreadable, start kept'));
    } else if (end != null &&
        (end.isBefore(start) || calendarDaysBetween(start, end) > 30)) {
      skipped.add(SkippedRow(row.line, 'End date does not fit, start kept'));
      end = null;
    } else if (end != null && end.isAfter(lastDay)) {
      end = null;
    }
    found.add(ImportedPeriod(start, end));
  }

  if (perDay) found.addAll(_groupDays(bleedingDays));
  found.sort((a, b) => a.start.compareTo(b.start));
  final periods = <ImportedPeriod>[];
  for (final period in found) {
    if (periods.isNotEmpty && periods.last.start == period.start) {
      // The same start twice: keep the one that knows its end.
      if (periods.last.end == null) periods.last = period;
      continue;
    }
    periods.add(period);
  }
  return PeriodCsvResult(
    periods: periods,
    skipped: skipped,
    error: periods.isEmpty ? 'No periods found in this file.' : null,
  );
}

/// Consecutive bleeding days are one period. A single missing day in between
/// does not start another.
List<ImportedPeriod> _groupDays(Set<DateTime> days) {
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

final _yearFirst = RegExp(r'^(\d{4})[-/.](\d{1,2})[-/.](\d{1,2})(?:[T ].*)?$');
final _yearLast = RegExp(r'^(\d{1,2})[-/.](\d{1,2})[-/.](\d{4})(?:[T ,].*)?$');
final _named = RegExp(
  r'^(?:[a-z]+,? )?(?:(\d{1,2})[ -]([a-z]{3,})|([a-z]{3,}) (\d{1,2}),?)[ -,]+(\d{4})',
  caseSensitive: false,
);
const _monthNames = [
  'jan', 'feb', 'mar', 'apr', 'may', 'jun', //
  'jul', 'aug', 'sep', 'oct', 'nov', 'dec',
];

/// Null when dates like 03/04/2026 appear and nothing settles their order.
DateOrder? _detectOrder(List<String> dates) {
  var ambiguous = false, dayFirst = false, monthFirst = false;
  for (final date in dates) {
    final match = _yearLast.firstMatch(date);
    if (match == null) continue;
    final a = int.parse(match.group(1)!), b = int.parse(match.group(2)!);
    if (a > 12) {
      dayFirst = true;
    } else if (b > 12) {
      monthFirst = true;
    } else if (a != b) {
      ambiguous = true;
    }
  }
  if (dayFirst && !monthFirst) return DateOrder.dayFirst;
  if (monthFirst && !dayFirst) return DateOrder.monthFirst;
  return ambiguous || dayFirst ? null : DateOrder.dayFirst;
}

DateTime? _parseDate(String text, DateOrder order) {
  DateTime? valid(int year, int month, int day) {
    final date = DateTime(year, month, day);
    // DateTime rolls 31 February over; that is an error here, not a date.
    return date.year == year && date.month == month && date.day == day
        ? date
        : null;
  }

  var match = _yearFirst.firstMatch(text);
  if (match != null) {
    return valid(
      int.parse(match.group(1)!),
      int.parse(match.group(2)!),
      int.parse(match.group(3)!),
    );
  }
  match = _yearLast.firstMatch(text);
  if (match != null) {
    final a = int.parse(match.group(1)!), b = int.parse(match.group(2)!);
    final year = int.parse(match.group(3)!);
    return order == DateOrder.dayFirst ? valid(year, b, a) : valid(year, a, b);
  }
  match = _named.firstMatch(text);
  if (match != null) {
    final name = (match.group(2) ?? match.group(3)!).toLowerCase();
    final month = _monthNames.indexOf(name.substring(0, 3)) + 1;
    final day = int.parse(match.group(1) ?? match.group(4)!);
    if (month > 0) return valid(int.parse(match.group(5)!), month, day);
  }
  return null;
}

/// The cells of every non-empty row, for readers of other apps' files that
/// need to fix up a header before [parsePeriodCsv] reads it.
List<List<String>> parseCsvRows(String text) => [
  for (final row in _parseRows(
    text.startsWith('\uFEFF') ? text.substring(1) : text,
  ))
    row.cells,
];

class _Row {
  const _Row(this.line, this.cells);
  final int line;
  final List<String> cells;
}

/// RFC 4180 rows, separated by comma, semicolon or tab, whichever the first
/// line uses most.
List<_Row> _parseRows(String text) {
  final firstLine = text.split(RegExp(r'[\r\n]')).first;
  var separator = ',';
  for (final candidate in const [';', '\t']) {
    if (candidate.allMatches(firstLine).length >
        separator.allMatches(firstLine).length) {
      separator = candidate;
    }
  }
  final rows = <_Row>[];
  var cells = <String>[], cell = StringBuffer();
  var quoted = false, line = 1, rowLine = 1;

  void endCell() {
    var value = cell.toString().trim();
    // CycleCare's export guards spreadsheets with a leading apostrophe.
    if (value.startsWith("'")) value = value.substring(1);
    cells.add(value);
    cell = StringBuffer();
  }

  void endRow() {
    endCell();
    if (cells.length > 1 || cells.single.isNotEmpty) {
      rows.add(_Row(rowLine, cells));
    }
    cells = [];
  }

  for (var i = 0; i < text.length; i++) {
    final char = text[i];
    if (quoted) {
      if (char == '"') {
        if (i + 1 < text.length && text[i + 1] == '"') {
          cell.write('"');
          i++;
        } else {
          quoted = false;
        }
      } else {
        if (char == '\n') line++;
        cell.write(char);
      }
    } else if (char == '"') {
      quoted = true;
    } else if (char == separator) {
      endCell();
    } else if (char == '\n') {
      endRow();
      line++;
      rowLine = line;
    } else if (char != '\r') {
      cell.write(char);
    }
  }
  if (cell.isNotEmpty || cells.isNotEmpty) endRow();
  return rows;
}
