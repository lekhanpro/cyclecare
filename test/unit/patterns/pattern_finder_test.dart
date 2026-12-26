import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/patterns/domain/exact_tests.dart';
import 'package:cyclecare/features/patterns/domain/pattern_finder.dart';
import 'package:cyclecare/features/patterns/domain/pattern_items.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:flutter_test/flutter_test.dart';

import 'simulated_people.dart';

void main() {
  group('exact tests', () {
    test("one stratum is Fisher's exact test", () {
      // R: fisher.test(matrix(c(8, 1, 2, 5), 2))$p.value = 0.03496503
      final p = stratifiedExactTest(const [
        StratumTable(total: 16, exposed: 10, outcomes: 9, both: 8),
      ]).p;
      expect(p, closeTo(0.034965, 1e-5));
      // R: fisher.test(matrix(c(3, 1, 1, 3), 2))$p.value = 0.4857143
      expect(
        stratifiedExactTest(const [
          StratumTable(total: 8, exposed: 4, outcomes: 4, both: 3),
        ]).p,
        closeTo(0.485714, 1e-5),
      );
    });

    test('a stratum with fixed margins adds nothing', () {
      const table = StratumTable(total: 16, exposed: 10, outcomes: 9, both: 8);
      final alone = stratifiedExactTest(const [table]);
      final withFixed = stratifiedExactTest(const [
        table,
        StratumTable(total: 5, exposed: 0, outcomes: 3, both: 0),
        StratumTable(total: 4, exposed: 4, outcomes: 2, both: 2),
      ]);
      expect(withFixed.p, closeTo(alone.p, 1e-12));
      expect(withFixed.observed, 10);
    });

    test('strata that each lean the same way add up', () {
      const one = StratumTable(total: 30, exposed: 10, outcomes: 10, both: 6);
      final single = stratifiedExactTest(const [one]).p;
      final three = stratifiedExactTest(const [one, one, one]).p;
      expect(three, lessThan(single));
    });

    test('Benjamini–Hochberg matches R p.adjust', () {
      // R: p.adjust(c(0.01, 0.04, 0.03, 0.005), "BH")
      expect(benjaminiHochberg([0.01, 0.04, 0.03, 0.005]), [
        closeTo(0.02, 1e-12),
        closeTo(0.04, 1e-12),
        closeTo(0.04, 1e-12),
        closeTo(0.02, 1e-12),
      ]);
      expect(benjaminiHochberg([]), isEmpty);
    });

    test('erfc is accurate in the tail', () {
      expect(erfc(0), closeTo(1, 1e-7));
      expect(erfc(1), closeTo(0.1572992, 1e-7));
      expect(erfc(3), closeTo(2.209050e-5, 1e-10));
      expect(erfc(-1), closeTo(1.8427008, 1e-7));
    });

    test('spells can only make a p-value larger', () {
      const strata = [
        StratumTable(total: 100, exposed: 20, outcomes: 30, both: 12),
      ];
      final exact = stratifiedExactTest(strata);
      expect(spellAdjustedP(exact, strata, rhoA: 0, rhoB: 0.5), exact.p);
      expect(
        spellAdjustedP(exact, strata, rhoA: 0.6, rhoB: 0.6),
        greaterThan(exact.p),
      );
    });
  });

  group('words', () {
    test('the sentence has the counts and never a cause', () {
      final link = PatternLink(
        exposure: shortSleep,
        outcome: symptomItem('Headache'),
        nextDay: true,
        withCount: 9,
        withDays: 20,
        otherCount: 11,
        otherDays: 80,
        p: 0.001,
        q: 0.01,
        stratified: true,
      );
      expect(
        link.sentence,
        'On days after under 6 hours of sleep you logged headache 9 times '
        'out of 20, otherwise 11 out of 80.',
      );
      expect(link.title, 'Under 6 hours of sleep, then headache the next day');
      expect(link.more, isTrue);
      for (final text in [link.sentence, link.title, link.direction]) {
        expect(
          text.toLowerCase(),
          isNot(matches(RegExp(r'caus|because|leads? to|treat|should|try'))),
        );
      }
    });

    test('same day, logged things and cycle position read naturally', () {
      PatternLink make(PatternItem a, PatternItem b) => PatternLink(
        exposure: a,
        outcome: b,
        nextDay: false,
        withCount: 1,
        withDays: 12,
        otherCount: 30,
        otherDays: 90,
        p: 0.001,
        q: 0.01,
        stratified: false,
      );
      expect(
        make(symptomItem('Headache'), symptomItem('Nausea')).sentence,
        'On days you logged headache you also logged nausea once out of 12, '
        'otherwise 30 out of 90.',
      );
      expect(
        make(periodDays, symptomItem('Cramps')).sentence,
        'On your period days you logged cramps once out of 12, otherwise 30 '
        'out of 90.',
      );
      expect(make(periodDays, symptomItem('Cramps')).more, isFalse);
    });
  });

  group('day table', () {
    final day0 = DateTime(2026, 3, 1);
    DailyLog on(int d, {List<String> symptoms = const [], double? sleep}) =>
        DailyLog(
          date: addCalendarDays(day0, d),
          symptoms: symptoms,
          sleepHours: sleep,
        );

    test('a day that was not logged is not a day without', () {
      final table = DayTable.build(
        logs: [
          on(0, symptoms: ['Headache']),
          on(3, symptoms: ['Cramps']),
        ],
        periods: const [],
      );
      expect(table.length, 4);
      expect(table.loggedDays, 2);
      final headache = symptomItem('Headache');
      expect(table.known[headache], [true, false, false, true]);
      expect(table.has[headache], [true, false, false, false]);
    });

    test('a measure is known only where it was recorded', () {
      final table = DayTable.build(
        logs: [
          on(0, sleep: 5),
          on(1, symptoms: ['Headache']),
          on(2, sleep: 8),
        ],
        periods: const [],
      );
      expect(table.known[shortSleep], [true, false, true]);
      expect(table.has[shortSleep], [true, false, false]);
    });

    test('words a person added stay out unless private is shown', () {
      final logs = [
        on(0, symptoms: ['Headache', 'Work deadline']),
      ];
      final hidden = DayTable.build(logs: logs, periods: const []);
      expect(
        hidden.items.map((i) => i.id),
        isNot(contains('symptom:Work deadline')),
      );
      final shown = DayTable.build(
        logs: logs,
        periods: const [],
        includePrivate: true,
      );
      expect(shown.items.map((i) => i.id), contains('symptom:Work deadline'));
    });

    test('cycle position comes from recorded periods only', () {
      final table = DayTable.build(
        logs: [
          for (var d = 0; d < 20; d++) on(d, symptoms: ['Acne']),
        ],
        periods: [
          CycleEvent(
            id: 'a',
            startDate: addCalendarDays(day0, 10),
            endDate: addCalendarDays(day0, 14),
            flow: FlowIntensity.medium,
          ),
        ],
      );
      expect(table.position[2], CyclePosition.other);
      expect(table.position[3], CyclePosition.before);
      expect(table.position[9], CyclePosition.before);
      expect(table.position[10], CyclePosition.periodEarly);
      expect(table.position[12], CyclePosition.periodLater);
      expect(table.position[15], CyclePosition.other);
      expect(table.items, contains(periodDays));
      final quiet = DayTable.build(
        logs: [
          for (var d = 0; d < 20; d++) on(d, symptoms: ['Acne']),
        ],
        periods: const [],
        includeCycle: false,
      );
      expect(quiet.items, isNot(contains(periodDays)));
    });
  });

  test('nothing is looked at before enough days are logged', () {
    final person = SimulatedPerson(1, days: 50, plantSleepHeadache: 0.6)
      ..build();
    final report = findPatternsFor(
      PatternInput(logs: person.logs, periods: person.periods),
    );
    expect(report.enoughDays, isFalse);
    expect(report.links, isEmpty);
    expect(report.daysToGo, greaterThan(0));
  });

  // ── Simulated people ─────────────────────────────────────────────────────
  //
  // The numbers printed here are quoted in docs/architecture/
  // cloud-feat-patterns.md. The bounds are set a little above what was
  // measured, so a change that makes the finder looser fails.

  test('people with no links almost never see one (500 people)', () {
    var seen = 0, links = 0;
    for (var seed = 0; seed < 500; seed++) {
      final person = SimulatedPerson(
        seed,
        days: 120 + (seed * 7) % 300,
        cycleDriven: false,
      )..build();
      final report = findPatternsFor(
        PatternInput(logs: person.logs, periods: person.periods),
      );
      if (report.links.isNotEmpty) seen++;
      links += report.links.length;
    }
    // ignore: avoid_print
    print('No links at all: $seen of 500 people saw one ($links links)');
    expect(seen / 500, lessThanOrEqualTo(0.025));
  });

  test('things that only follow the cycle are not linked to each other '
      '(500 people)', () {
    var seen = 0, links = 0, cycleLinks = 0;
    for (var seed = 0; seed < 500; seed++) {
      final person = SimulatedPerson(5000 + seed, days: 120 + (seed * 7) % 300)
        ..build();
      final report = findPatternsFor(
        PatternInput(logs: person.logs, periods: person.periods),
      );
      final pairs = report.links.where((l) => !l.exposure.isCycle);
      if (pairs.isNotEmpty) seen++;
      links += pairs.length;
      cycleLinks += report.links.length - pairs.length;
    }
    // ignore: avoid_print
    print(
      'Cycle-driven, no links between things: $seen of 500 people saw one '
      '($links false links, $cycleLinks true cycle links)',
    );
    expect(seen / 500, lessThanOrEqualTo(0.025));
    expect(cycleLinks, greaterThan(500));
  });

  test('planted links are found (200 people each)', () {
    final lines = <String>[];
    double power(int days, double size, String id) {
      var found = 0;
      for (var seed = 0; seed < 200; seed++) {
        final person = SimulatedPerson(
          20000 + seed,
          days: days,
          steady: true,
          plantSleepHeadache: size,
          plantWaterBloating: size,
        )..build();
        final report = findPatternsFor(
          PatternInput(logs: person.logs, periods: person.periods),
        );
        if (report.links.any((l) => l.id == id)) found++;
      }
      lines.add('$days days, +${(size * 100).round()} points, $id: $found/200');
      return found / 200;
    }

    const sleep = 'sleep:short>symptom:Headache+1';
    const water = 'water:low>symptom:Bloating';
    final results = {
      for (final days in [180, 365, 730])
        for (final size in [0.2, 0.3])
          (days, size): (power(days, size, sleep), power(days, size, water)),
    };
    // ignore: avoid_print
    print(lines.join('\n'));
    expect(results[(365, 0.3)]!.$2, greaterThan(0.5));
    expect(results[(730, 0.3)]!.$1, greaterThan(0.5));
    expect(results[(730, 0.3)]!.$2, greaterThan(0.85));
  });
}
