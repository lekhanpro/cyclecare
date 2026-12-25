import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/health/application/premenstrual_controller.dart';
import 'package:cyclecare/features/health/domain/premenstrual_checkin.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  CycleEvent period(int month) => CycleEvent(
    id: '$month',
    startDate: DateTime(2026, month, 15),
    endDate: DateTime(2026, month, 19),
  );

  /// [count] rated days going back from the day before the period, and
  /// forward from the day after bleeding ended.
  List<CheckIn> around(
    int month, {
    required int before,
    required int after,
    int count = 4,
  }) => [
    for (var i = 1; i <= count; i++) ...[
      CheckIn(addCalendarDays(DateTime(2026, month, 15), -i), {
        CheckInItem.irritable: before,
      }),
      CheckIn(addCalendarDays(DateTime(2026, month, 19), i), {
        CheckInItem.irritable: after,
      }),
    ],
  ];

  test('two covered cycles give averages and an honest count', () {
    final report = compareCheckIns(
      [...around(7, before: 3, after: 1), ...around(8, before: 4, after: 0)],
      [period(7), period(8)],
    );
    expect(report.ready, isTrue);
    final item = report.items.single;
    expect(item.before, 3.5);
    expect(item.after, 0.5);
    expect(item.clearlyHigherBefore, isTrue);
    expect(
      report.sentence(item),
      'In 2 of 2 cycles, irritability was rated higher in the week before a '
      'period (average 3.5) than the week after it (0.5).',
    );
    expect(report.coverage, contains('8 of 14 days rated before'));
  });

  test('one cycle, or fewer than 3 days in a week, is not enough', () {
    final one = compareCheckIns(around(7, before: 3, after: 1), [
      period(7),
      period(8),
    ]);
    expect(one.usableCycles, 1);
    expect(one.ready, isFalse);
    final thin = compareCheckIns(
      [
        ...around(7, before: 3, after: 1, count: 2),
        ...around(8, before: 3, after: 1, count: 2),
      ],
      [period(7), period(8)],
    );
    expect(thin.usableCycles, 0);
  });

  test('the wording is our own and names no condition or instrument', () {
    final words = [
      for (final item in CheckInItem.values) ...[item.prompt, item.noun],
      ...checkInScale,
    ].join(' ').toLowerCase();
    for (final banned in [
      'drsp',
      'c-pass',
      'pmdd',
      'diagnos',
      'overwhelmed',
      'out of control',
    ]) {
      expect(words, isNot(contains(banned)));
    }
    expect(CheckInItem.values, hasLength(8));
    expect(checkInScale, hasLength(5));
  });

  test('ratings survive a restart and unanswered items stay absent', () async {
    SharedPreferences.setMockInitialValues({});
    final first = ProviderContainer();
    final day = DateTime(2026, 9, 1, 22);
    await first.read(checkInsProvider.notifier).save(day, {
      CheckInItem.low: 0,
      CheckInItem.sleep: 3,
    });
    first.dispose();
    final second = ProviderContainer();
    addTearDown(second.dispose);
    final stored = (await second.read(checkInsProvider.future)).values.single;
    expect(stored.date, DateTime(2026, 9, 1));
    expect(stored.ratings, {CheckInItem.low: 0, CheckInItem.sleep: 3});
    await second.read(checkInsProvider.notifier).save(day, const {});
    expect(await second.read(checkInsProvider.future), isEmpty);
  });
}
