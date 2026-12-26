import '../../../core/utils/calendar_day.dart';
import '../../tracking/domain/cycle_models.dart';
import '../../tracking/domain/hydration.dart' show maxDailyWaterMl;
import '../../tracking/domain/period_editing.dart' show kPeriodGapDays;
import 'phone_record.dart';

// ─────────────────────────────────────────────────────────────────────────────
// From records to days
//
// Works out what the records say about each day, in the words of the log.
//
//  • Two apps often hold the same night, walk or glass of water. Where two
//    records cover the same time, one is counted.
//  • An answer CycleCare has no word for is left out, never guessed: an
//    "unusual" mucus, or a "high" ovulation test, which is about oestrogen and
//    is not a positive one.
//  • Body and skin temperature are not basal temperature. Body temperature is
//    shown for what it is and stays out of the log, the chart and every
//    estimate.
//  • Health Connect says that there was sexual activity, not whether it was
//    with somebody, so that is shown and not filled in either.
// ─────────────────────────────────────────────────────────────────────────────

/// What one app said about one field of a day.
class PhoneValue {
  const PhoneValue(this.value, this.source);

  /// In the form [DailyLog.toJson] uses. Movement is a map of two fields.
  final Object value;
  final String source;
}

/// The fields of the log this feature can fill. Movement is one, because half
/// of somebody's own answer and half of a watch's is nobody's answer.
const phoneFields = [
  'flow',
  'temperatureCelsius',
  'cervicalMucus',
  'ovulationTest',
  'sleepHours',
  'waterMl',
  'weightKg',
  'exercise',
];

/// Days of bleeding in a row, from other apps.
class PhonePeriod {
  const PhonePeriod({
    required this.first,
    required this.last,
    required this.stated,
    required this.source,
    this.flow,
  });

  final DateTime first;
  final DateTime last;

  /// An app said this is a period. Otherwise it is only worked out from flow.
  final bool stated;
  final FlowIntensity? flow;
  final String source;
}

class PhoneDays {
  const PhoneDays({
    this.fields = const {},
    this.bleeding = const {},
    this.bodyTemperature = const {},
    this.sexualActivity = const {},
  });

  /// By [dayKey], then by field.
  final Map<String, Map<String, PhoneValue>> fields;

  /// Every day an app says there was bleeding, by [dayKey].
  final Map<String, ({bool stated, FlowIntensity? flow, String source})>
  bleeding;

  /// Degrees Celsius. Never basal.
  final Map<String, PhoneValue> bodyTemperature;

  /// "Protected", "Unprotected" or nothing more than that it was recorded.
  final Map<String, PhoneValue> sexualActivity;

  factory PhoneDays.of(Iterable<PhoneRecord> records, {DateTime? today}) {
    final byDay = <String, Map<PhoneKind, List<PhoneRecord>>>{};
    final bleeding =
        <String, ({bool stated, FlowIntensity? flow, String source})>{};
    bool future(DateTime day) =>
        today != null && calendarDaysBetween(today, day) > 0;

    void bled(DateTime day, PhoneRecord record, FlowIntensity? flow) {
      final before = bleeding[dayKey(day)];
      bleeding[dayKey(day)] = (
        stated: record.kind == PhoneKind.period || (before?.stated ?? false),
        flow: _more(before?.flow, flow),
        source: _sources([?before?.source, record.source]),
      );
    }

    for (final record in records) {
      if (record.kind == PhoneKind.period) {
        for (final day in calendarDayRange(record.firstDay, record.lastDay)) {
          if (!future(day)) bled(day, record, null);
        }
        continue;
      }
      final day = record.day;
      if (future(day)) continue;
      if (record.kind == PhoneKind.flow) bled(day, record, _flow(record));
      ((byDay[dayKey(day)] ??= {})[record.kind] ??= []).add(record);
    }

    final fields = <String, Map<String, PhoneValue>>{};
    final body = <String, PhoneValue>{};
    final sex = <String, PhoneValue>{};
    for (final MapEntry(key: day, value: kinds) in byDay.entries) {
      final found = <String, PhoneValue>{};
      for (final MapEntry(key: kind, value: all) in kinds.entries) {
        final list = _once(all);
        switch (kind) {
          case PhoneKind.flow:
            _best(found, 'flow', list, (r) => _flow(r)?.name, _flowOrder);
          case PhoneKind.cervicalMucus:
            // The day is described by the most fertile look of it, the usual
            // rule in fertility awareness charting.
            _best(found, 'cervicalMucus', list, _mucus, _mucusOrder);
          case PhoneKind.ovulationTest:
            _best(found, 'ovulationTest', list, _test, _testOrder);
          case PhoneKind.basalTemperature:
            // The first of the day: basal means before getting up.
            final first = _readings(list, 34, 43).firstOrNull;
            if (first != null) {
              found['temperatureCelsius'] = PhoneValue(
                _round(first.value, 2),
                first.source,
              );
            }
          case PhoneKind.weight:
            final last = _readings(list, 20, 350).lastOrNull;
            if (last != null) {
              found['weightKg'] = PhoneValue(
                _round(last.value, 1),
                last.source,
              );
            }
          case PhoneKind.sleep:
            final nights = _apart(list, (r) => r.value);
            final hours = nights.fold(0.0, (sum, r) => sum + r.value) / 3600000;
            if (hours > 0 && hours <= 24) {
              found['sleepHours'] = PhoneValue(
                _round(hours, 2),
                _sources(nights.map((r) => r.source)),
              );
            }
          case PhoneKind.exercise:
            final sessions = _apart(
              list,
              (r) => (r.end - r.start).toDouble(),
            );
            final minutes =
                sessions.fold(0, (sum, r) => sum + r.end - r.start) ~/ 60000;
            if (minutes > 0 && minutes <= 1440) {
              found['exercise'] = PhoneValue({
                'exerciseType': [
                  ...{for (final r in sessions) _exercise(r.value.round())},
                ],
                'exerciseMinutes': minutes,
              }, _sources(sessions.map((r) => r.source)));
            }
          case PhoneKind.hydration:
            final ml = list.fold(0.0, (sum, r) => sum + r.value).round();
            if (ml > 0) {
              found['waterMl'] = PhoneValue(
                ml > maxDailyWaterMl ? maxDailyWaterMl : ml,
                _sources(list.map((r) => r.source)),
              );
            }
          case PhoneKind.bodyTemperature:
            final last = _readings(list, 30, 45).lastOrNull;
            if (last != null) {
              body[day] = PhoneValue(_round(last.value, 1), last.source);
            }
          case PhoneKind.sexualActivity:
            final known = {for (final r in list) r.value.round()};
            sex[day] = PhoneValue(
              known.length > 1
                  ? ''
                  : const {1: 'Protected', 2: 'Unprotected'}[known.first] ?? '',
              _sources(list.map((r) => r.source)),
            );
          case PhoneKind.period:
            break;
        }
      }
      if (found.isNotEmpty) fields[day] = found;
    }
    return PhoneDays(
      fields: fields,
      bleeding: bleeding,
      bodyTemperature: body,
      sexualActivity: sex,
    );
  }

