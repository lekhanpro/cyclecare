import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/cycle_prediction_service.dart';
import 'package:cyclecare/features/tracking/domain/ovulation_signals.dart';
import 'package:flutter_test/flutter_test.dart';

DateTime d(int month, int day) => DateTime(2026, month, day);
DateTime plus(DateTime day, int days) =>
    DateTime(day.year, day.month, day.day + days);

/// Period starts from [lengths] (oldest cycle first), ending with an open
/// cycle that starts on [lastStart].
List<CycleEvent> fromLengths(DateTime lastStart, List<int> lengths) {
  final starts = <DateTime>[lastStart];
  for (final length in lengths.reversed) {
    starts.add(plus(starts.last, -length));
  }
  return [
    for (var i = 0; i < starts.length; i++)
      CycleEvent(id: 'p$i', startDate: starts[i]),
  ];
}

const service = CyclePredictionService();
const prefs = CyclePreferences(averageCycleLength: 28, averagePeriodLength: 5);

DailyLog lh(DateTime day) => DailyLog(date: day, ovulationTest: 'Positive');
DailyLog temp(DateTime day, double c, {bool disturbed = false}) => DailyLog(
      date: day,
      temperatureCelsius: c,
      temperatureContext: [disturbed ? 'Illness' : 'Usual conditions'],
    );

