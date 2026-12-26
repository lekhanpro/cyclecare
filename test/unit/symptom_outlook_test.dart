import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/symptom_outlook.dart';
import 'package:flutter_test/flutter_test.dart';

final _today = DateTime(2026, 6, 20);

void main() {
  /// Starts, newest first: the running cycle on day [cycleDay], then [lengths].
  List<CycleEvent> periods(int cycleDay, List<int> lengths) {
    var start = addCalendarDays(_today, 1 - cycleDay);
    final found = [CycleEvent(id: '0', startDate: start)];
    for (final (i, length) in lengths.indexed) {
      start = addCalendarDays(start, -length);
      found.add(CycleEvent(id: '${i + 1}', startDate: start));
    }
    return found;
  }

  DailyLog on(CycleEvent cycle, int day, List<String> symptoms) => DailyLog(
    date: addCalendarDays(cycle.startDate, day - 1),
    symptoms: symptoms,
  );

  List<SymptomOutlook> outlook(List<CycleEvent> periods, List<DailyLog> logs) =>
      symptomOutlook(
        periods: periods,
        logFor: (day) =>
            logs.where((l) => calendarDay(l.date) == day).firstOrNull,
        today: _today,
      );

  test('needs three past cycles', () {
    final starts = periods(20, const [28, 28, 28, 28]);
    List<DailyLog> logs(int cycles) => [
      for (var i = 1; i <= cycles; i++) on(starts[i], 22, const ['Headache']),
    ];
    expect(outlook(starts, logs(2)), isEmpty);
    final found = outlook(starts, logs(3)).single;
    expect(found.symptom, 'Headache');
    expect((found.cycles, found.outOf, found.inDays), (3, 3, 2));
    expect(found.count, '3 of 3 cycles');
  });

  test('needs half of the cycles with notes, and blank ones do not count', () {
    final starts = periods(20, const [28, 28, 28, 28, 28, 28]);
    final three = [
      for (var i = 1; i <= 3; i++) on(starts[i], 21, const ['Cramps']),
    ];
    expect(outlook(starts, three).single.outOf, 3);
    final others = [
      for (var i = 4; i <= 6; i++) on(starts[i], 21, const ['Nausea']),
    ];
    expect(
      outlook(starts, [...three, ...others]).map((o) => (o.symptom, o.outOf)),
      [('Cramps', 6), ('Nausea', 6)],
    );
  });

  test('only what comes in the next days, soonest first', () {
    final starts = periods(20, const [28, 28, 28]);
    final found = outlook(starts, [
      for (var i = 1; i <= 3; i++) ...[
        on(starts[i], 10, const ['Acne']),
        on(starts[i], 20, const ['Bloating']),
        on(starts[i], 24, const ['Cramps']),
        on(starts[i], 27, const ['Fatigue']),
      ],
    ]);
    expect(found.map((o) => o.symptom), ['Bloating', 'Cramps']);
    expect(found.first.when, 'Around now');
  });

  test('what is already logged today is not news', () {
    final starts = periods(20, const [28, 28, 28]);
    expect(
      outlook(starts, [
        for (var i = 1; i <= 3; i++) on(starts[i], 20, const ['Bloating']),
        DailyLog(date: _today, symptoms: const ['Bloating']),
      ]),
      isEmpty,
    );
  });

  test('past the length of past cycles there is nothing to match', () {
    final starts = periods(40, const [28, 28, 28]);
    expect(
      outlook(starts, [
        for (var i = 1; i <= 3; i++) on(starts[i], 41, const ['Cramps']),
      ]),
      isEmpty,
    );
  });
}
