import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/tracking/domain/cycle_length_model.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/cycle_prediction_service.dart';
import 'package:cyclecare/features/tracking/domain/day_probabilities.dart';
import 'package:cyclecare/features/tracking/domain/estimate_change.dart';
import 'package:cyclecare/features/tracking/domain/ovulation_signals.dart';
import 'package:flutter_test/flutter_test.dart';

final last = DateTime(2026, 6, 1);
DateTime on(int offset) => addCalendarDays(last, offset);

/// Oldest cycle first, ending with an open one that starts on [last].
List<CycleEvent> history(List<int> lengths, {Set<int> confirmed = const {}}) {
  final events = [CycleEvent(id: 'last', startDate: last)];
  var start = last;
  for (var i = lengths.length - 1; i >= 0; i--) {
    start = addCalendarDays(start, -lengths[i]);
    events.add(CycleEvent(
      id: '$i',
      startDate: start,
      lengthConfirmed: confirmed.contains(i),
    ));
  }
  return events;
}

CyclePrediction predict(
  List<int> lengths, {
  int day = 8,
  int stated = 28,
  List<DailyLog> logs = const [],
  Set<int> confirmed = const {},
  PredictionContext context = const PredictionContext(),
  CyclePreferences? preferences,
}) => const CyclePredictionService().buildPrediction(
  periods: history(lengths, confirmed: confirmed),
  preferences: preferences ?? CyclePreferences(averageCycleLength: stated),
  referenceDate: on(day),
  logs: logs,
  context: context,
)!;

int width(CyclePrediction p) =>
    calendarDaysBetween(p.nextPeriodEarliest!, p.nextPeriodLatest!) + 1;
int nextIn(CyclePrediction p) => calendarDaysBetween(last, p.nextPeriodStart);

DailyLog lh(int offset, [String result = 'Positive']) =>
    DailyLog(date: on(offset), ovulationTest: result);
DailyLog temperature(int offset, double celsius) => DailyLog(
  date: on(offset),
  temperatureCelsius: celsius,
  temperatureContext: const ['Usual conditions'],
);

