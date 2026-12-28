import 'dart:convert';

import '../../../core/storage/storage_registry.dart';
import '../../../core/utils/calendar_day.dart';
import '../../tracking/domain/cycle_models.dart';

/// Records of nobody, for "Just look around": seven cycles and two months of
/// notes, always ending today.
Map<String, Object> madeUpRecords(DateTime now) {
  const cycleDay = 23;
  const lengths = [28, 27, 29, 28, 28, 28];
  const moods = ['Calm', 'Happy', 'Sensitive', 'Energetic', 'Calm', 'Focused'];
  const symptoms = [
    <String>['Cramps'],
    <String>[],
    <String>['Bloating'],
    <String>['Headache', 'Fatigue'],
    <String>[],
    <String>['Tender breasts'],
  ];
  final today = calendarDay(now);
  final latest = addCalendarDays(today, 1 - cycleDay);

  final periods = <CycleEvent>[];
  var start = latest;
  for (var i = 0; i <= lengths.length; i++) {
    periods.add(
      CycleEvent(
        id: 'example-$i',
        startDate: start,
        endDate: addCalendarDays(start, 4),
        flow: FlowIntensity.medium,
      ),
    );
    if (i < lengths.length) start = addCalendarDays(start, -lengths[i]);
  }

  final logs = <DailyLog>[
    for (var ago = 0; ago <= 60; ago++)
      if (ago % 3 != 1 || ago <= 6)
        () {
          final date = addCalendarDays(today, -ago);
          final day = calendarDaysBetween(latest, date);
          final bleeding = day >= 0 && day < 5;
          return DailyLog(
            date: date,
            flow: bleeding
                ? (day < 2 ? FlowIntensity.heavy : FlowIntensity.light)
                : null,
            mood: moods[ago % moods.length],
            symptoms: symptoms[ago % symptoms.length],
            painLevel: bleeding ? 4 : null,
            temperatureCelsius: 36.3 + (ago % 7) * 0.05,
            sleepHours: 6.5 + (ago % 5) * 0.4,
            waterMl: 1200 + (ago % 4) * 300,
          );
        }(),
  ];

  return {
    periodsKey: jsonEncode([for (final period in periods) period.toJson()]),
    dailyLogsKey: jsonEncode([for (final log in logs) log.toJson()]),
    cyclePreferencesKey: jsonEncode(
      const CyclePreferences(
        averageCycleLength: 28,
        averagePeriodLength: 5,
        profileName: 'Ava',
        profileBirthYear: 1998,
        onboardingCompleted: true,
      ).toJson(),
    ),
  };
}
