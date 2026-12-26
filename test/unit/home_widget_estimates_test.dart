import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/life_stage.dart';
import 'package:cyclecare/features/widgets/domain/home_widget_snapshot.dart';
import 'package:flutter_test/flutter_test.dart';

// Found in the sweep after review 3.1: the home screen widget named phases on
// hormonal contraception, while late, and when no date can be estimated.
void main() {
  const builder = HomeWidgetSnapshotBuilder();
  final today = DateTime(2026, 12, 25);
  const preferences = CyclePreferences(onboardingCompleted: true);
  const phaseWords = ['Follicular', 'Luteal', 'Ovulation', 'PMS', 'Fertile'];

  /// Six 28-day cycles; today is day [cycleDay].
  List<CycleEvent> periods(int cycleDay) {
    final last = addCalendarDays(today, 1 - cycleDay);
    return [
      for (var i = 0; i <= 6; i++)
        CycleEvent(
          id: 'p$i',
          startDate: addCalendarDays(last, -28 * i),
          endDate: addCalendarDays(last, -28 * i + 4),
        ),
    ];
  }

  EstimatePolicy policy({bool hormonal = false, TrackingGoal? goal}) =>
      resolveEstimatePolicy(
        goal: goal ?? TrackingGoal.trackPeriods,
        pregnancyActive: false,
        postpartum: false,
        hormonalContraception: hormonal,
        predictPeriods: true,
      );

  String today0(List<CycleEvent> p, EstimatePolicy policy) {
    final e = builder
        .build(
          periods: p,
          preferences: preferences,
          today: today,
          policy: policy,
          days: 1,
        )
        .entries
        .first;
    return '${e.title} ${e.big} ${e.subtitle} ${e.detail} ${e.phase}';
  }

  test('ordinary day names its phase', () {
    expect(today0(periods(20), policy()), contains('Luteal'));
  });

  test('hormonal contraception: no phase or PMS window', () {
    for (final day in [10, 20, 26]) {
      final words = today0(periods(day), policy(hormonal: true));
      for (final w in phaseWords) {
        expect(words, isNot(contains(w)), reason: 'day $day: $words');
      }
    }
  });

  test('late: no phase', () {
    final words = today0(periods(36), policy());
    for (final w in phaseWords) {
      expect(words, isNot(contains(w)), reason: words);
    }
  });

  test('timing unknown: no date', () {
    final words = today0(periods(61), policy());
    expect(words, isNot(contains('Period')));
    expect(words, contains('Day 61'));
  });

  test('late in perimenopause is not called late', () {
    final words = today0(periods(36), policy(goal: TrackingGoal.perimenopause));
    expect(words, isNot(contains('Period estimate was')));
  });
}
