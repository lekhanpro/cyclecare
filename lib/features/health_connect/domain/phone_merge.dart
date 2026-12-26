import 'dart:convert';

import '../../../core/utils/calendar_day.dart';
import '../../tracking/domain/cycle_models.dart';
import '../../tracking/domain/daily_log_validator.dart';
import '../../tracking/domain/period_editing.dart';
import 'phone_days.dart';
import 'phone_record.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Putting what was read into the log
//
// A value is written only where the day has none. Each one leaves a
// [PhoneMark]: what was put there and where it came from. The mark is what
// keeps the rules:
//
//  • A field with a value and no mark was typed. It is never touched.
//  • A field that no longer says what the mark says was changed or cleared by
//    the person. It is theirs from then on, for good.
//  • A field that still says it follows Health Connect: a corrected record
//    changes it, a deleted one takes it out again.
//
// Pure: records, logs and marks in, logs and marks out.
// ─────────────────────────────────────────────────────────────────────────────

class PhoneMark {
  const PhoneMark(this.value, this.source, {this.theirs = false});

  /// What was put in the log. For a period, see [_core].
  final Object? value;
  final String source;

  /// The person has changed or cleared it since. Nothing is read into it again.
  final bool theirs;

  PhoneMark taken() => PhoneMark(value, source, theirs: true);

  bool says(Object? current) => jsonEncode(value) == jsonEncode(current);

  List<Object?> toJson() => [value, source, if (theirs) true];

  static PhoneMark? fromJson(Object? json) =>
      json is List && json.length >= 2 && json[1] is String
      ? PhoneMark(json[0], json[1] as String, theirs: json.length > 2)
      : null;
}

/// "2026-12-26|sleepHours", or "period|" and the id of the period.
String fieldMark(DateTime day, String field) => '${dayKey(day)}|$field';
String periodMark(String id) => 'period|$id';

class PhoneMerge {
  const PhoneMerge({
    required this.logs,
    required this.periods,
    required this.marks,
    required this.logsChanged,
    required this.periodsChanged,
    required this.marksChanged,
  });

  /// Newest first, as they are stored.
  final List<DailyLog> logs;
  final List<CycleEvent> periods;
  final Map<String, PhoneMark> marks;
  final bool logsChanged;
  final bool periodsChanged;
  final bool marksChanged;
}

/// What [field] holds on [log], in the form of [PhoneValue.value]. Null when
/// it is not logged.
Object? readPhoneField(DailyLog log, String field) => switch (field) {
  'flow' => log.flow?.name,
  'temperatureCelsius' => log.temperatureCelsius,
  'cervicalMucus' => log.cervicalMucus,
  'ovulationTest' => log.ovulationTest,
  'sleepHours' => log.sleepHours,
  'waterMl' => log.waterMl,
  'weightKg' => log.weightKg,
  'exercise' =>
    log.exerciseTypes.isEmpty && log.exerciseMinutes == null
        ? null
        : {
            'exerciseType': log.exerciseTypes,
            'exerciseMinutes': log.exerciseMinutes,
          },
  _ => throw ArgumentError.value(field, 'field'),
};

DailyLog _write(DailyLog log, String field, Object? value) => switch (field) {
  'flow' => log.copyWith(
    flow: value == null ? null : FlowIntensity.values.byName(value as String),
  ),
  'temperatureCelsius' => log.copyWith(
    temperatureCelsius: (value as num?)?.toDouble(),
  ),
  'cervicalMucus' => log.copyWith(cervicalMucus: value),
  'ovulationTest' => log.copyWith(ovulationTest: value),
  'sleepHours' => log.copyWith(sleepHours: (value as num?)?.toDouble()),
  'waterMl' => log.copyWith(waterMl: value),
  'weightKg' => log.copyWith(weightKg: (value as num?)?.toDouble()),
  'exercise' => log.copyWith(
    exerciseTypes: [
      if (value case {'exerciseType': final List<Object?> types})
        ...types.cast<String>(),
    ],
    exerciseMinutes: value is Map ? value['exerciseMinutes'] : null,
  ),
  _ => throw ArgumentError.value(field, 'field'),
};

/// The part of a period that is read. Notes, symptoms and "leave this cycle
/// out" are the person's.
Map<String, Object?> _core(CycleEvent period) => {
  'start': dayKey(period.startDate),
  'end': period.endDate == null ? null : dayKey(period.endDate!),
  'through': period.confirmedThrough == null
      ? null
      : dayKey(period.confirmedThrough!),
  'flow': period.flow.name,
};

bool _hasOwnWords(CycleEvent period) =>
    period.notes.trim().isNotEmpty ||
    period.symptoms.isNotEmpty ||
    period.excludeFromPredictions ||
    period.lengthConfirmed;

