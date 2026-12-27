import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/patterns/domain/cycle_compare.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final day0 = DateTime(2026, 1, 1);
  DateTime at(int d) => addCalendarDays(day0, d);

  // Four finished cycles of 28, 30, 28 and 29 days, then one in progress.
  final starts = [0, 28, 58, 86, 115];
  final periods = [
    for (final (i, s) in starts.indexed)
      CycleEvent(
        id: 'p$i',
        startDate: at(s),
        endDate: at(s + 4),
        flow: FlowIntensity.medium,
      ),
  ];
  final logs = [
    for (final s in starts) ...[
      DailyLog(
        date: at(s),
        flow: FlowIntensity.heavy,
        painLevel: 6,
        symptoms: const ['Cramps', 'My own tag'],
        moods: const ['Tired'],
        temperatureCelsius: 36.4,
      ),
      DailyLog(date: at(s + 1), flow: FlowIntensity.medium, painLevel: 4),
    ],
    // Only in one cycle: never part of the usual.
    DailyLog(date: at(30), symptoms: const ['Headache']),
  ];
  final today = at(120);

  CompareSource source({bool private = false}) => CompareSource(
    periods: periods,
    logs: logs,
    preferences: const CyclePreferences(),
    today: today,
    includePrivate: private,
  );

  test('offers this cycle, the usual and every finished cycle', () {
    final choices = source().choices;
    expect(choices.finished, hasLength(4));
    expect(choices.finished.first.start, at(86));
    expect(choices.current!.start, at(115));
    expect(choices.current!.length, 6);
    expect(choices.usualAvailable, isTrue);
    expect(choices.defaults, (choices.current, CycleChoice.usual));
  });

  test('a finished cycle, day by day', () {
    final s = source();
    final cycle = s.build(s.choices.finished.last);
    expect(cycle.length, 28);
    expect(cycle.days, hasLength(28));
    expect(cycle.dayAt(1)!.flow, FlowIntensity.heavy);
    expect(cycle.dayAt(1)!.pain, 6);
    // Recorded period days with no flow logged are period days of unknown
    // amount, never "no flow".
    expect(cycle.dayAt(3)!.flow, isNull);
    expect(cycle.dayAt(3)!.bleeding, isTrue);
    expect(cycle.dayAt(10)!.bleeding, isFalse);
    expect(cycle.periodDays, 5);
    expect(cycle.loggedDays, 2);
    expect(cycle.symptomDays, {
      'Cramps': [1],
    });
    expect(cycle.temperatures.single.celsius, 36.4);
  });

  test('tags a person wrote show only while private is shown', () {
    final hidden = source();
    expect(
      hidden.build(hidden.choices.finished.last).symptomDays.keys,
      isNot(contains('My own tag')),
    );
    final shown = source(private: true);
    expect(
      shown.build(shown.choices.finished.last).symptomDays.keys,
      contains('My own tag'),
    );
  });

  test('the usual is the middle, and what came in half the cycles', () {
    final s = source();
    final usual = s.build(CycleChoice.usual);
    expect(usual.cyclesUsed, 4);
    expect(usual.length, 29); // 28, 28, 29, 30
    expect(usual.dayAt(1)!.flow, FlowIntensity.heavy);
    expect(usual.dayAt(1)!.symptoms, ['Cramps']);
    expect(usual.dayAt(2)!.pain, 4);
    expect(usual.dayAt(3)!.symptoms, isEmpty); // headache in one cycle only
    expect(usual.periodDays, 5);
  });

  test('a cycle left out of estimates is offered but not in the usual', () {
    final s = CompareSource(
      periods: [
        for (final p in periods)
          p.id == 'p1' ? p.copyWith(excludeFromPredictions: true) : p,
      ],
      logs: logs,
      preferences: const CyclePreferences(),
      today: today,
    );
    expect(s.choices.finished.where((c) => c.excluded), hasLength(1));
    expect(s.build(CycleChoice.usual).cyclesUsed, 3);
  });

  test('with one period there is nothing to compare', () {
    final s = CompareSource(
      periods: [periods.last],
      logs: logs,
      preferences: const CyclePreferences(),
      today: today,
    );
    expect(s.choices.defaults, isNull);
  });
}
