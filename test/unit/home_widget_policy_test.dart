import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/life_stage.dart';
import 'package:cyclecare/features/widgets/domain/home_widget_snapshot.dart';
import 'package:flutter_test/flutter_test.dart';

// Review: the home screen widget must obey the same EstimatePolicy as Home.
// After a pregnancy ended the goal goes back to "track periods", so the goal
// alone is not enough to keep a period countdown off the home screen.
void main() {
  const builder = HomeWidgetSnapshotBuilder();
  final today = DateTime(2026, 12, 25);
  final periods = [
    for (var i = 1; i <= 6; i++)
      CycleEvent(
        id: 'p$i',
        startDate: DateTime(2026, 6, 1 - 28 * i),
        endDate: DateTime(2026, 6, 5 - 28 * i),
      ),
  ];
  const preferences = CyclePreferences(onboardingCompleted: true);

  String text(HomeWidgetSnapshot s) => [
        for (final e in s.entries) '${e.title} ${e.big} ${e.subtitle} ${e.detail}',
      ].join('\n');

  HomeWidgetSnapshot build(EstimatePolicy policy) => builder.build(
        periods: periods,
        preferences: preferences,
        today: today,
        policy: policy,
        days: 40,
      );

  test('after a pregnancy ended no period or fertility estimate is shown', () {
    final snapshot = build(resolveEstimatePolicy(
      goal: TrackingGoal.trackPeriods,
      pregnancyActive: false,
      postpartum: true,
      hormonalContraception: false,
      predictPeriods: true,
    ));
    final words = text(snapshot);
    expect(words, isNot(contains('Period')));
    expect(words, isNot(contains('Fertile')));
    expect(words, isNot(contains('Cycle day')));
    expect(
      snapshot.entries.every((e) => e.phase == HomeWidgetPhase.neutral),
      isTrue,
    );
  });

  test('with predictions turned off no countdown is shown', () {
    final words = text(build(resolveEstimatePolicy(
      goal: TrackingGoal.trackPeriods,
      pregnancyActive: false,
      postpartum: false,
      hormonalContraception: false,
      predictPeriods: false,
    )));
    expect(words, isNot(contains('Period in')));
    expect(words, isNot(contains('Period estimate')));
    expect(words, isNot(contains('Fertile')));
  });

  test('with hormonal contraception no fertile window or ovulation', () {
    final words = text(build(resolveEstimatePolicy(
      goal: TrackingGoal.trackPeriods,
      pregnancyActive: false,
      postpartum: false,
      hormonalContraception: true,
      predictPeriods: true,
    )));
    expect(words, isNot(contains('Fertile')));
    expect(words, isNot(contains('Ovulation')));
  });

  test('ordinary cycles still get their countdown', () {
    // Recent cycles: the shared history above ends in May, which is long
    // enough ago that no date is estimated at all (sweep after review 3.1).
    final recent = [
      for (var i = 0; i <= 6; i++)
        CycleEvent(
          id: 'r$i',
          startDate: DateTime(2026, 12, 15 - 28 * i),
          endDate: DateTime(2026, 12, 19 - 28 * i),
        ),
    ];
    final words = text(builder.build(
      periods: recent,
      preferences: preferences,
      today: today,
      days: 40,
      policy: resolveEstimatePolicy(
      goal: TrackingGoal.trackPeriods,
      pregnancyActive: false,
      postpartum: false,
      hormonalContraception: false,
      predictPeriods: true,
    )));
    expect(words, contains('Period in'));
  });
}
