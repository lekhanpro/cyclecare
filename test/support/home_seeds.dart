import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';

import '../shots/shot_harness.dart';

/// Stored data for a person [cycleDay] days into a cycle after [lengths], most
/// recent first.
Map<String, Object> homeSeed({
  required int cycleDay,
  List<int> lengths = const [28, 29, 28, 27, 28, 28],
  int periodDays = 5,
  int? recordedDays,
  bool ended = true,
  TrackingGoal goal = TrackingGoal.trackPeriods,
  List<DailyLog> logs = const [],
  Map<String, Object> extra = const {},
}) {
  final today = ShotSeed.today;
  var start = addCalendarDays(today, 1 - cycleDay);
  final done = ended && cycleDay > periodDays;
  final periods = [
    CycleEvent(
      id: 'p0',
      startDate: start,
      endDate: done ? addCalendarDays(start, periodDays - 1) : null,
      confirmedThrough: done || (recordedDays ?? 1) < 2
          ? null
          : addCalendarDays(start, recordedDays! - 1),
    ),
  ];
  for (final (i, length) in lengths.indexed) {
    start = addCalendarDays(start, -length);
    periods.add(
      CycleEvent(
        id: 'p${i + 1}',
        startDate: start,
        endDate: addCalendarDays(start, periodDays - 1),
      ),
    );
  }
  return {
    ...ShotSeed.encode(
      periods: periods,
      logs: logs,
      preferences: CyclePreferences(
        goal: goal,
        profileName: 'Ava',
        profileBirthYear: 1994,
        onboardingCompleted: true,
      ),
    ),
    ...extra,
  };
}

/// Home in every state it has words for.
List<(String, Map<String, Object>)> homeStates() {
  final today = ShotSeed.today;
  DateTime ago(int days) => addCalendarDays(today, -days);
  return [
    ('empty', ShotSeed.empty()),
    ('first-cycle', homeSeed(cycleDay: 9, lengths: const [])),
    ('period-1', homeSeed(cycleDay: 1)),
    ('period-3', homeSeed(cycleDay: 3, recordedDays: 2)),
    ('period-7', homeSeed(cycleDay: 7, recordedDays: 6, ended: false)),
    ('fertile', homeSeed(cycleDay: 13)),
    ('luteal', ShotSeed.typical()),
    ('late-3', homeSeed(cycleDay: 32)),
    ('late-14', homeSeed(cycleDay: 43)),
    (
      'irregular',
      homeSeed(cycleDay: 20, lengths: const [24, 38, 29, 45, 26, 33]),
    ),
    (
      'predictions-off',
      homeSeed(cycleDay: 23, extra: const {'cc.predict_periods': false}),
    ),
    (
      'hormonal',
      homeSeed(cycleDay: 23, extra: const {'cc.bc.method': 'pill'}),
    ),
    (
      'conceive',
      homeSeed(cycleDay: 9, goal: TrackingGoal.tryingToConceive),
    ),
    (
      'pregnant',
      homeSeed(
        cycleDay: 24 * 7 + 4,
        goal: TrackingGoal.pregnancy,
        extra: {
          'cc.preg.active': true,
          'cc.preg.dueDate': addCalendarDays(
            today,
            280 - 24 * 7 - 3,
          ).toIso8601String(),
          'cc.preg.dating': 'lastPeriod',
          'cc.preg.datingDate': ago(24 * 7 + 3).toIso8601String(),
        },
      ),
    ),
    (
      'postpartum',
      homeSeed(
        cycleDay: 300,
        extra: {
          'cc.life.postpartum_since': ago(20).toIso8601String(),
          'cc.life.postpartum_birth': true,
        },
      ),
    ),
    (
      'after-loss',
      homeSeed(
        cycleDay: 80,
        extra: {
          'cc.life.postpartum_since': ago(6).toIso8601String(),
          'cc.life.postpartum_birth': false,
        },
      ),
    ),
    (
      'perimenopause',
      homeSeed(
        cycleDay: 52,
        lengths: const [26, 38, 24, 61, 30],
        goal: TrackingGoal.perimenopause,
      ),
    ),
  ];
}
