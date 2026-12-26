import '../../../core/utils/calendar_day.dart';
import '../../tracking/domain/cycle_models.dart';
import 'phone_merge.dart';
import 'phone_record.dart';

/// One record to put in Health Connect, under an id of our own so that writing
/// it again replaces it.
class PhoneEntry {
  const PhoneEntry({
    required this.id,
    required this.kind,
    required this.stamp,
    required this.start,
    this.end,
    this.value = 0,
  });

  final String id;
  final PhoneKind kind;

  /// What it says. The record is written again only when this changes.
  final String stamp;
  final DateTime start;
  final DateTime? end;
  final double value;

  Map<String, Object?> toBridge(int version) => {
    'clientId': id,
    'version': version,
    'kind': kind.name,
    'start': start.millisecondsSinceEpoch,
    'startOffset': start.timeZoneOffset.inSeconds,
    if (end case final end?) ...{
      'end': end.millisecondsSinceEpoch,
      'endOffset': end.timeZoneOffset.inSeconds,
    },
    'value': value,
  };
}

/// The person's own records, as Health Connect should hold them.
///
/// Leaves out everything that was read from there, so nothing goes round in a
/// circle. Water of a day that holds any reading is left out even after the
/// person changed it: the total would count the other app's glasses twice.
///
/// Health Connect wants a time where the log has only a day: flow is put at
/// noon, a basal temperature at seven in the morning, water across the day.
List<PhoneEntry> phoneEntries(
  Set<PhoneWrite> on, {
  required List<DailyLog> logs,
  required List<CycleEvent> periods,
  required Map<String, PhoneMark> marks,
  required DateTime now,
}) {
  final today = calendarDay(now);
  DateTime capped(DateTime time) => time.isAfter(now) ? now : time;
  bool own(DateTime day, String field) =>
      marks[fieldMark(day, field)]?.theirs ?? true;

  final entries = <PhoneEntry>[];
  if (on.contains(PhoneWrite.menstruation)) {
    for (final period in periods) {
      final first = calendarDay(period.startDate);
      final last = period.lastRecordedDay;
      if (!(marks[periodMark(period.id)]?.theirs ?? true) ||
          first.isAfter(today) ||
          // More than Health Connect takes for one period.
          calendarDaysBetween(first, last) > 30) {
        continue;
      }
      final open = !last.isBefore(today);
      entries.add(
        PhoneEntry(
          id: 'cc-period-${period.id}',
          kind: PhoneKind.period,
          stamp: '${dayKey(first)} ${dayKey(last)}${open ? ' open' : ''}',
          start: first,
          end: capped(addCalendarDays(last, 1)),
        ),
      );
    }
  }
  bool inPeriod(DateTime day) => periods.any((period) => period.covers(day));
  for (final log in logs) {
    final day = calendarDay(log.date);
    final key = dayKey(day);
    if (day.isAfter(today)) continue;
    // There is no "spotting" flow over there, and bleeding outside a period, in
    // a pregnancy for example, is not menstruation.
    final flow = switch (log.flow) {
      FlowIntensity.light => 1,
      FlowIntensity.medium => 2,
      FlowIntensity.heavy || FlowIntensity.veryHeavy => 3,
      _ => null,
    };
    if (on.contains(PhoneWrite.menstruation) &&
        flow != null &&
        own(day, 'flow') &&
        inPeriod(day)) {
      entries.add(
        PhoneEntry(
          id: 'cc-flow-$key',
          kind: PhoneKind.flow,
          stamp: '$flow',
          start: capped(DateTime(day.year, day.month, day.day, 12)),
          value: flow.toDouble(),
        ),
      );
    }
    final temperature = log.temperatureCelsius;
    if (on.contains(PhoneWrite.basalTemperature) &&
        temperature != null &&
        own(day, 'temperatureCelsius')) {
      entries.add(
        PhoneEntry(
          id: 'cc-bbt-$key',
          kind: PhoneKind.basalTemperature,
          stamp: '$temperature',
          start: capped(DateTime(day.year, day.month, day.day, 7)),
          value: temperature,
        ),
      );
    }
    final water = log.waterMl;
    if (on.contains(PhoneWrite.hydration) &&
        water != null &&
        water > 0 &&
        !marks.containsKey(fieldMark(day, 'waterMl'))) {
      final open = day == today;
      entries.add(
        PhoneEntry(
          id: 'cc-water-$key',
          kind: PhoneKind.hydration,
          stamp: '$water${open ? ' open' : ''}',
          start: day,
          end: capped(addCalendarDays(day, 1)),
          value: water.toDouble(),
        ),
      );
    }
  }
  // In the first moment of a day there is nothing to write yet.
  return [
    for (final entry in entries)
      if (entry.end?.isAfter(entry.start) ?? true) entry,
  ];
}

/// Which kind an id of ours belongs to, for taking it out again.
PhoneKind? kindOfEntry(String id) => switch (id.split('-').elementAtOrNull(1)) {
  'period' => PhoneKind.period,
  'flow' => PhoneKind.flow,
  'bbt' => PhoneKind.basalTemperature,
  'water' => PhoneKind.hydration,
  _ => null,
};

PhoneWrite? writeOfKind(PhoneKind kind) => switch (kind) {
  PhoneKind.period || PhoneKind.flow => PhoneWrite.menstruation,
  PhoneKind.basalTemperature => PhoneWrite.basalTemperature,
  PhoneKind.hydration => PhoneWrite.hydration,
  _ => null,
};