/// Marks what the person has changed or cleared since it was read. Null when
/// there is nothing new. Cheap enough to run after every save.
Map<String, PhoneMark>? noticeEdits(
  Map<String, PhoneMark> marks, {
  required List<DailyLog> logs,
  required List<CycleEvent> periods,
}) {
  if (marks.isEmpty) return null;
  final byDay = {for (final log in logs.reversed) dayKey(log.date): log};
  final byId = {for (final period in periods) period.id: period};
  Map<String, PhoneMark>? next;
  for (final MapEntry(:key, value: mark) in marks.entries) {
    if (mark.theirs) continue;
    final (what, name) = _split(key);
    final bool same;
    if (what == 'period') {
      final period = byId[name];
      same =
          period != null && mark.says(_core(period)) && !_hasOwnWords(period);
    } else {
      final log = byDay[what];
      same = log != null && mark.says(readPhoneField(log, name));
    }
    if (!same) (next ??= {...marks})[key] = mark.taken();
  }
  return next;
}

(String, String) _split(String key) {
  final at = key.indexOf('|');
  return (key.substring(0, at), key.substring(at + 1));
}

/// Brings [logs] and [periods] in line with [days].
///
/// [readsPeriods] is false in a pregnancy and after a birth or a loss, when
/// bleeding is not a period unless the person says so. Periods read before then
/// stay as they are.
PhoneMerge mergePhoneDays(
  PhoneDays days, {
  required List<DailyLog> logs,
  required List<CycleEvent> periods,
  required Map<String, PhoneMark> marks,
  required DateTime today,
  bool readsPeriods = true,
}) {
  final noticed = noticeEdits(marks, logs: logs, periods: periods);
  final next = {...noticed ?? marks};

  // ── Days ──────────────────────────────────────────────────────────────────
  final byDay = {for (final log in logs.reversed) dayKey(log.date): log};
  final changed = <String>{};
  final keys = {
    ...days.fields.keys,
    for (final key in next.keys)
      if (_split(key) case (final what, _) when what != 'period') what,
  };
  for (final key in keys) {
    final day = dayOfKey(key);
    if (day == null || calendarDaysBetween(today, day) > 0) continue;
    final before = byDay[key] ?? DailyLog(date: day);
    var log = before;
    for (final field in phoneFields) {
      final id = fieldMark(day, field);
      final mark = next[id];
      if (mark != null && mark.theirs) continue;
      final said = days.fields[key]?[field];
      if (mark == null) {
        if (said == null || readPhoneField(log, field) != null) continue;
      } else if (said != null &&
          mark.says(said.value) &&
          mark.source == said.source) {
        continue;
      }
      final written = _write(log, field, said?.value);
      if (said != null && _newIssue(log, written)) continue;
      log = written;
      if (said == null) {
        next.remove(id);
      } else {
        next[id] = PhoneMark(said.value, said.source);
      }
    }
    if (jsonEncode(log.toJson()) == jsonEncode(before.toJson())) continue;
    changed.add(key);
    byDay[key] = log;
  }
  final merged = changed.isEmpty ? logs : _replace(logs, byDay, changed);

  // ── Periods ───────────────────────────────────────────────────────────────
  final List<CycleEvent> after;
  if (readsPeriods) {
    after = _mergePeriods(
      days,
      periods: periods,
      logs: byDay,
      marks: next,
      today: today,
    );
  } else {
    after = periods;
    // Remembered, so that this bleeding does not turn into a period later, when
    // the pregnancy is over.
    for (final run in days.periods()) {
      if (periods.any((p) => _near(p, run))) continue;
      next[periodMark('no-${dayKey(run.first)}')] = PhoneMark(
        {'start': dayKey(run.first), 'end': dayKey(run.last)},
        run.source,
        theirs: true,
      );
    }
  }

  return PhoneMerge(
    logs: merged,
    periods: after,
    marks: next,
    logsChanged: changed.isNotEmpty,
    periodsChanged: !identical(after, periods),
    marksChanged: jsonEncode(_plain(next)) != jsonEncode(_plain(marks)),
  );
}

/// [logs] with the [changed] days as they are in [byDay], newest first.
List<DailyLog> _replace(
  List<DailyLog> logs,
  Map<String, DailyLog> byDay,
  Set<String> changed,
) {
  final left = {...changed};
  final next = [
    for (final log in logs)
      // Only the first of two old logs for one day is the one in use.
      if (left.remove(dayKey(log.date))) byDay[dayKey(log.date)]! else log,
    for (final day in left) byDay[day]!,
  ];
  return [
    for (final log in next)
      // A day with nothing left on it is not a check-in.
      if (log.hasObservations || !changed.contains(dayKey(log.date))) log,
  ]..sort((a, b) => b.date.compareTo(a.date));
}