  /// Runs of bleeding, oldest first, without the days in [except].
  List<PhonePeriod> periods({Set<String> except = const {}}) {
    final days = [
      for (final key in bleeding.keys)
        if (!except.contains(key)) key,
    ]..sort();
    final runs = <PhonePeriod>[];
    for (final key in days) {
      final day = dayOfKey(key)!;
      final said = bleeding[key]!;
      final last = runs.lastOrNull;
      if (last != null &&
          calendarDaysBetween(last.last, day) - 1 <= kPeriodGapDays) {
        runs.last = PhonePeriod(
          first: last.first,
          last: day,
          stated: last.stated || said.stated,
          flow: _more(last.flow, said.flow),
          source: _sources([last.source, said.source]),
        );
      } else {
        runs.add(
          PhonePeriod(
            first: day,
            last: day,
            stated: said.stated,
            flow: said.flow,
            source: said.source,
          ),
        );
      }
    }
    return runs;
  }
}

FlowIntensity? _more(FlowIntensity? a, FlowIntensity? b) =>
    a == null || (b != null && b.intensity > a.intensity) ? b : a;

/// "Oura, Samsung Health". Each once, in the order met.
String _sources(Iterable<String> sources) =>
    {for (final source in sources) ...source.split(', ')}.join(', ');

/// One copy of a record two apps passed on to each other.
List<PhoneRecord> _once(List<PhoneRecord> records) {
  final seen = <(int, int, double)>{};
  return [
    for (final record in [...records]..sort((a, b) => a.start - b.start))
      if (seen.add((record.start, record.end, record.value))) record,
  ];
}

/// Records that do not overlap, keeping the one that says [most].
List<PhoneRecord> _apart(
  List<PhoneRecord> records,
  double Function(PhoneRecord record) most,
) {
  final kept = <PhoneRecord>[];
  for (final record in [...records]..sort((a, b) => most(b).compareTo(most(a)))) {
    if (kept.every((k) => record.end <= k.start || record.start >= k.end)) {
      kept.add(record);
    }
  }
  return kept..sort((a, b) => a.start - b.start);
}

Iterable<PhoneRecord> _readings(
  List<PhoneRecord> records,
  double low,
  double high,
) => records.where((r) => r.value >= low && r.value <= high);

void _best(
  Map<String, PhoneValue> into,
  String field,
  List<PhoneRecord> records,
  String? Function(PhoneRecord record) read,
  List<String> order,
) {
  PhoneValue? best;
  for (final record in records) {
    final value = read(record);
    if (value == null) continue;
    if (best == null ||
        order.indexOf(value) > order.indexOf(best.value as String)) {
      best = PhoneValue(value, record.source);
    }
  }
  if (best != null) into[field] = best;
}

double _round(double value, int decimals) =>
    double.parse(value.toStringAsFixed(decimals));

// The numbers below are the constants of the Health Connect record classes.

FlowIntensity? _flow(PhoneRecord record) => switch (record.value.round()) {
  1 => FlowIntensity.light,
  2 => FlowIntensity.medium,
  3 => FlowIntensity.heavy,
  _ => null,
};
const _flowOrder = ['light', 'medium', 'heavy'];

String? _mucus(PhoneRecord record) => switch (record.value.round()) {
  1 => 'Dry',
  2 => 'Sticky',
  3 => 'Creamy',
  4 => 'Watery',
  5 => 'Egg-white',
  _ => null,
};
const _mucusOrder = ['Dry', 'Sticky', 'Creamy', 'Watery', 'Egg-white'];

String? _test(PhoneRecord record) => switch (record.value.round()) {
  0 => 'Unclear',
  1 => 'Positive',
  3 => 'Negative',
  _ => null,
};
const _testOrder = ['Unclear', 'Negative', 'Positive'];

String _exercise(int type) => switch (type) {
  8 || 9 => 'Cycling',
  16 => 'Dancing',
  36 => 'HIIT',
  37 || 79 => 'Walking',
  48 => 'Pilates',
  56 || 57 => 'Running',
  13 || 70 || 81 => 'Strength',
  73 || 74 => 'Swimming',
  83 => 'Yoga',
  _ => 'Other',
};