void main() {
  final today = d(6, 10);
  final lastStart = d(6, 1);

  group('next period range', () {
    test('a steady history gives a narrow range around the estimate', () {
      final p = service.buildPrediction(
        periods: fromLengths(lastStart, [28, 28, 28, 28, 28, 28, 28]),
        preferences: prefs,
        referenceDate: today,
      )!;
      expect(p.nextPeriodStart, plus(lastStart, 28));
      expect(p.periodRangeDays, inInclusiveRange(1, 2));
      expect(p.nextPeriodEarliest, plus(p.nextPeriodStart, -p.periodRangeDays));
      expect(p.nextPeriodLatest, plus(p.nextPeriodStart, p.periodRangeDays));
      expect(p.confidenceLabel, 'High');
    });

    test('a variable history gives a wider range', () {
      final steady = service.buildPrediction(
        periods: fromLengths(lastStart, [28, 29, 28, 27, 28, 29]),
        preferences: prefs,
        referenceDate: today,
      )!;
      final variable = service.buildPrediction(
        periods: fromLengths(lastStart, [24, 33, 27, 35, 25, 31]),
        preferences: prefs,
        referenceDate: today,
      )!;
      expect(variable.periodRangeDays, greaterThan(steady.periodRangeDays));
      expect(variable.periodRangeDays, lessThanOrEqualTo(10));
    });

    test('little history gives a wide range and says so', () {
      final none = service.buildPrediction(
        periods: [CycleEvent(id: 'a', startDate: lastStart)],
        preferences: prefs,
        referenceDate: today,
      )!;
      expect(none.periodRangeDays, greaterThanOrEqualTo(4));
      expect(none.confidenceLabel, 'Learning');
      final two = service.buildPrediction(
        periods: fromLengths(lastStart, [29, 30]),
        preferences: prefs,
        referenceDate: today,
      )!;
      expect(two.periodRangeDays, lessThanOrEqualTo(none.periodRangeDays));
      expect(two.confidenceLabel, 'Low');
    });

    test('three logged cycles still read as low confidence', () {
      final p = service.buildPrediction(
        periods: fromLengths(lastStart, [28, 28, 28]),
        preferences: prefs,
        referenceDate: today,
      )!;
      expect(p.confidenceLabel, 'Low');
    });

    test('newer cycles count for more than older ones', () {
      double longerChance(List<int> oldestFirst) {
        final p = service.buildPrediction(
          periods: fromLengths(lastStart, oldestFirst),
          preferences: prefs,
          referenceDate: today,
        )!;
        return p.days!.startsWithin(plus(lastStart, 30), 8);
      }

      const short = [26, 26, 26, 26, 26, 26];
      const long = [32, 32, 32, 32, 32, 32];
      expect(
        longerChance([...short, ...long]),
        greaterThan(longerChance([...long, ...short])),
      );
    });

    test('an unusual cycle is set aside, not averaged in', () {
      final p = service.buildPrediction(
        periods: fromLengths(lastStart, [28, 28, 57, 28, 28, 28]),
        preferences: prefs,
        referenceDate: today,
      )!;
      expect(p.averageCycleLength, 28);
      expect(p.outlierCycles, 1);
      expect(p.cyclesTracked, 6, reason: 'the cycle stays in the record');
      expect(p.estimateExplanation, contains('set aside'));
    });

    test('excluded cycles do not inform the estimate', () {
      final periods = fromLengths(lastStart, [28, 28, 40, 28]);
      final excluded = [
        for (final p in periods)
          p.startDate == plus(lastStart, -68)
              ? CycleEvent(
                  id: p.id,
                  startDate: p.startDate,
                  excludeFromPredictions: true,
                )
              : p,
      ];
      final p = service.buildPrediction(
        periods: excluded,
        preferences: prefs,
        referenceDate: today,
      )!;
      expect(p.cyclesTracked, 3);
      expect(p.averageCycleLength, 28);
    });

    test('late begins after the range and is counted from the first estimate',
        () {
      final p = service.buildPrediction(
        periods: fromLengths(lastStart, [28, 28, 28, 28, 28, 28]),
        preferences: prefs,
        referenceDate: plus(lastStart, 29),
      )!;
      // One day past the likeliest day is ordinary variation, not late.
      expect(p.isLate, isFalse);
      expect(p.originalPeriodStart, plus(lastStart, 28));
      expect(p.nextPeriodStart.isBefore(plus(lastStart, 29)), isFalse);
      final later = service.buildPrediction(
        periods: fromLengths(lastStart, [28, 28, 28, 28, 28, 28]),
        preferences: prefs,
        referenceDate: plus(lastStart, 33),
      )!;
      expect(later.isLate, isTrue);
      expect(later.daysLate, 5);
    });

    test('the range grows for cycles further ahead', () {
      final p = service.buildPrediction(
        periods: fromLengths(lastStart, [27, 29, 28, 30, 27, 29]),
        preferences: prefs,
        referenceDate: today,
      )!;
      final ranges = p.upcomingCycles.map((c) => c.rangeDays).toList();
      expect(ranges.first, p.periodRangeDays);
      expect(ranges.last, greaterThanOrEqualTo(ranges.first));
      expect(p.upcomingCycles.last.periodStartEarliest,
          plus(p.upcomingCycles.last.periodStart, -ranges.last));
    });

    test('explanations never promise certainty or contraception', () {
      final p = service.buildPrediction(
        periods: fromLengths(lastStart, [28, 28, 28, 28]),
        preferences: prefs,
        referenceDate: today,
      )!;
      expect(p.estimateExplanation, contains('estimates'));
      expect(p.estimateExplanation, contains('never a contraceptive guide'));
      expect(p.estimateExplanation.toLowerCase(), isNot(contains('safe day')));
    });
  });

  group('luteal length', () {
    test('defaults to the typical 13 days, not 14', () {
      const fresh = CyclePreferences();
      expect(fresh.lutealPhaseLength, 13);
      expect(fresh.lutealPhaseLengthChosen, isFalse);
      final p = service.buildPrediction(
        periods: fromLengths(lastStart, [28, 28, 28, 28]),
        preferences: prefs,
        referenceDate: today,
      )!;
      expect(p.lutealLength, 13);
      expect(p.lutealSource, LutealSource.typical);
      expect(p.ovulationDate, plus(p.nextPeriodStart, -13));
    });

    test('stored records migrate without losing a chosen value', () {
      // Before the marker, 14 was the untouched default.
      final old = CyclePreferences.fromJson({'lutealPhaseLength': 14});
      expect(old.lutealPhaseLength, 13);
      expect(old.lutealPhaseLengthChosen, isFalse);
      final chosen = CyclePreferences.fromJson({'lutealPhaseLength': 12});
      expect(chosen.lutealPhaseLength, 12);
      expect(chosen.lutealPhaseLengthChosen, isTrue);
      final explicit = CyclePreferences.fromJson({
        'lutealPhaseLength': 14,
        'lutealPhaseLengthChosen': true,
      });
      expect(explicit.lutealPhaseLength, 14);
      expect(explicit.lutealPhaseLengthChosen, isTrue);
      final roundTrip = CyclePreferences.fromJson(explicit.toJson());
      expect(roundTrip.lutealPhaseLength, 14);
      expect(roundTrip.lutealPhaseLengthChosen, isTrue);
    });

    test('setting it in settings marks it as chosen', () {
      const fresh = CyclePreferences();
      expect(fresh.copyWith(lutealPhaseLength: 11).lutealPhaseLengthChosen,
          isTrue);
      expect(fresh.copyWith(averageCycleLength: 30).lutealPhaseLengthChosen,
          isFalse);
    });

    test('the person\'s own setting is used until signals exist', () {
      final p = service.buildPrediction(
        periods: fromLengths(lastStart, [28, 28, 28, 28]),
        preferences: prefs.copyWith(lutealPhaseLength: 11),
        referenceDate: today,
      )!;
      expect(p.lutealLength, 11);
      expect(p.lutealSource, LutealSource.yourSetting);
    });

    test('learns from LH tests in completed cycles, shrunk toward the prior',
        () {
      // Three completed 28-day cycles, each with a positive LH test on day
      // 16: ovulation day 17, luteal 28 - 16 = 12 days... computed below.
      final periods = fromLengths(lastStart, [28, 28, 28]);
      final starts = periods.map((p) => p.startDate).toList()..sort();
      final logs = [
        for (var i = 0; i < 3; i++) lh(plus(starts[i], 16)),
      ];
      final estimates = estimateOvulations(
        periods: periods,
        logs: logs,
        through: today,
      );
      expect(estimates.where((e) => e.isComplete), hasLength(3));
      // Positive on offset 16 → ovulation offset 17 → 28 - 17 = 11 days.
      expect(estimates.first.lutealDays, 11);
      final luteal = estimateLutealLength(
        preferences: prefs,
        periods: periods,
        logs: logs,
        through: today,
      );
      // (13 × 2 + 11 × 3) / 5 = 11.8 → 12.
      expect(luteal.days, 12);
      expect(luteal.source, LutealSource.learned);
      expect(luteal.observations, 3);
    });

    test('implausible and excluded observations are ignored', () {
      final periods = fromLengths(lastStart, [28, 28, 28]);
      final starts = periods.map((p) => p.startDate).toList()..sort();
      final excluded = [
        for (final p in periods)
          p.startDate == starts[1]
              ? CycleEvent(
                  id: p.id, startDate: p.startDate, excludeFromPredictions: true)
              : p,
      ];
      final logs = [
        // Cycle day 5: luteal of 22 days — not a usable observation.
        lh(plus(starts[0], 4)),
        // In the excluded cycle.
        lh(plus(starts[1], 14)),
      ];
      final luteal = estimateLutealLength(
        preferences: prefs,
        periods: excluded,
        logs: logs,
        through: today,
      );
      expect(luteal.source, LutealSource.typical);
      expect(luteal.observations, 0);
    });
  });

  group('signals in the cycle in progress', () {
    test('a positive LH test dates ovulation and re-anchors the window', () {
      final periods = fromLengths(lastStart, [28, 28, 28, 28, 28, 28]);
      final positive = plus(lastStart, 15);
      final p = service.buildPrediction(
        periods: periods,
        preferences: prefs,
        logs: [lh(positive)],
        referenceDate: plus(lastStart, 16),
      )!;
      expect(p.ovulationSource, OvulationSource.lhTest);
      expect(p.ovulationDate, plus(positive, 1));
      // At least the five days before ovulation and the day itself. It stays
      // open after the estimated day: a positive test gives only a 50-60%
      // chance of ovulation within a day (Leiva et al. 2017).
      expect(p.fertileWindowStart.isAfter(plus(p.ovulationDate, -5)), isFalse);
      expect(p.fertileWindowEnd.isBefore(p.ovulationDate), isFalse);
      // Ovulation on offset 16 + 13 = 29 fused with the calendar's 28.
      expect(p.expectedCurrentCycleLength, inInclusiveRange(28, 29));
      expect(p.ovulationBasis, contains('LH'));
    });

    test('an LH positive on cycle days 1-3 is not used', () {
      final p = service.buildPrediction(
        periods: fromLengths(lastStart, [28, 28, 28, 28]),
        preferences: prefs,
        logs: [lh(plus(lastStart, 1))],
        referenceDate: today,
      )!;
      expect(p.ovulationSource, OvulationSource.calendar);
    });

    test('a sustained undisturbed temperature rise dates ovulation', () {
      final logs = <DailyLog>[
        for (var i = 8; i < 14; i++) temp(plus(lastStart, i), 36.4),
        for (var i = 14; i < 17; i++) temp(plus(lastStart, i), 36.75),
      ];
      final p = service.buildPrediction(
        periods: fromLengths(lastStart, [28, 28, 28, 28]),
        preferences: prefs,
        logs: logs,
        referenceDate: plus(lastStart, 17),
      )!;
      expect(p.ovulationSource, OvulationSource.temperatureRise);
      expect(p.ovulationDate, plus(lastStart, 13));
    });

    test('disturbed readings cannot establish a rise', () {
      final logs = <DailyLog>[
        for (var i = 8; i < 14; i++) temp(plus(lastStart, i), 36.4),
        for (var i = 14; i < 17; i++)
          temp(plus(lastStart, i), 36.75, disturbed: true),
      ];
      final p = service.buildPrediction(
        periods: fromLengths(lastStart, [28, 28, 28, 28]),
        preferences: prefs,
        logs: logs,
        referenceDate: plus(lastStart, 17),
      )!;
      expect(p.ovulationSource, OvulationSource.calendar);
    });

    test('a gap in daily readings cannot establish a rise', () {
      final readings = <DateTime, double>{
        for (var i = 0; i < 6; i++) plus(lastStart, i): 36.4,
        // Day 6 missing.
        for (var i = 7; i < 10; i++) plus(lastStart, i): 36.8,
      };
      expect(sustainedTemperatureRise(readings), isNull);
    });
  });
}
