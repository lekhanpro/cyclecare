import '../../../core/utils/calendar_day.dart';
import '../../tracking/domain/cycle_models.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Premenstrual check-in
//
// Eight plain questions in the app's own words, 0 to 4, rated on the day.
// Ratings made on the day are far more reliable than remembering (Eisenlohr-
// Moul 2017, PMC5205545). This is not a published questionnaire and does not
// copy the items, names or scoring rules of one: those need their owners'
// permission. It compares two averages and never names a condition.
// ─────────────────────────────────────────────────────────────────────────────

enum CheckInItem {
  low('Feeling low', 'Low mood', 'sad'),
  worry('Worried or tense', 'Worry', 'worried'),
  irritable('Irritable or snappy', 'Irritability', 'irritable'),
  shifts('Feelings changing fast', 'Fast mood changes', 'mood_swings'),
  interest('Less interest in things', 'Less interest', 'indifferent'),
  sleep('Trouble with sleep', 'Sleep trouble', 'poor_sleep'),
  body('Body symptoms', 'Body symptoms', 'body_aches'),
  impact(
    'Got in the way of my day',
    'Effect on your day',
    'some_activities_harder',
  );

  const CheckInItem(this.prompt, this.noun, this.symbol);
  final String prompt;
  final String noun;

  /// By `AppSymbol` name.
  final String symbol;
}

const checkInScale = ['Not at all', 'A little', 'Some', 'A lot', 'Extremely'];

/// Ratings for one day. Items not answered are absent, never 0.
class CheckIn {
  const CheckIn(this.date, this.ratings);
  final DateTime date;
  final Map<CheckInItem, int> ratings;

  static CheckIn? tryParse(String day, Object? json) {
    final date = DateTime.tryParse(day);
    if (date == null || json is! Map) return null;
    final ratings = <CheckInItem, int>{
      for (final item in CheckInItem.values)
        if (json[item.name] case final int value when value >= 0 && value <= 4)
          item: value,
    };
    return ratings.isEmpty ? null : CheckIn(calendarDay(date), ratings);
  }

  Map<String, int> toJson() => {
    for (final MapEntry(:key, :value) in ratings.entries) key.name: value,
  };
}

class CheckInComparison {
  const CheckInComparison(
    this.item,
    this.before,
    this.after,
    this.higherBefore,
  );
  final CheckInItem item;

  /// Mean of the usable cycles' averages, 0 to 4.
  final double before;
  final double after;

  /// Cycles where the week before averaged higher than the week after.
  final int higherBefore;

  bool get clearlyHigherBefore => before - after >= 1;
}

class CheckInReport {
  const CheckInReport({
    required this.usableCycles,
    required this.items,
    required this.ratedBefore,
    required this.ratedAfter,
  });

  /// Periods with at least [minDays] rated days in both weeks.
  final int usableCycles;
  final List<CheckInComparison> items;

  /// Rated days behind the averages, of 7 per usable cycle.
  final int ratedBefore;
  final int ratedAfter;

  static const minDays = 3;
  static const minCycles = 2;

  bool get ready => usableCycles >= minCycles;

  String get coverage =>
      'Based on $usableCycles ${usableCycles == 1 ? 'cycle' : 'cycles'}: '
      '$ratedBefore of ${usableCycles * 7} days rated before a period and '
      '$ratedAfter of ${usableCycles * 7} after.';

  String sentence(CheckInComparison c) =>
      'In ${c.higherBefore} of $usableCycles cycles, '
      '${c.item.noun.toLowerCase()} was rated higher in the week before a '
      'period (average ${c.before.toStringAsFixed(1)}) than the week after '
      'it (${c.after.toStringAsFixed(1)}).';
}

/// Compares the 7 days before each recorded period with the 7 days after its
/// bleeding ended. When no end was recorded, the week after starts on day 8.
/// Days are only used when they were rated.
CheckInReport compareCheckIns(
  List<CheckIn> checkIns,
  List<CycleEvent> periods,
) {
  final byDay = {for (final c in checkIns) calendarDay(c.date): c};
  final sorted = [...periods]
    ..sort((a, b) => a.startDate.compareTo(b.startDate));

  final before = {for (final i in CheckInItem.values) i: <double>[]};
  final after = {for (final i in CheckInItem.values) i: <double>[]};
  final higher = {for (final i in CheckInItem.values) i: 0};
  var usable = 0, ratedBefore = 0, ratedAfter = 0;

  for (final (index, period) in sorted.indexed) {
    final start = calendarDay(period.startDate);
    final end = period.endDate == null
        ? addCalendarDays(start, 6)
        : calendarDay(period.endDate!);
    final next = index + 1 < sorted.length
        ? calendarDay(sorted[index + 1].startDate)
        : null;
    final weekBefore = [
      for (var d = 7; d >= 1; d--) ?byDay[addCalendarDays(start, -d)],
    ];
    final weekAfter = [
      for (var d = 1; d <= 7; d++)
        // A very short cycle must not count the next week before as after.
        if (next == null ||
            calendarDaysBetween(addCalendarDays(end, d), next) > 7)
          ?byDay[addCalendarDays(end, d)],
    ];
    if (weekBefore.length < CheckInReport.minDays ||
        weekAfter.length < CheckInReport.minDays) {
      continue;
    }
    usable++;
    ratedBefore += weekBefore.length;
    ratedAfter += weekAfter.length;
    for (final item in CheckInItem.values) {
      final b = _mean(weekBefore, item), a = _mean(weekAfter, item);
      if (b == null || a == null) continue;
      before[item]!.add(b);
      after[item]!.add(a);
      if (b > a) higher[item] = higher[item]! + 1;
    }
  }

  double average(List<double> values) =>
      values.reduce((a, b) => a + b) / values.length;
  return CheckInReport(
    usableCycles: usable,
    ratedBefore: ratedBefore,
    ratedAfter: ratedAfter,
    items: [
      for (final item in CheckInItem.values)
        // Only items rated in every usable cycle, so "2 of 2" is true.
        if (usable > 0 && before[item]!.length == usable)
          CheckInComparison(
            item,
            average(before[item]!),
            average(after[item]!),
            higher[item]!,
          ),
    ],
  );
}

double? _mean(List<CheckIn> days, CheckInItem item) {
  final values = [for (final day in days) ?day.ratings[item]];
  if (values.length < CheckInReport.minDays) return null;
  return values.reduce((a, b) => a + b) / values.length;
}
