import '../../../core/utils/calendar_day.dart';
import 'cycle_models.dart';
import 'history_import.dart';
import 'period_csv_import.dart';

// ─────────────────────────────────────────────────────────────────────────────
// What importing a file would do next to what is recorded
//
// Nothing recorded is changed without the person choosing "use theirs", and
// even then only the clashes listed here. Pure.
// ─────────────────────────────────────────────────────────────────────────────

/// The day fields an import may fill.
const historyImportFields = ['flow', 'temperatureCelsius', 'cervicalMucus'];

/// Day details are brought in for this many days back from today. Periods
/// come from every year. Writing a day is one save, so this keeps an import
/// to seconds on a phone.
const int historyDetailDays = 400;

Object? importedValue(ImportedDay day, String field) => switch (field) {
  'flow' => day.flow,
  'temperatureCelsius' => day.temperatureCelsius,
  'cervicalMucus' => day.cervicalMucus,
  _ => null,
};

Object? recordedValue(DailyLog log, String field) => switch (field) {
  'flow' => log.flow,
  'temperatureCelsius' => log.temperatureCelsius,
  'cervicalMucus' =>
    (log.cervicalMucus?.trim().isEmpty ?? true) ? null : log.cervicalMucus,
  _ => null,
};

class DayValue {
  const DayValue(this.day, this.field, this.value, {this.mine});
  final DateTime day;
  final String field;

  /// The file's value.
  final Object value;

  /// What is recorded, for a clash.
  final Object? mine;
}

class PeriodClash {
  const PeriodClash(this.theirs, this.mine);
  final ImportedPeriod theirs;
  final CycleEvent mine;
}

class HistoryPlan {
  HistoryPlan(
    HistoryFile file, {
    required List<CycleEvent> periods,
    required List<DailyLog> logs,
    required DateTime today,
  }) {
    for (final period in file.periods) {
      final overlapping = [
        for (final recorded in periods)
          if (_overlaps(period, recorded)) recorded,
      ];
      if (overlapping.isEmpty) {
        newPeriods.add(period);
      } else if (overlapping.length == 1 &&
          !_same(period, overlapping.single)) {
        periodClashes.add(PeriodClash(period, overlapping.single));
      } else {
        samePeriods++;
      }
    }

    final byDay = {for (final log in logs) calendarDay(log.date): log};
    final from = addCalendarDays(calendarDay(today), -historyDetailDays);
    for (final day in file.days) {
      if (day.date.isBefore(from)) {
        daysTooOld++;
        continue;
      }
      final log = byDay[day.date];
      for (final field in historyImportFields) {
        final theirs = importedValue(day, field);
        if (theirs == null) continue;
        final mine = log == null ? null : recordedValue(log, field);
        if (mine == null) {
          newValues.add(DayValue(day.date, field, theirs));
        } else if (_equal(mine, theirs)) {
          sameValues++;
        } else {
          valueClashes.add(DayValue(day.date, field, theirs, mine: mine));
        }
      }
    }
  }

  final newPeriods = <ImportedPeriod>[];
  final periodClashes = <PeriodClash>[];

  /// Already recorded the same way, or overlapping more than one recorded
  /// period. Left as recorded.
  int samePeriods = 0;

  final newValues = <DayValue>[];
  final valueClashes = <DayValue>[];
  int sameValues = 0;

  /// Days with details older than [historyDetailDays], not brought in.
  int daysTooOld = 0;

  /// Bleeds in the file that began after [since], the day a pregnancy ended.
  /// Whether they were periods is for the person to say.
  List<ImportedPeriod> bleedsAfter(DateTime since, {required bool useTheirs}) =>
      [
        for (final period in newPeriods)
          if (period.start.isAfter(since)) period,
        if (useTheirs)
          for (final clash in periodClashes)
            if (clash.theirs.start.isAfter(since) &&
                !clash.mine.startDate.isAfter(since))
              clash.theirs,
      ]..sort((a, b) => a.start.compareTo(b.start));

  int get clashes => periodClashes.length + valueClashes.length;

  /// How many changes importing makes, with or without the clashes.
  int changes({required bool useTheirs}) =>
      newPeriods.length + newValues.length + (useTheirs ? clashes : 0);

  static bool _equal(Object a, Object b) =>
      a is double && b is double ? (a - b).abs() < 0.005 : a == b;

  static bool _same(ImportedPeriod p, CycleEvent r) =>
      calendarDay(r.startDate) == p.start &&
      (p.end == null || r.endDate == null || calendarDay(r.endDate!) == p.end);

  /// A day either side: two apps rarely agree on the exact first day.
  static bool _overlaps(ImportedPeriod period, CycleEvent recorded) {
    final end = period.end ?? period.start;
    final from = calendarDay(recorded.startDate);
    final to = calendarDay(recorded.endDate ?? recorded.startDate);
    return calendarDaysBetween(end, from) <= 1 &&
        calendarDaysBetween(to, period.start) <= 1;
  }
}
