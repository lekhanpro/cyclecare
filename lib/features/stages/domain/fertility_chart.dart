import 'dart:math' as math;

import '../../../core/utils/calendar_day.dart';
import '../../tracking/domain/cycle_models.dart';
import '../../tracking/domain/ovulation_signals.dart';

// A fertility chart, one cycle at a time.
//
// The temperature shift and cover line use the rule already in
// ovulation_signals.dart ([sustainedTemperatureRise]): three undisturbed
// readings in a row, each at least 0.1 °C above the highest of the six before
// them. The cover line is drawn on that highest of six. Neither confirms
// ovulation, and neither is a contraception rule.

/// One cycle day with anything recorded.
class FertilityChartDay {
  const FertilityChartDay({
    required this.cycleDay,
    required this.date,
    this.celsius,
    this.undisturbed = false,
    this.lh,
    this.mucus,
    this.intimacy = false,
  });

  final int cycleDay;
  final DateTime date;
  final double? celsius;

  /// Taken in usual conditions. Only these can make a shift.
  final bool undisturbed;

  /// The ovulation test result as logged; "Not taken" is left out.
  final String? lh;
  final String? mucus;

  /// Partnered intimacy logged that day.
  final bool intimacy;

  /// Read the same way as [isPositiveLhTest].
  bool get lhPositive => (lh ?? '').trim().toLowerCase() == 'positive';

  bool get isEmpty =>
      celsius == null && lh == null && mucus == null && !intimacy;

  /// The day in words, for the list and for screen readers.
  String describe({bool fahrenheit = false}) => [
    if (celsius != null)
      fahrenheit
          ? '${(celsius! * 9 / 5 + 32).toStringAsFixed(1)} °F'
          : '${celsius!.toStringAsFixed(2)} °C',
    if (celsius != null && !undisturbed) 'unusual conditions or not noted',
    if (lh != null) 'ovulation test ${lh!.toLowerCase()}',
    if (mucus != null) '${mucus!.toLowerCase()} mucus',
    if (intimacy) 'sex',
  ].join(', ');
}

/// One cycle on the chart.
class FertilityChartCycle {
  const FertilityChartCycle({
    required this.start,
    required this.length,
    required this.complete,
    required this.days,
    this.coverline,
    this.shiftStart,
  });

  /// First day of the period that began the cycle.
  final DateTime start;

  /// Days from [start] to the day before the next period, or to today for
  /// the cycle in progress.
  final int length;

  /// A later period has been recorded.
  final bool complete;

  /// Days with something recorded, oldest first.
  final List<FertilityChartDay> days;

  /// Highest of the six readings before a sustained rise. Null without one.
  final double? coverline;

  /// Cycle day of the first of the three higher readings.
  final int? shiftStart;

  bool get hasShift => shiftStart != null;

  /// The three readings that make the shift.
  Set<int> get shiftDays => shiftStart == null
      ? const {}
      : {for (var i = 0; i < 3; i++) shiftStart! + i};

  /// The last low day: where the rule places a possible ovulation.
  int? get lastLowDay => shiftStart == null ? null : shiftStart! - 1;

  DateTime get end => addCalendarDays(start, length - 1);

  bool get isEmpty => days.isEmpty;

  ({double low, double high})? get temperatureRange {
    final values = [
      for (final d in days)
        if (d.celsius != null) d.celsius!,
    ];
    if (values.isEmpty) return null;
    var low = values.reduce(math.min);
    var high = values.reduce(math.max);
    if (coverline != null) {
      low = math.min(low, coverline!);
      high = math.max(high, coverline!);
    }
    return (low: low - 0.1, high: high + 0.1);
  }
}

/// Every cycle from the first recorded period to today, oldest first.
List<FertilityChartCycle> buildFertilityCycles({
  required List<CycleEvent> periods,
  required List<DailyLog> logs,
  required DateTime today,
  int maxCycles = 24,
}) {
  final day0 = calendarDay(today);
  final starts = {
    for (final p in periods)
      if (!calendarDay(p.startDate).isAfter(day0)) calendarDay(p.startDate),
  }.toList()..sort();
  if (starts.isEmpty) return const [];
  final recent = starts.length > maxCycles
      ? starts.sublist(starts.length - maxCycles)
      : starts;

  final byDay = <DateTime, DailyLog>{
    for (final log in logs) calendarDay(log.date): log,
  };

  final cycles = <FertilityChartCycle>[];
  for (var i = 0; i < recent.length; i++) {
    final start = recent[i];
    final complete = i + 1 < recent.length;
    final last = complete ? addCalendarDays(recent[i + 1], -1) : day0;
    final length = calendarDaysBetween(start, last) + 1;
    final days = <FertilityChartDay>[];
    final readings = <DateTime, double>{};
    for (var d = 0; d < length; d++) {
      final date = addCalendarDays(start, d);
      final log = byDay[date];
      if (log == null) continue;
      final lh =
          log.ovulationTest == null ||
              log.ovulationTest == 'Not taken' ||
              log.ovulationTest!.trim().isEmpty
          ? null
          : log.ovulationTest;
      final day = FertilityChartDay(
        cycleDay: d + 1,
        date: date,
        celsius: log.temperatureCelsius,
        undisturbed: isUndisturbedReading(log),
        lh: lh,
        mucus: log.cervicalMucus,
        intimacy: log.intimacy == 'Partnered',
      );
      if (day.isEmpty) continue;
      days.add(day);
      if (day.undisturbed) readings[date] = log.temperatureCelsius!;
    }
    final rise = sustainedTemperatureRise(readings);
    double? coverline;
    int? shiftStart;
    if (rise != null) {
      final before = [
        for (final d in readings.keys.toList()..sort())
          if (d.isBefore(rise)) d,
      ];
      final six = before.sublist(math.max(0, before.length - 6));
      coverline = six.map((d) => readings[d]!).reduce(math.max);
      shiftStart = calendarDaysBetween(start, rise) + 1;
    }
    cycles.add(
      FertilityChartCycle(
        start: start,
        length: length,
        complete: complete,
        days: days,
        coverline: coverline,
        shiftStart: shiftStart,
      ),
    );
  }
  return cycles;
}

/// Mucus from driest to wettest, for the height of a bar.
const List<String> mucusOrder = [
  'Dry',
  'Sticky',
  'Creamy',
  'Watery',
  'Egg-white',
];

int mucusRank(String? mucus) {
  if (mucus == null) return 0;
  final i = mucusOrder.indexOf(mucus);
  return i < 0 ? 1 : i + 1;
}

/// The words under a chart: what was seen, never what it proves.
List<String> chartReading(FertilityChartCycle cycle) {
  final readings = cycle.days.where((d) => d.celsius != null).length;
  final positives = [
    for (final d in cycle.days)
      if (d.lhPositive) d.cycleDay,
  ];
  return [
    if (readings == 0)
      'No temperatures recorded in this cycle.'
    else if (cycle.hasShift)
      'Your temperature rose and stayed up from day ${cycle.shiftStart}. '
          'A rise like this often follows ovulation. It does not confirm it.'
    else
      'No sustained rise yet. It needs three readings in a row above the '
          'six before, taken in usual conditions.',
    if (positives.isNotEmpty)
      'Positive ovulation test on day ${positives.first}'
          '${positives.length > 1 ? ' and ${positives.length - 1} more' : ''}.',
  ];
}
