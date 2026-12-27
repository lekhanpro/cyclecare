import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';

import 'shot_harness.dart';

/// History with a shape to it, so a screen that claims to find something has
/// something to find: cramps on the first days, bloating and low mood in the
/// days before a period, less sleep then too.
Map<String, Object> cyclesSeed(
  List<int> lengths, {
  int cycleDay = 23,
  int logEvery = 1,
  TrackingGoal goal = TrackingGoal.trackPeriods,
  Map<String, Object> also = const {},
}) {
  final today = ShotSeed.today;
  final starts = [addCalendarDays(today, 1 - cycleDay)];
  for (final length in lengths) {
    starts.add(addCalendarDays(starts.last, -length));
  }
  final periods = [
    for (final (i, start) in starts.indexed)
      CycleEvent(
        id: 'p$i',
        startDate: start,
        endDate: i == 0 && cycleDay <= 5
            ? null
            : addCalendarDays(start, 4 + (i % 3 == 0 ? 1 : 0)),
        excludeFromPredictions: i == 3,
        predictionExclusionReason: i == 3 ? 'Travel' : null,
      ),
  ];
  final logs = <DailyLog>[];
  for (final (i, start) in starts.indexed) {
    final length = i == 0 ? cycleDay : lengths[i - 1];
    for (var day = 1; day <= length; day++) {
      final date = addCalendarDays(start, day - 1);
      if (logEvery > 1 && (day * 7 + i * 3) % logEvery != 0) continue;
      if (date == today) continue;
      final before = i == 0 ? 99 : length - day + 1;
      final bleeding = day <= 5;
      logs.add(
        DailyLog(
          date: date,
          flow: !bleeding
              ? null
              : day == 1
              ? FlowIntensity.medium
              : day == 2
              ? FlowIntensity.heavy
              : FlowIntensity.light,
          moods: [
            if (before <= 5)
              'Irritable'
            else if (day % 3 == 0)
              'Calm'
            else
              'Happy',
            if (bleeding) 'Tired',
          ],
          symptoms: [
            if (day <= 2 || day == 3 && i.isEven) 'Cramps',
            if (before <= 4 && i % 4 != 3) 'Bloating',
            if (before <= 2) 'Tender breasts',
            if (day % 11 == 0) 'Headache',
          ],
          painLevel: day <= 2 ? 6 - day : (bleeding ? 1 : 0),
          painLocations: day <= 2 ? const ['Lower belly'] : const [],
          temperatureCelsius: day >= 6 && (day + i) % 9 != 0
              ? 36.35 +
                    (day % 4) * 0.04 +
                    (before <= 13 || (i == 0 && day >= 16) ? 0.32 : 0)
              : null,
          temperatureContext: day >= 6 ? const ['Usual conditions'] : const [],
          sleepHours: before <= 7 ? 6.5 : 7.5,
          energy: bleeding || before <= 4
              ? 'Low'
              : (day < 16 ? 'High' : 'Steady'),
          weightKg: day % 7 == 1 ? 62 + (day % 3) * 0.3 : null,
          waterMl: 1500,
          ovulationTest: day >= 11 && day <= 15
              ? (day == 14 ? 'Positive' : 'Negative')
              : null,
          cervicalMucus: switch (day) {
            8 || 9 => 'Sticky',
            10 || 11 => 'Creamy',
            12 || 13 => 'Watery',
            14 => 'Egg-white',
            _ => null,
          },
          intimacy: day == 9 || day == 13 || day == 20 ? 'Partnered' : null,
          exerciseTypes: day % 2 == 0 ? const ['Walking'] : const [],
        ),
      );
    }
  }
  logs.sort((a, b) => b.date.compareTo(a.date));
  return {
    ...ShotSeed.encode(
      periods: periods,
      logs: logs,
      preferences: CyclePreferences(
        profileName: 'Ava',
        onboardingCompleted: true,
        goal: goal,
      ),
    ),
    ...also,
  };
}

const regular = [28, 27, 29, 28, 30, 28];
const irregular = [24, 41, 33, 26, 52, 30, 37];

List<int> get tenYearsOfCycles => [
  for (var i = 0; i < 129; i++) 26 + (i * 7) % 6,
];
