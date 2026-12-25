// Ten years of daily logs. The limits only catch a return to scanning every
// record per calendar cell; other jobs share the machine. The printed times
// are the measurement.
import 'dart:convert';

import 'package:cyclecare/core/providers/today_provider.dart';
import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/tracking/domain/cycle_length_model.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/prediction_evaluation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('ten years of records stay fast', () async {
    final today = DateTime(2026, 6, 20);
    final logs = [
      for (var i = 0; i < 3650; i++)
        DailyLog(
          date: addCalendarDays(today, -i),
          mood: 'Calm',
          symptoms: const ['Cramps', 'Bloating'],
          painLevel: i % 6,
          waterMl: 1500,
          sleepHours: 7.5,
          energy: 'Low',
          notes: 'An ordinary note about an ordinary day.',
        ),
    ];
    final periods = [
      for (var i = 0; i < 130; i++)
        CycleEvent(
          id: '$i',
          startDate: addCalendarDays(today, -10 - 28 * i),
          endDate: addCalendarDays(today, -6 - 28 * i),
        ),
    ];
    SharedPreferences.setMockInitialValues({
      'cyclecare.daily_logs.v1': jsonEncode([for (final l in logs) l.toJson()]),
      'cyclecare.periods.v1': jsonEncode([for (final p in periods) p.toJson()]),
    });
    final container = ProviderContainer(
      overrides: [clockProvider.overrideWithValue(() => today)],
    );
    addTearDown(container.dispose);

    Future<int> time(Future<void> Function() work) async {
      final watch = Stopwatch()..start();
      await work();
      return watch.elapsedMilliseconds;
    }

    // The model's tables are built once per run; warm them so the first number
    // is about the records.
    final tables = await time(
      () async => CycleLengthModel.instance.learn(
        const [ObservedLength(28)],
        const LengthPrior(typical: 28.7, spread: 0.075),
      ).next,
    );
    final control = container.read(cycleTrackerControllerProvider.notifier);
    final open = await time(
      () => container.read(cycleTrackerControllerProvider.future),
    );
    final first = await time(
      () => control.patchLog(today, (log) => log.copyWith(waterMl: 1750)),
    );
    final save = await time(
      () => control.patchLog(today, (log) => log.copyWith(waterMl: 2000)),
    );
    final state = await container.read(cycleTrackerControllerProvider.future);
    final month = await time(() async {
      for (var i = 0; i < 42; i++) {
        state.statusFor(addCalendarDays(today, i - 21));
        state.logFor(addCalendarDays(today, i - 21));
      }
    });
    final year = await time(() async {
      for (var i = 0; i < 365; i++) {
        state.statusFor(addCalendarDays(today, -i));
      }
    });
    final analytics = await time(() async => state.analytics.phaseByDate());
    final replay = await time(
      () async => PredictionEvaluation.run(
        periods: state.periods,
        preferences: state.preferences,
        through: today,
      ),
    );
    // ignore: avoid_print
    print(
      'model tables $tables ms, open $open ms, first save $first ms, next save $save ms, month $month ms, '
      'year $year ms, phases $analytics ms, replay of 129 forecasts $replay ms',
    );
    expect(open, lessThan(10000));
    expect(save, lessThan(1500));
    expect(month, lessThan(500));
    expect(year, lessThan(500));
    expect(replay, lessThan(10000));
  });
}
