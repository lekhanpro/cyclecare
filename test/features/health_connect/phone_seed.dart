import 'dart:convert';

import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/health_connect/data/phone_store.dart';
import 'package:cyclecare/features/health_connect/domain/phone_merge.dart';
import 'package:cyclecare/features/health_connect/domain/phone_record.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';

/// A phone with a watch: last night, a walk, water, body temperature and three
/// weeks of steps, on top of [base]. The log of [today] is replaced.
Map<String, Object> phoneSeed(Map<String, Object> base, DateTime today) {
  int at(int hour, [int minute = 0]) => DateTime(
    today.year,
    today.month,
    today.day,
    hour,
    minute,
  ).millisecondsSinceEpoch;
  final read = {
    'sleepHours': const PhoneMark(7.33, 'Galaxy Watch'),
    'waterMl': const PhoneMark(750, 'Water Reminder'),
    'temperatureCelsius': const PhoneMark(36.42, 'Oura'),
    'exercise': const PhoneMark({
      'exerciseType': ['Walking', 'Yoga'],
      'exerciseMinutes': 55,
    }, 'Galaxy Watch'),
  };
  final log = DailyLog(
    date: today,
    moods: const ['Calm'],
    sleepHours: 7.33,
    waterMl: 750,
    temperatureCelsius: 36.42,
    exerciseTypes: const ['Walking', 'Yoga'],
    exerciseMinutes: 55,
  );
  final logs = jsonDecode(base['cyclecare.daily_logs.v1']! as String) as List;
  final body = PhoneRecord(
    id: 'body',
    kind: PhoneKind.bodyTemperature,
    start: at(8),
    value: 36.8,
    app: 'Oura',
  );
  final sex = PhoneRecord(
    id: 'sex',
    kind: PhoneKind.sexualActivity,
    start: at(1),
    value: 1,
    app: 'Other tracker',
  );
  return {
    ...base,
    'cyclecare.daily_logs.v1': jsonEncode([
      log.toJson(),
      for (final other in logs)
        if (calendarDay(DateTime.parse((other as Map)['date'] as String)) !=
            today)
          other,
    ]),
    PhoneStore.settingsKey: jsonEncode(
      PhoneSettings(
        reading: {
          for (final type in [
            PhoneType.sleep,
            PhoneType.steps,
            PhoneType.basalTemperature,
            PhoneType.hydration,
          ])
            type: (since: addCalendarDays(today, -30), token: '0'),
        },
        writing: const {PhoneWrite.menstruation},
        lastRead: DateTime(today.year, today.month, today.day, 9, 41),
        written: const {'cc-period-x': 'x'},
      ).toJson(),
    ),
    PhoneStore.recordsKey: jsonEncode({
      body.id: body.toJson(),
      sex.id: sex.toJson(),
    }),
    PhoneStore.marksKey: jsonEncode({
      for (final MapEntry(:key, :value) in read.entries)
        fieldMark(today, key): value.toJson(),
    }),
    PhoneStore.stepsKey: jsonEncode({
      for (var ago = 0; ago < 21; ago++)
        dayKey(addCalendarDays(today, -ago)): PhoneSteps(
          ago == 0 ? 4812 : 6100 + (ago * 613) % 2900,
          'Galaxy Watch',
        ).toJson(),
    }),
  };
}