Map<String, Object?> _plain(Map<String, PhoneMark> marks) => {
  for (final MapEntry(:key, :value) in marks.entries) key: value.toJson(),
};

bool _newIssue(DailyLog before, DailyLog after) {
  final known = DailyLogValidator.validate(before).toSet();
  return DailyLogValidator.validate(after).any((i) => !known.contains(i));
}

/// Changes [marks]. Returns [periods] itself when nothing changed.
List<CycleEvent> _mergePeriods(
  PhoneDays days, {
  required List<CycleEvent> periods,
  required Map<String, DailyLog> logs,
  required Map<String, PhoneMark> marks,
  required DateTime today,
}) {
  final read = [
    for (final period in periods)
      if (marks[periodMark(period.id)] case final mark? when !mark.theirs)
        period,
  ];
  final readIds = {for (final period in read) period.id};
  final typed = [
    for (final period in periods)
      if (!readIds.contains(period.id)) period,
  ];
  // A period that was read and then changed or deleted is not read again.
  final refused = [
    for (final MapEntry(:key, value: mark) in marks.entries)
      if (mark.theirs && key.startsWith('period|'))
        if (mark.value case final Map<Object?, Object?> core)
          (
            dayOfKey('${core['start']}')!,
            dayOfKey('${core['end'] ?? core['through'] ?? core['start']}')!,
          ),
  ];
  // The person said there was no bleeding, or only spotting.
  final none = {
    for (final MapEntry(key: day, value: log) in logs.entries)
      if (log.flow == FlowIntensity.none || log.flow == FlowIntensity.spotting)
        day,
  };

  final result = [...typed];
  for (final run in days.periods(except: none)) {
    if (calendarDaysBetween(today, run.first) > 0) continue;
    if (refused.any((r) => _touch(r.$1, r.$2, run))) continue;
    if (typed.any((p) => _near(p, run))) continue;
    // Flow alone may be bleeding between periods, so it needs the distance a
    // logged flow needs. An app that says "period" is believed.
    if (result.any((p) {
      final apart = calendarDaysBetween(p.startDate, run.first).abs();
      return apart <
          (run.stated ? kMinDaysBetweenStarts : kNewPeriodAfterDays);
    })) {
      continue;
    }
    final known = read
        .where(
          (p) =>
              _touch(p.startDate, p.lastRecordedDay, run) &&
              result.every((other) => other.id != p.id),
        )
        .firstOrNull;
    // A single day says when it started, not that it lasted a day, and one
    // that reaches today may still be going.
    final oneDay = run.first == run.last;
    final ended = !oneDay && run.last.isBefore(today);
    final event =
        (known ??
                CycleEvent(
                  id: _newId(run, periods, result),
                  startDate: run.first,
                ))
            .copyWith(
          startDate: run.first,
          endDate: ended ? run.last : null,
          confirmedThrough: ended || oneDay ? null : run.last,
          flow: run.flow ?? FlowIntensity.medium,
        );
    result.add(event);
    marks[periodMark(event.id)] = PhoneMark(_core(event), run.source);
  }
  final kept = {for (final period in result) period.id};
  for (final period in read) {
    if (!kept.contains(period.id)) marks.remove(periodMark(period.id));
  }

  result.sort((a, b) => b.startDate.compareTo(a.startDate));
  String text(List<CycleEvent> list) =>
      jsonEncode([for (final period in list) period.toJson()]);
  return text(result) == text(periods) ? periods : result;
}

/// Whether [run] and the days from [first] to [last] are one bleed.
bool _touch(DateTime first, DateTime last, PhonePeriod run) =>
    calendarDaysBetween(last, run.first) - 1 <= kPeriodGapDays &&
    calendarDaysBetween(run.last, first) - 1 <= kPeriodGapDays;

/// Whether [run] is, or may be, the period [typed]. Then the typed one stands.
bool _near(CycleEvent typed, PhonePeriod run) =>
    calendarDaysBetween(typed.startDate, run.first).abs() <
        kMinDaysBetweenStarts ||
    _touch(typed.startDate, typed.lastRecordedDay, run);

String _newId(
  PhonePeriod run,
  List<CycleEvent> before,
  List<CycleEvent> added,
) {
  final taken = {for (final p in before) p.id, for (final p in added) p.id};
  final id = 'hc-${dayKey(run.first)}';
  if (!taken.contains(id)) return id;
  var count = 2;
  while (taken.contains('$id-$count')) {
    count++;
  }
  return '$id-$count';
}
