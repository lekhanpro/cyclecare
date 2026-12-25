import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/cycle_prediction_service.dart';
import 'package:cyclecare/features/tracking/domain/life_stage.dart';
import 'package:cyclecare/features/tracking/presentation/calendar_day_sheet.dart';
import 'package:cyclecare/features/tracking/presentation/home_insight.dart';
import 'package:cyclecare/features/tracking/presentation/home_status.dart';
import 'package:flutter_test/flutter_test.dart';

final _today = DateTime(2026, 6, 20);

CycleTrackerState _state(
  int cycleDay, {
  List<int> lengths = const [28, 28, 29, 27, 28, 28],
  TrackingGoal goal = TrackingGoal.trackPeriods,
  DateTime? through,
  bool open = false,
  List<DailyLog> logs = const [],
}) {
  var start = addCalendarDays(_today, 1 - cycleDay);
  final periods = [
    CycleEvent(
      id: '0',
      startDate: start,
      endDate: cycleDay > 5 && !open ? addCalendarDays(start, 4) : null,
      confirmedThrough: through,
    ),
  ];
  for (final (i, length) in lengths.indexed) {
    start = addCalendarDays(start, -length);
    periods.add(
      CycleEvent(
        id: '${i + 1}',
        startDate: start,
        endDate: addCalendarDays(start, 4),
      ),
    );
  }
  final preferences = CyclePreferences(goal: goal);
  return CycleTrackerState(
    periods: periods,
    logs: logs,
    preferences: preferences,
    prediction: const CyclePredictionService().buildPrediction(
      periods: periods,
      preferences: preferences,
      referenceDate: _today,
    ),
    selectedDate: _today,
    today: _today,
  );
}

EstimatePolicy _policy({
  TrackingGoal goal = TrackingGoal.trackPeriods,
  bool postpartum = false,
  bool hormonal = false,
  bool predict = true,
}) => resolveEstimatePolicy(
  goal: goal,
  pregnancyActive: false,
  postpartum: postpartum,
  hormonalContraception: hormonal,
  predictPeriods: predict,
);

void main() {
  test('no period yet asks for one and gives no dates', () {
    final status = HomeStatus.of(
      CycleTrackerState(
        periods: const [],
        logs: const [],
        preferences: const CyclePreferences(),
        prediction: null,
        selectedDate: _today,
        today: _today,
      ),
      _policy(),
    );
    expect(status.moment, HomeMoment.empty);
    expect(status.canExplain, isFalse);
    expect(status.cycleDay, isNull);
  });

  test('an active period counts its days', () {
    final status = HomeStatus.of(_state(3), _policy());
    expect(status.sentence, 'Period day 3');
    expect(status.detail, startsWith('Next estimated'));
  });

  test('the next period is a countdown with a range', () {
    final status = HomeStatus.of(_state(22), _policy());
    expect(status.sentence, 'Period in about 7 days');
    expect(status.detail, startsWith('Estimated '));
    expect(status.detail, contains(' to '));
    expect(status.canExplain, isTrue);
  });

  test('late is said in days, counted from the first estimate', () {
    final status = HomeStatus.of(_state(32), _policy());
    expect(status.moment, HomeMoment.late);
    expect(status.sentence, '3 days later than expected');
    expect(status.cycleDay, 32);
  });

  test('a long wait turns into a question, not a bigger number', () {
    final status = HomeStatus.of(_state(45), _policy());
    expect(status.moment, HomeMoment.countOnly);
    expect(status.sentence, 'Cycle day 45');
    expect(status.detail, contains('If one came, add it'));
  });

  test('on hormones and in perimenopause nothing is ever late', () {
    for (final policy in [
      _policy(hormonal: true),
      _policy(goal: TrackingGoal.perimenopause),
    ]) {
      final status = HomeStatus.of(_state(32), policy);
      expect(status.moment, HomeMoment.countOnly);
      expect(status.sentence, 'Cycle day 32');
      expect(status.sentence, isNot(contains('late')));
    }
  });

  test('predictions off leaves the cycle day and says why', () {
    final status = HomeStatus.of(_state(22), _policy(predict: false));
    expect(status.sentence, 'Cycle day 22');
    expect(status.detail, _policy(predict: false).explanation);
    expect(status.canExplain, isFalse);
  });

  test('after a pregnancy no cycle day is counted', () {
    final status = HomeStatus.of(_state(80), _policy(postpartum: true));
    expect(status.cycleDay, isNull);
    expect(status.sentence, isNot(contains('80')));
  });

  test('trying to conceive leads with fertile days, unless asked not to', () {
    final data = _state(4, goal: TrackingGoal.tryingToConceive);
    final policy = _policy(goal: TrackingGoal.tryingToConceive);
    // Day 4 is still the period; day 24 is past the fertile days.
    expect(HomeStatus.of(data, policy).moment, HomeMoment.period);
    final inside = _state(13, goal: TrackingGoal.tryingToConceive);
    expect(HomeStatus.of(inside, policy).sentence, 'You are in your estimated fertile days');
    expect(
      HomeStatus.of(inside, policy, fertile: false).sentence,
      startsWith('Period in about'),
    );
    final early = _state(7, goal: TrackingGoal.tryingToConceive);
    expect(
      HomeStatus.of(early, policy).sentence,
      startsWith('Most fertile days in about'),
    );
    final after = _state(24, goal: TrackingGoal.tryingToConceive);
    expect(HomeStatus.of(after, policy).sentence, startsWith('Period in'));
  });

  group('patternForToday', () {
    List<DailyLog> logs(int cycles, {String symptom = 'Headache'}) {
      final state = _state(20);
      return [
        for (var i = 1; i <= cycles; i++)
          DailyLog(
            date: addCalendarDays(state.periods[i].startDate, 19),
            symptoms: [symptom],
          ),
      ];
    }

    test('needs three past cycles', () {
      expect(patternForToday(_state(20, logs: logs(2))), isNull);
      final found = patternForToday(_state(20, logs: logs(3)))!;
      expect(found.symptom, 'Headache');
      expect((found.cycles, found.outOf), (3, 3));
    });

    test('counts only cycles with notes at this point', () {
      final state = _state(20);
      final found = patternForToday(
        _state(
          20,
          logs: [
            ...logs(3),
            DailyLog(
              date: addCalendarDays(state.periods[4].startDate, 19),
              symptoms: const ['Cramps'],
            ),
          ],
        ),
      )!;
      expect((found.cycles, found.outOf), (3, 4));
    });

    test('says nothing away from that point in the cycle', () {
      expect(patternForToday(_state(8, logs: const [])), isNull);
    });
  });

  group('DayPlace', () {
    final data = _state(22);

    test('places days of past cycles by their own length', () {
      final start = data.periods[1].startDate;
      final first = DayPlace.of(data, start, _policy())!;
      expect((first.cycleDay, first.phase), (1, CyclePhase.menstrual));
      final last = DayPlace.of(data, addCalendarDays(start, 27), _policy())!;
      expect((last.cycleDay, last.phase), (28, CyclePhase.luteal));
    });

    test('is empty before the first period and past the current cycle', () {
      final before = addCalendarDays(data.periods.last.startDate, -1);
      expect(DayPlace.of(data, before, _policy()), isNull);
      expect(
        DayPlace.of(data, addCalendarDays(_today, 60), _policy()),
        isNull,
      );
    });

    test('names no phase where phases may not be shown', () {
      final place = DayPlace.of(data, _today, _policy(hormonal: true))!;
      expect((place.cycleDay, place.phase), (22, null));
    });
  });
}
