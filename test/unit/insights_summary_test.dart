import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/insights_summary.dart';
import 'package:flutter_test/flutter_test.dart';

/// Cycles of [lengths], oldest first, then one going on for [now] days.
({List<CycleEvent> periods, List<DateTime> starts, DateTime today}) history(
  List<int> lengths, {
  int now = 10,
}) {
  final starts = [DateTime(2026, 1, 1)];
  for (final length in lengths) {
    starts.add(addCalendarDays(starts.last, length));
  }
  return (
    periods: [
      for (final (i, start) in starts.indexed.toList().reversed)
        CycleEvent(
          id: 'p$i',
          startDate: start,
          endDate: addCalendarDays(start, 4),
        ),
    ],
    starts: starts,
    today: addCalendarDays(starts.last, now - 1),
  );
}

Future<InsightsSummary> summarise(
  List<CycleEvent> periods,
  List<DailyLog> logs,
  DateTime today,
) => buildInsightsSummary(
  periods: periods,
  logs: logs,
  preferences: const CyclePreferences(),
  today: today,
  pain: const [],
  relief: const [],
);

void main() {
  test('a cycle has its length, its place and what was logged in it', () {
    final h = history([28, 30]);
    final cycles = buildInsightCycles(h.periods, [
      DailyLog(date: h.starts[1], symptoms: const ['Cramps']),
      DailyLog(
        date: addCalendarDays(h.starts[1], 1),
        symptoms: const ['Cramps'],
      ),
      // A blank day is not a logged day.
      DailyLog(date: addCalendarDays(h.starts[1], 2)),
    ], h.today);
    expect(cycles.map((c) => c.length), [null, 30, 28]);
    expect(cycles.first.dayNow, 10);
    expect(cycles[1].loggedDays, 2);
    expect(cycles[1].symptoms, [('Cramps', 2)]);
  });

  test('a gap over 90 days and an excluded cycle are shown, not counted', () {
    final h = history([28, 120, 29]);
    final periods = [
      for (final p in h.periods)
        p.id == 'p0' ? p.copyWith(excludeFromPredictions: true) : p,
    ];
    final cycles = buildInsightCycles(periods, const [], h.today);
    expect(cycles, hasLength(4));
    expect(cycles.map((c) => c.counts), [false, true, false, false]);
  });

  test('timing counts cycles, against the cycles logged on those days', () {
    final h = history([28, 28, 28, 28]);
    final placed = placeLogs(h.periods, [
      for (final start in h.starts.take(3)) ...[
        DailyLog(date: start, symptoms: const ['Cramps']),
        DailyLog(date: addCalendarDays(start, 1), symptoms: const ['Cramps']),
      ],
      // Logged, without cramps.
      DailyLog(date: h.starts[3], sleepHours: 7),
    ], h.today);
    final row = timingRows(placed, (log) => log.symptoms, chartDays: 28).single;
    expect(row.byDay.take(3), [3, 3, 0]);
    expect((row.cycles, row.days), (3, 6));
    // One day already holds every cycle, so the range is not padded out.
    expect((row.peakFrom, row.peakTo), (1, 1));
    expect((row.peakCycles, row.peakLogged), (3, 4));
    expect(row.repeatsAtPeak, isTrue);
  });

  List<DailyLog> before(
    List<DateTime> starts,
    int cycles, {
    bool also = false,
  }) => [
    for (var i = 0; i < 4; i++) ...[
      for (var back = 1; back <= 4; back++)
        DailyLog(
          date: addCalendarDays(starts[i + 1], -back),
          symptoms: [if (i < cycles) 'Bloating'],
          sleepHours: 7,
        ),
      for (var day = 8; day <= 14; day++)
        DailyLog(
          date: addCalendarDays(starts[i], day),
          symptoms: [if (also) 'Bloating'],
          sleepHours: 7,
        ),
    ],
  ];

  test(
    'the finding is what repeats before a period, with its counts',
    () async {
      final h = history([28, 28, 28, 28]);
      final s = await summarise(h.periods, before(h.starts, 3), h.today);
      expect(s.finding.kind, FindingKind.beforePeriod);
      expect(
        s.finding.text,
        'Bloating came in the 5 days before your period in 3 of 4 cycles.',
      );
    },
  );

  test('two cycles are not a pattern', () async {
    final h = history([28, 28, 28, 28]);
    final s = await summarise(h.periods, before(h.starts, 2), h.today);
    expect(s.finding.kind, FindingKind.regularity);
    expect(s.finding.text, 'Your last 4 cycles were all 28 days long.');
  });

  test('something logged all month is not a pattern before a period', () async {
    final h = history([28, 28, 28, 28]);
    final s = await summarise(
      h.periods,
      before(h.starts, 4, also: true),
      h.today,
    );
    expect(s.symptoms.single.repeatsBefore, isFalse);
    expect(s.finding.kind, FindingKind.regularity);
  });

  test('one cycle says its length and what is still missing', () async {
    final h = history([29]);
    final s = await summarise(h.periods, const [], h.today);
    expect(s.finding.text, 'Your last cycle was 29 days long.');
    expect(s.finding.basis, startsWith('2 more finished cycles'));
    expect(s.regularity, isNull);
    expect(s.accuracy, isNull);
  });

  test('parts follow recorded dates and leave out the cycle going on', () {
    final h = history([28, 28]);
    final logs = [
      DailyLog(date: h.starts[0], sleepHours: 6),
      DailyLog(date: addCalendarDays(h.starts[0], 12), sleepHours: 8),
      DailyLog(date: addCalendarDays(h.starts[1], -7), sleepHours: 5),
      DailyLog(date: addCalendarDays(h.starts[1], -8), sleepHours: 8),
      DailyLog(date: addCalendarDays(h.starts[2], 1), sleepHours: 1),
    ];
    final cycles = buildInsightCycles(h.periods, logs, h.today);
    final parts = summariseParts(
      placeLogs(h.periods, logs, h.today),
      cycles.reversed.toList(),
    );
    expect(parts[CyclePart.period]!.sleep, 6);
    expect(parts[CyclePart.between]!.sleep, 8);
    expect(parts[CyclePart.between]!.sleepDays, 2);
    expect(parts[CyclePart.weekBefore]!.sleep, 5);
  });

  test('ten years of records are summed up quickly', () async {
    final h = history([for (var i = 0; i < 130; i++) 26 + i % 5]);
    final logs = [
      for (final day in calendarDayRange(h.starts.first, h.today))
        DailyLog(
          date: day,
          symptoms: [if (day.day % 5 == 0) 'Cramps'],
          mood: 'Calm',
          sleepHours: 7,
          temperatureCelsius: 36.5,
        ),
    ];
    await summarise(h.periods, logs, h.today);
    final clock = Stopwatch()..start();
    await summarise(h.periods, logs, h.today);
    // ignore: avoid_print
    print('insights for ${logs.length} logs: ${clock.elapsedMilliseconds} ms');
    // Guards against going quadratic, not against a busy machine.
    expect(clock.elapsedMilliseconds, lessThan(3000));
  });
}
