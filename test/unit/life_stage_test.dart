import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/life_stage.dart';
import 'package:flutter_test/flutter_test.dart';

EstimatePolicy policy({
  TrackingGoal goal = TrackingGoal.trackPeriods,
  bool pregnant = false,
  bool postpartum = false,
  bool hormonal = false,
  bool predict = true,
  bool fertility = true,
}) => resolveEstimatePolicy(
  goal: goal,
  pregnancyActive: pregnant,
  postpartum: postpartum,
  hormonalContraception: hormonal,
  predictPeriods: predict,
  showFertility: fertility,
);

void main() {
  test('pregnancy pauses everything, however it was switched on', () {
    for (final p in [
      policy(pregnant: true),
      policy(goal: TrackingGoal.pregnancy),
      policy(pregnant: true, hormonal: true, postpartum: true),
    ]) {
      expect(p.stage, LifeStage.pregnant);
      expect([p.period, p.fertility, p.late, p.phases], everyElement(isFalse));
      expect(p.explanation, isNotNull);
    }
  });

  test('hormonal contraception hides fertility and lateness only', () {
    final p = policy(hormonal: true);
    expect(p.period, isTrue);
    expect([p.fertility, p.late, p.phases], everyElement(isFalse));
  });

  test('after a pregnancy, estimates wait for a period', () {
    expect(policy(postpartum: true).period, isFalse);
  });

  test('perimenopause is never told a period is late', () {
    final p = policy(goal: TrackingGoal.perimenopause);
    expect(p.period, isTrue);
    expect(p.late, isFalse);
  });

  test('predictions and fertility can be turned off', () {
    expect(policy(predict: false).period, isFalse);
    expect(policy(fertility: false).fertility, isFalse);
    expect(policy().explanation, isNull);
  });

  test('calendar days ignore clock changes', () {
    // The clocks move on 8 March 2026 (New York) and 29 March 2026 (London).
    for (final start in [DateTime(2026, 3, 1), DateTime(2026, 10, 20)]) {
      expect(calendarDaysBetween(start, addCalendarDays(start, 28)), 28);
      final days = calendarDayRange(start, addCalendarDays(start, 40)).toList();
      expect(days, hasLength(41));
      expect(days.toSet(), hasLength(41));
      expect(days.every((d) => d.hour == 0), isTrue);
    }
  });
}
