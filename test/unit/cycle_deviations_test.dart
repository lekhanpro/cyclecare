import 'package:cyclecare/features/tracking/domain/cycle_deviations.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:flutter_test/flutter_test.dart';

/// Apple-Health-style cycle deviation checks over recorded periods.
void main() {
  newChecks();

  DateTime d(int y, int m, int day) => DateTime(y, m, day);

  var nextId = 0;
  CycleEvent period(
    DateTime start, {
    DateTime? end,
    bool excluded = false,
  }) =>
      CycleEvent(
        id: 'p${nextId++}',
        startDate: start,
        endDate: end,
        excludeFromPredictions: excluded,
        predictionExclusionReason: excluded ? 'Illness' : null,
      );

  /// Period starts separated by [lengths] (oldest cycle first), each with a
  /// five-day recorded period. Returns the periods and the last start.
  List<CycleEvent> fromLengths(
    DateTime firstStart,
    List<int> lengths, {
    Set<int> excludedCycles = const {},
  }) {
    final events = <CycleEvent>[];
    var start = firstStart;
    for (var i = 0; i <= lengths.length; i++) {
      events.add(period(
        start,
        end: addCalendarDays(start, 4),
        excluded: excludedCycles.contains(i),
      ));
      if (i < lengths.length) start = addCalendarDays(start, lengths[i]);
    }
    return events;
  }

  DateTime lastStart(List<CycleEvent> events) => events
      .map((e) => e.startDate)
      .reduce((a, b) => a.isAfter(b) ? a : b);

  CycleDeviationResult run(
    CycleDeviationKind kind, {
    required List<CycleEvent> periods,
    List<DailyLog> logs = const [],
    required DateTime today,
  }) =>
      detectCycleDeviations(
        periods: periods,
        logs: logs,
        referenceDate: today,
      ).of(kind);

  void expectCareCopy(CycleDeviationResult result) {
    expect(result.body, contains('not a diagnosis'));
    expect(result.body, contains('clinician'));
    for (final banned in ['safe', 'you have PCOS', 'abnormal', 'disease']) {
      expect(result.body.toLowerCase(), isNot(contains(banned.toLowerCase())));
    }
  }

  group('calendar-day helpers', () {
    test('count whole calendar days regardless of the clock', () {
      expect(calendarDaysBetween(d(2026, 1, 1), d(2026, 1, 10)), 9);
      expect(calendarDaysBetween(d(2026, 1, 10), d(2026, 1, 1)), -9);
      // Daylight-saving transitions in the US and EU.
      expect(calendarDaysBetween(d(2026, 3, 8), d(2026, 3, 9)), 1);
      expect(calendarDaysBetween(d(2026, 3, 29), d(2026, 3, 30)), 1);
      expect(calendarDaysBetween(d(2026, 10, 25), d(2026, 10, 26)), 1);
      expect(
        calendarDaysBetween(DateTime(2026, 3, 1, 23, 30), d(2026, 3, 31)),
        30,
      );
    });

    test('adding days lands on local midnight of the right date', () {
      expect(addCalendarDays(d(2026, 3, 28), 2), d(2026, 3, 30));
      expect(addCalendarDays(d(2026, 1, 31), 1), d(2026, 2, 1));
      expect(addCalendarDays(d(2026, 3, 1), -1), d(2026, 2, 28));
      expect(addCalendarDays(d(2026, 10, 24), 3).hour, 0);
    });

    test('monthsBefore clamps to the end of a shorter month', () {
      expect(monthsBefore(d(2026, 8, 31), 6), d(2026, 2, 28));
      expect(monthsBefore(d(2026, 6, 15), 6), d(2025, 12, 15));
    });
  });

  group('irregular cycles', () {
    const kind = CycleDeviationKind.irregularCycles;

    test('a spread of exactly 17 days is detected', () {
      final periods = fromLengths(d(2025, 1, 1), [28, 28, 28, 28, 28, 45]);
      final today = addCalendarDays(lastStart(periods), 3);
      final result = run(kind, periods: periods, today: today);
      expect(result.status, DeviationStatus.detected);
      final evidence = result.evidence! as IrregularCyclesEvidence;
      expect(evidence.cyclesChecked, 6);
      expect(evidence.shortestDays, 28);
      expect(evidence.longestDays, 45);
      expect(evidence.spreadDays, 17);
      expect(result.body, contains('28 to 45 days'));
      expectCareCopy(result);
    });

    test('a spread of 16 days is not detected', () {
      final periods = fromLengths(d(2025, 1, 1), [28, 28, 28, 28, 28, 44]);
      final today = addCalendarDays(lastStart(periods), 3);
      final result = run(kind, periods: periods, today: today);
      expect(result.status, DeviationStatus.worthNoting);
      expect((result.evidence! as IrregularCyclesEvidence).spreadDays, 16);
    });

    test('five completed cycles is not enough data, not a negative', () {
      final periods = fromLengths(d(2025, 1, 1), [20, 50, 28, 28, 28]);
      final today = addCalendarDays(lastStart(periods), 3);
      final result = run(kind, periods: periods, today: today);
      expect(result.status, DeviationStatus.insufficientData);
      expect((result.evidence! as IrregularCyclesEvidence).cyclesChecked, 5);
      expect(result.body, contains('6 completed cycles'));
    });

    test('a very long cycle outside the forecast learning range still counts',
        () {
      final periods = fromLengths(d(2024, 9, 1), [28, 28, 28, 28, 28, 95]);
      final today = addCalendarDays(lastStart(periods), 3);
      final result = run(kind, periods: periods, today: today);
      expect(result.status, DeviationStatus.detected);
      expect((result.evidence! as IrregularCyclesEvidence).longestDays, 95);
    });

    test('a cycle excluded from predictions is not used as evidence', () {
      // Oldest-first: cycle index 5 (the 60-day one) is excluded.
      final periods = fromLengths(
        d(2024, 9, 1),
        [28, 28, 28, 28, 28, 60, 28],
        excludedCycles: {5},
      );
      final today = addCalendarDays(lastStart(periods), 3);
      final result = run(kind, periods: periods, today: today);
      expect(result.status, DeviationStatus.notDetected);
      final evidence = result.evidence! as IrregularCyclesEvidence;
      expect(evidence.cycleLengths, everyElement(28));
      expect(evidence.excludedOrSkippedCycles, 1);
    });

    test('only the most recent six cycles are checked', () {
      final periods =
          fromLengths(d(2024, 6, 1), [60, 28, 28, 28, 28, 28, 28]);
      final today = addCalendarDays(lastStart(periods), 3);
      final result = run(kind, periods: periods, today: today);
      expect(result.status, DeviationStatus.notDetected);
    });
  });

  group('infrequent periods', () {
    const kind = CycleDeviationKind.infrequentPeriods;
    final today = d(2026, 6, 30); // window starts 2025-12-30

    test('two period starts in six months is detected', () {
      final result = run(
        kind,
        periods: [
          period(d(2025, 11, 1), end: d(2025, 11, 5)),
          period(d(2026, 2, 1), end: d(2026, 2, 5)),
          period(d(2026, 5, 1), end: d(2026, 5, 5)),
        ],
        today: today,
      );
      expect(result.status, DeviationStatus.detected);
      final evidence = result.evidence! as InfrequentPeriodsEvidence;
      expect(evidence.periodStarts, 2);
      expect(evidence.windowStart, d(2025, 12, 30));
      expect(result.body, contains('2 period starts'));
      expectCareCopy(result);
    });

    test('three period starts in six months is not detected', () {
      final result = run(
        kind,
        periods: [
          period(d(2025, 11, 1), end: d(2025, 11, 5)),
          period(d(2026, 1, 20), end: d(2026, 1, 24)),
          period(d(2026, 3, 20), end: d(2026, 3, 24)),
          period(d(2026, 5, 20), end: d(2026, 5, 24)),
        ],
        today: today,
      );
      expect(result.status, DeviationStatus.notDetected);
    });

    test('history shorter than six months is insufficient', () {
      final result = run(
        kind,
        periods: [
          period(d(2026, 1, 15), end: d(2026, 1, 19)),
          period(d(2026, 5, 1), end: d(2026, 5, 5)),
        ],
        today: today,
      );
      expect(result.status, DeviationStatus.insufficientData);
    });

    test('history starting exactly at the window start is enough', () {
      final result = run(
        kind,
        periods: [period(d(2025, 12, 30), end: d(2026, 1, 3))],
        logs: [DailyLog(date: d(2026, 3, 1), energy: 'Low')],
        today: today,
      );
      expect(result.status, DeviationStatus.detected);
    });

    test('no records at all in the window is insufficient, not a finding', () {
      final result = run(
        kind,
        periods: [period(d(2025, 6, 1), end: d(2025, 6, 5))],
        today: today,
      );
      expect(result.status, DeviationStatus.insufficientData);
    });

    test('logs without period starts in the window are a finding', () {
      final result = run(
        kind,
        periods: [period(d(2025, 6, 1), end: d(2025, 6, 5))],
        logs: [DailyLog(date: d(2026, 4, 2), painLevel: 0)],
        today: today,
      );
      expect(result.status, DeviationStatus.detected);
      expect((result.evidence! as InfrequentPeriodsEvidence).periodStarts, 0);
    });

    test('an excluded cycle overlapping the window pauses the check', () {
      final result = run(
        kind,
        periods: [
          period(d(2025, 11, 1), end: d(2025, 11, 5), excluded: true),
          period(d(2026, 4, 1), end: d(2026, 4, 5)),
        ],
        today: today,
      );
      expect(result.status, DeviationStatus.insufficientData);
      expect(
        (result.evidence! as InfrequentPeriodsEvidence).excludedCycleInWindow,
        isTrue,
      );
    });
  });

  group('prolonged periods', () {
    const kind = CycleDeviationKind.prolongedPeriods;
    final today = d(2026, 6, 30);

    test('two periods of 10 days (inclusive) is detected', () {
      final result = run(
        kind,
        periods: [
          period(d(2026, 1, 10), end: d(2026, 1, 19)),
          period(d(2026, 3, 1), end: d(2026, 3, 12)),
          period(d(2026, 5, 1), end: d(2026, 5, 5)),
        ],
        today: today,
      );
      expect(result.status, DeviationStatus.detected);
      final evidence = result.evidence! as ProlongedPeriodsEvidence;
      expect(evidence.prolongedPeriods, 2);
      expect(evidence.measuredPeriods, 3);
      expect(evidence.longestPeriodDays, 12);
      expectCareCopy(result);
    });

    test('nine-day periods are not prolonged', () {
      final result = run(
        kind,
        periods: [
          period(d(2026, 1, 10), end: d(2026, 1, 18)),
          period(d(2026, 3, 1), end: d(2026, 3, 9)),
        ],
        today: today,
      );
      expect(result.status, DeviationStatus.worthNoting);
      expect(result.body, contains('Up to 8 days'));
      expect((result.evidence! as ProlongedPeriodsEvidence).longestPeriodDays, 9);
    });

    test('one prolonged period is worth noting, not a finding', () {
      final result = run(
        kind,
        periods: [
          period(d(2026, 1, 10), end: d(2026, 1, 25)),
          period(d(2026, 3, 1), end: d(2026, 3, 5)),
        ],
        today: today,
      );
      expect(result.isDetected, isFalse);
      expect(result.status, DeviationStatus.worthNoting);
    });

    test('periods without an end date are never measured', () {
      final result = run(
        kind,
        periods: [
          period(d(2026, 1, 10)),
          period(d(2026, 3, 1)),
          period(d(2026, 5, 1), end: d(2026, 5, 20)),
        ],
        today: today,
      );
      expect(result.status, DeviationStatus.worthNoting);
      final evidence = result.evidence! as ProlongedPeriodsEvidence;
      expect(evidence.unmeasuredPeriods, 2);
      expect(evidence.measuredPeriods, 1);
    });

    test('a future end date is not a measurement', () {
      final result = run(
        kind,
        periods: [
          period(d(2026, 6, 25), end: d(2026, 7, 10)),
          period(d(2026, 2, 1), end: d(2026, 2, 15)),
        ],
        today: today,
      );
      expect(result.status, isNot(DeviationStatus.detected));
      expect((result.evidence! as ProlongedPeriodsEvidence).unmeasuredPeriods, 1);
    });

    test('excluded periods are not counted', () {
      final result = run(
        kind,
        periods: [
          period(d(2026, 1, 10), end: d(2026, 1, 25), excluded: true),
          period(d(2026, 3, 1), end: d(2026, 3, 15)),
          period(d(2026, 5, 1), end: d(2026, 5, 5)),
        ],
        today: today,
      );
      expect(result.isDetected, isFalse);
      expect((result.evidence! as ProlongedPeriodsEvidence).excludedPeriods, 1);
    });

    test('periods before the six-month window are ignored', () {
      final result = run(
        kind,
        periods: [
          period(d(2025, 9, 1), end: d(2025, 9, 15)),
          period(d(2025, 10, 1), end: d(2025, 10, 15)),
        ],
        today: today,
      );
      expect(result.status, DeviationStatus.insufficientData);
    });
  });

  group('persistent spotting', () {
    const kind = CycleDeviationKind.persistentSpotting;
    final periods = [
      period(d(2026, 1, 1), end: d(2026, 1, 5)),
      period(d(2026, 1, 29), end: d(2026, 2, 2)),
      period(d(2026, 2, 26), end: d(2026, 3, 2)),
      period(d(2026, 3, 26), end: d(2026, 3, 30)),
    ];
    final today = d(2026, 4, 20);
    DailyLog spot(DateTime day) =>
        DailyLog(date: day, flow: FlowIntensity.spotting);
    DailyLog quiet(DateTime day) => DailyLog(date: day, flow: FlowIntensity.none);

    test('spotting between periods in two cycles is detected', () {
      final result = run(
        kind,
        periods: periods,
        logs: [spot(d(2026, 1, 15)), spot(d(2026, 2, 14)), spot(d(2026, 2, 15))],
        today: today,
      );
      expect(result.status, DeviationStatus.detected);
      final evidence = result.evidence! as PersistentSpottingEvidence;
      expect(evidence.cyclesWithSpotting, 2);
      expect(evidence.spottingDays, 3);
      expect(evidence.cyclesChecked, 4);
      expectCareCopy(result);
    });

    test('a "Spotting" symptom tag counts like spotting flow', () {
      final result = run(
        kind,
        periods: periods,
        logs: [
          DailyLog(date: d(2026, 1, 15), symptoms: const ['spotting ']),
          spot(d(2026, 4, 10)),
        ],
        today: today,
      );
      expect(result.status, DeviationStatus.detected);
    });

    test('spotting in one cycle only is not detected', () {
      final result = run(
        kind,
        periods: periods,
        logs: [spot(d(2026, 1, 15)), quiet(d(2026, 2, 14))],
        today: today,
      );
      expect(result.status, DeviationStatus.notDetected);
    });

    test('spotting inside a recorded period is not counted', () {
      final result = run(
        kind,
        periods: periods,
        logs: [spot(d(2026, 1, 4)), spot(d(2026, 2, 1)), quiet(d(2026, 3, 10))],
        today: today,
      );
      expect(result.status, isNot(DeviationStatus.detected));
      expect(
        (result.evidence! as PersistentSpottingEvidence).cyclesWithSpotting,
        0,
      );
    });

    test('without logs between periods the result is insufficient', () {
      final result = run(kind, periods: periods, today: today);
      expect(result.status, DeviationStatus.insufficientData);
      expect(result.body, isNot(contains('No spotting')));
    });

    test('an open-ended period gets a seven-day allowance', () {
      final open = [
        period(d(2026, 1, 1)),
        period(d(2026, 1, 29)),
        period(d(2026, 2, 26)),
      ];
      final withinAllowance = run(
        kind,
        periods: open,
        logs: [spot(d(2026, 1, 6)), spot(d(2026, 2, 4))],
        today: d(2026, 3, 20),
      );
      expect(withinAllowance.status, isNot(DeviationStatus.detected));

      final afterAllowance = run(
        kind,
        periods: open,
        logs: [spot(d(2026, 1, 12)), spot(d(2026, 2, 10))],
        today: d(2026, 3, 20),
      );
      expect(afterAllowance.status, DeviationStatus.detected);
    });

    test('logged bleeding extends an open-ended period', () {
      final open = [period(d(2026, 1, 1)), period(d(2026, 1, 29))];
      final result = run(
        kind,
        periods: open,
        logs: [
          for (var day = 7; day <= 9; day++)
            DailyLog(date: d(2026, 1, day), flow: FlowIntensity.light),
          spot(d(2026, 1, 10)),
          spot(d(2026, 2, 10)),
        ],
        today: d(2026, 2, 20),
      );
      // 1–9 Jan is bleeding, so 10 Jan spotting still continues it.
      final evidence = result.evidence! as PersistentSpottingEvidence;
      expect(evidence.cyclesWithSpotting, 1);
    });

    test('excluded cycles are skipped', () {
      final withExcluded = [
        period(d(2026, 1, 1), end: d(2026, 1, 5), excluded: true),
        period(d(2026, 1, 29), end: d(2026, 2, 2), excluded: true),
        period(d(2026, 2, 26), end: d(2026, 3, 2)),
      ];
      final result = run(
        kind,
        periods: withExcluded,
        logs: [spot(d(2026, 1, 15)), spot(d(2026, 2, 14)), spot(d(2026, 3, 15))],
        today: d(2026, 3, 20),
      );
      expect(result.status, isNot(DeviationStatus.detected));
      expect(
        (result.evidence! as PersistentSpottingEvidence).excludedCycles,
        2,
      );
    });
  });

  group('report', () {
    test('suppression pauses every check without evidence', () {
      final periods = fromLengths(d(2025, 1, 1), [20, 50, 28, 28, 28, 28]);
      final report = detectCycleDeviations(
        periods: periods,
        referenceDate: d(2025, 12, 31),
        suppression: DeviationSuppression.pregnancy,
      );
      expect(report.isSuppressed, isTrue);
      expect(report.hasFindings, isFalse);
      expect(report.results, hasLength(CycleDeviationKind.values.length));
      for (final result in report.results) {
        expect(result.status, DeviationStatus.suppressed);
        expect(result.evidence, isNull);
        expect(result.body, contains('paused'));
      }
    });

    test('one result per kind, in enum order', () {
      final report =
          detectCycleDeviations(periods: const [], referenceDate: d(2026, 1, 1));
      expect(
        report.results.map((r) => r.kind),
        CycleDeviationKind.values,
      );
      expect(
        report.results.map((r) => r.status),
        everyElement(DeviationStatus.insufficientData),
      );
    });

    test('records after the reference date are ignored', () {
      final periods = fromLengths(d(2025, 1, 1), [28, 28, 28, 28, 28, 45]);
      final cutoff = addCalendarDays(lastStart(periods), -1);
      final result = detectCycleDeviations(
        periods: periods,
        referenceDate: cutoff,
      ).of(CycleDeviationKind.irregularCycles);
      expect(result.status, DeviationStatus.insufficientData);
    });
  });
}