void main() {
  const regular = [28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28, 28];

  group('length', () {
    test('learns steady cycles from 18 to 90 days without a cap', () {
      for (final length in [18, 21, 28, 35, 50, 60, 75, 90]) {
        final p = predict(List.filled(8, length), stated: length);
        expect(nextIn(p), closeTo(length, 1), reason: '$length');
      }
    });

    test('a steady 60-day cycle is found even with 28 in settings', () {
      expect(nextIn(predict(List.filled(6, 60))), closeTo(60, 3));
    });

    test('an unlogged period does not stretch the estimate', () {
      final p = predict([28, 28, 56, 28]);
      expect(nextIn(p), closeTo(28, 1));
      expect(p.missedPeriodGaps.single.eventId, '2');
      expect(p.missedPeriodGaps.single.days, 56);
      expect(p.isIrregular, isFalse);
    });

    test('a gap the person confirmed is taken as it is', () {
      final asked = predict([28, 28, 56, 28]);
      final kept = predict([28, 28, 56, 28], confirmed: {2});
      expect(kept.missedPeriodGaps, isEmpty);
      expect(width(kept), greaterThan(width(asked)));
    });

    test('one old forgotten period does not mark cycles irregular', () {
      expect(
        predict([28, 28, 56, 28, 28, 28, 28, 28]).isIrregular,
        isFalse,
      );
    });

    test('ranges widen with variation and little history', () {
      final steady = width(predict(regular));
      expect(steady, lessThanOrEqualTo(5));
      expect(width(predict([])), greaterThan(steady));
      expect(width(predict([24, 35, 27, 39, 25, 33])), greaterThan(steady + 4));
    });

    test('context widens the range', () {
      final lengths = [28, 30, 27];
      final plain = width(predict(lengths));
      expect(
        width(predict(lengths, context: const PredictionContext(polycystic: true))),
        greaterThan(plain),
      );
      expect(
        width(predict(lengths,
            preferences: const CyclePreferences(goal: TrackingGoal.perimenopause))),
        greaterThanOrEqualTo(plain),
      );
      expect(
        width(predict(lengths,
            context: PredictionContext(
              hormonesFrom: on(-400),
              hormonesUntil: on(-84),
            ))),
        greaterThanOrEqualTo(plain),
      );
    });

    test('bleeds on hormonal contraception are not used as cycles', () {
      final p = predict(
        [35, 35, 28, 28, 28],
        stated: 35,
        context: PredictionContext(hormonesFrom: on(-84), hormonesUntil: on(-1)),
      );
      expect(nextIn(p), greaterThan(32));
    });
  });

  group('while the period has not come', () {
    test('no estimate is ever in the past', () {
      for (var day = 0; day <= 150; day++) {
        final p = predict(regular, day: day);
        expect(p.nextPeriodStart.isBefore(on(day)), isFalse, reason: '$day');
        expect(p.nextPeriodLatest!.isBefore(on(day)), isFalse, reason: '$day');
        expect(p.cycleDay, day + 1);
      }
    });

    test('late begins after the first range, counted from the first estimate',
        () {
      final early = predict([27, 29, 28, 30, 27, 29]);
      final end = calendarDaysBetween(last, early.originalPeriodLatest!);
      expect(predict([27, 29, 28, 30, 27, 29], day: end).isLate, isFalse);
      final late = predict([27, 29, 28, 30, 27, 29], day: end + 1);
      expect(late.isLate, isTrue);
      expect(late.originalPeriodStart, early.originalPeriodStart);
      expect(
        late.daysLate,
        calendarDaysBetween(late.originalPeriodStart!, on(end + 1)),
      );
    });

    test('a missed log becomes the likelier reason, unless told not yet', () {
      expect(predict(regular, day: 28).missedLogProbability, lessThan(0.1));
      final weeks = predict(regular, day: 50);
      expect(weeks.missedLogProbability, greaterThan(0.5));
      expect(weeks.isTimingUnknown, isTrue);
      expect(weeks.timingUnknownReason, contains('add it'));
      final told = predict(
        regular,
        day: 50,
        context: PredictionContext(notYetOn: on(50)),
      );
      expect(told.missedLogProbability, 0);
      expect(told.nextPeriodStart.isAfter(on(50)), isTrue);
    });

    test('"not yet" today rules today out', () {
      final open = predict(regular, day: 28);
      final told = predict(
        regular,
        day: 28,
        context: PredictionContext(notYetOn: on(28)),
      );
      expect(open.days!.startsOn(on(28)), greaterThan(0));
      expect(told.days!.startsOn(on(28)), 0);
    });
  });

  group('ovulation signals', () {
    test('a late LH test moves the period, whatever the calendar says', () {
      final p = predict(regular, day: 31, logs: [lh(30)]);
      expect(p.ovulationSource, OvulationSource.lhTest);
      expect(p.ovulationDate, on(31));
      expect(
        calendarDaysBetween(p.ovulationDate, p.nextPeriodStart),
        greaterThanOrEqualTo(10),
      );
    });

    test('a later surge replaces an earlier one', () {
      final p = predict([40, 42, 39], stated: 40, day: 28, logs: [lh(13), lh(26)]);
      expect(p.ovulationDate, on(27));
      expect(p.ovulationEvidenceDate, on(26));
    });

    test('a positive test does not close the fertile window that day', () {
      final p = predict(regular, day: 15, logs: [lh(14)]);
      expect(p.fertileWindowEnd.isAfter(on(15)), isTrue);
    });

    test('a temperature rise is found with days missing', () {
      final p = predict(regular, day: 21, logs: [
        for (final i in [7, 8, 10, 11, 13, 15]) temperature(i, 36.4),
        for (final i in [16, 18, 19, 20]) temperature(i, 36.75),
      ]);
      expect(p.ovulationSource, OvulationSource.temperatureRise);
      expect(p.ovulationDate, on(15));
    });

    test('flat or noisy temperatures date nothing', () {
      final p = predict(regular, day: 21, logs: [
        for (var i = 5; i < 21; i++) temperature(i, 36.5 + (i % 3) * 0.05),
      ]);
      expect(p.ovulationSource, OvulationSource.calendar);
    });

    test('negative tests alone barely move the estimate', () {
      final p = predict(regular, day: 14, logs: [lh(12, 'Negative')]);
      expect(nextIn(p), closeTo(28, 1));
      expect(p.ovulationSource, OvulationSource.calendar);
    });
  });

  group('chances per day', () {
    test('add up and agree with the dates shown', () {
      final p = predict([27, 29, 28, 30, 27, 29]);
      final days = p.days!;
      final inRange = days.startsWithin(p.nextPeriodEarliest!, width(p));
      expect(inRange, inInclusiveRange(0.8, 0.95));
      expect(days.startsWithin(on(0), 45), closeTo(1, 0.05));
      for (var i = 0; i < 120; i++) {
        for (final chance in [
          days.startsOn(on(i)),
          days.periodOn(on(i)),
          days.fertileOn(on(i)),
          days.ovulationOn(on(i)),
        ]) {
          expect(chance, inInclusiveRange(0, 1));
        }
      }
      expect(days.periodOn(p.nextPeriodStart), greaterThan(0.4));
      expect(days.fertileOn(p.likelyFertileStart!), greaterThan(0.3));
      expect(days.fertileOn(p.ovulationDate), greaterThan(0.5));
    });

    test('later cycles are less certain', () {
      final p = predict([27, 29, 28, 30, 27, 29]);
      final widths = [
        for (final cycle in p.upcomingCycles)
          calendarDaysBetween(cycle.periodStartEarliest, cycle.periodStartLatest),
      ];
      expect(widths.length, 3);
      expect(widths[1], greaterThan(widths[0]));
      expect(widths[2], greaterThan(widths[1]));
    });

    test('shown percentages are rounded and never certain', () {
      expect(DayProbabilities.percent(0.01), isNull);
      expect(DayProbabilities.percent(0.12), 10);
      expect(DayProbabilities.percent(0.43), 40);
      expect(DayProbabilities.percent(0.999), 95);
    });

    test('the same input gives the same output', () {
      expect(
        predict([27, 31, 28]).days!.startsOn(on(29)),
        predict([27, 31, 28]).days!.startsOn(on(29)),
      );
      final posterior = CycleLengthModel.instance.learn(
        const [ObservedLength(28)],
        const LengthPrior(typical: 28.7, spread: 0.075),
      );
      expect(posterior.next.reduce((a, b) => a + b), closeTo(1, 1e-9));
    });
  });

  group('why the estimate changed', () {
    EstimateSnapshot snapshot(List<int> lengths, int day,
        {List<DailyLog> logs = const [], int stated = 28}) {
      final preferences = CyclePreferences(averageCycleLength: stated);
      return EstimateSnapshot.of(
        predict(lengths, day: day, logs: logs, stated: stated),
        today: on(day),
        lastStart: last,
        periods: history(lengths),
        preferences: preferences,
      );
    }

    test('says it in plain words', () {
      final before = snapshot(regular, 20);
      expect(EstimateChange.between(before, snapshot(regular, 20)), isNull);
      final passed = EstimateChange.between(before, snapshot(regular, 31))!;
      expect(passed.reason, EstimateChangeReason.noPeriodYet);
      expect(passed.summary, contains('later'));
      final signal = EstimateChange.between(
        before,
        snapshot(regular, 21, logs: [lh(20)]),
      )!;
      expect(signal.reason, EstimateChangeReason.ovulationSignal);
      expect(signal.because, contains('positive ovulation test on Jun 21'));
      final edited = EstimateChange.between(before, snapshot([28, 33, 33], 20))!;
      expect(edited.reason, EstimateChangeReason.historyEdited);
      final settings = EstimateChange.between(
        snapshot([], 5),
        snapshot([], 5, stated: 34),
      )!;
      expect(settings.reason, EstimateChangeReason.settingsChanged);
    });

    test('survives storage', () {
      final before = snapshot(regular, 20, logs: [lh(15)]);
      final copy = EstimateSnapshot.fromJson(before.toJson())!;
      expect(copy.toJson(), before.toJson());
      expect(EstimateSnapshot.fromJson({'on': 'x'}), isNull);
    });
  });
}
