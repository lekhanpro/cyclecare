import '../../../core/utils/calendar_day.dart';
import '../../tracking/domain/cycle_models.dart';
import '../../tracking/domain/cycle_report.dart';
import 'phone_merge.dart';

const _title = 'Read from other apps';

/// Says which entries of a report nobody typed. Names only what the report
/// itself shows: periods and flow always, fertility signs when they were chosen.
List<List<String>> _rows(
  Map<String, PhoneMark> marks,
  List<CycleEvent> periods, {
  required DateTime start,
  required DateTime end,
  required bool tests,
}) {
  bool within(DateTime day) =>
      calendarDaysBetween(start, day) >= 0 && calendarDaysBetween(day, end) >= 0;
  final rows = <(DateTime, List<String>)>[];
  for (final period in periods) {
    final mark = marks[periodMark(period.id)];
    if (mark == null || mark.theirs) continue;
    if (!within(period.lastRecordedDay)) continue;
    final last = period.lastRecordedDay;
    rows.add((
      period.startDate,
      [
        last == calendarDay(period.startDate)
            ? reportDay(last)
            : '${reportDay(period.startDate)} to ${reportDay(last)}',
        'Period',
        mark.source,
      ],
    ));
  }
  final byDay = <DateTime, Map<String, List<String>>>{};
  for (final MapEntry(:key, value: mark) in marks.entries) {
    final at = key.indexOf('|');
    final day = DateTime.tryParse(key.substring(0, at));
    final name = switch (key.substring(at + 1)) {
      'flow' => 'Flow',
      'temperatureCelsius' when tests => 'Basal temperature',
      'cervicalMucus' when tests => 'Mucus',
      'ovulationTest' when tests => 'LH test',
      _ => null,
    };
    if (mark.theirs || day == null || name == null || !within(day)) continue;
    ((byDay[calendarDay(day)] ??= {})[mark.source] ??= []).add(name);
  }
  for (final MapEntry(key: day, value: sources) in byDay.entries) {
    for (final MapEntry(key: source, value: names) in sources.entries) {
      rows.add((day, [reportDay(day), names.join(', '), source]));
    }
  }
  rows.sort((a, b) => a.$1.compareTo(b.$1));
  return [for (final (_, row) in rows) row];
}

CycleReport withPhoneSources(
  CycleReport report,
  Map<String, PhoneMark> marks,
  List<CycleEvent> periods, {
  required bool tests,
}) {
  final rows = _rows(
    marks,
    periods,
    start: report.start,
    end: report.end,
    tests: tests,
  );
  if (rows.isEmpty) return report;
  return CycleReport(
    start: report.start,
    end: report.end,
    created: report.created,
    name: report.name,
    sections: [
      ...report.sections,
      ReportSection(_title, [
        const ReportLines([
          'These were read from Health Connect and not typed by the person.',
        ]),
        ReportTable(const ['Date', 'What', 'From'], rows),
      ]),
    ],
  );
}

/// The same for the plain text, taken from the finished [report].
String phoneSourcesText(CycleReport report) {
  for (final section in report.sections) {
    if (section.title != _title) continue;
    return [
      '',
      _title.toUpperCase(),
      for (final block in section.blocks)
        if (block case ReportLines(:final lines))
          ...lines
        else if (block case ReportTable(:final rows))
          for (final row in rows) '${row[0]}: ${row[1]}, from ${row[2]}',
      '',
    ].join('\n');
  }
  return '';
}