// Added with the middle result and the two new checks.
void newChecks() {
  CycleDeviationReport report(
    List<int> lengths, {
    int since = 10,
    int? age,
    DeviationSuppression suppression = DeviationSuppression.none,
  }) {
    final today = DateTime(2026, 6, 20);
    var start = addCalendarDays(today, -since);
    final periods = [CycleEvent(id: 'x', startDate: start)];
    for (var i = 0; i < lengths.length; i++) {
      start = addCalendarDays(start, -lengths[i]);
      periods.add(CycleEvent(id: '$i', startDate: start));
    }
    return detectCycleDeviations(
      periods: periods,
      referenceDate: today,
      age: age,
      suppression: suppression,
    );
  }

  DeviationStatus irregular(List<int> lengths, {int? age}) =>
      report(lengths, age: age).of(CycleDeviationKind.irregularCycles).status;
  CycleDeviationResult gap(List<int> lengths, int since) =>
      report(lengths, since: since).of(CycleDeviationKind.longGap);

  group('middle result', () {
    test('variation uses the range for the age', () {
      const eight = [28, 24, 32, 28, 28, 28];
      expect(irregular(eight, age: 30), DeviationStatus.worthNoting);
      expect(irregular(eight, age: 22), DeviationStatus.notDetected);
      expect(irregular(eight, age: 43), DeviationStatus.notDetected);
      expect(irregular([28, 27, 30, 28, 28, 28]), DeviationStatus.notDetected);
      expect(irregular([28, 20, 40, 28, 28, 28]), DeviationStatus.detected);
    });

    test('teenagers are compared with 21 to 45 days', () {
      expect(irregular([25, 40, 33, 28, 35, 30], age: 15),
          DeviationStatus.notDetected);
      expect(irregular([24, 45, 33, 28, 35, 30], age: 15),
          DeviationStatus.notDetected,
          reason: 'a wide spread is usual in the first years');
      expect(irregular([33, 40, 47, 40, 35, 38], age: 15),
          DeviationStatus.worthNoting);
    });

    test('is not counted as a finding', () {
      final result = report([28, 24, 32, 28, 28, 28], age: 30);
      expect(result.hasFindings, isFalse);
      expect(result.worthNoting.length, 1);
    });
  });

  test('two cycles under 21 days are noted, one is not', () {
    CycleDeviationResult frequent(List<int> lengths) =>
        report(lengths).of(CycleDeviationKind.frequentCycles);
    expect(frequent([19, 28, 20]).status, DeviationStatus.worthNoting);
    expect(frequent([19, 28, 28]).status, DeviationStatus.notDetected);
    expect(frequent([19]).status, DeviationStatus.insufficientData);
  });

  test('a long gap is measured against the person, and 90 days for all', () {
    const long = [55, 57, 54, 56, 55];
    expect(gap(long, 50).status, DeviationStatus.notDetected);
    expect(gap(long, 66).status, DeviationStatus.worthNoting);
    expect(gap(const [28, 28, 28], 45).status, DeviationStatus.notDetected);
    expect(gap(const [28, 28, 28], 46).status, DeviationStatus.worthNoting);
    expect(gap(long, 90).status, DeviationStatus.detected);
  });

  test('everything pauses after a birth or loss', () {
    final result = report(
      const [28, 28],
      since: 120,
      suppression: DeviationSuppression.postpartum,
    );
    expect(result.results.length, CycleDeviationKind.values.length);
    expect(result.isSuppressed, isTrue);
    expect(result.hasFindings, isFalse);
  });
}
