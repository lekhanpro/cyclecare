import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/tracking/domain/cycle_glance.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/life_stage.dart';
import 'package:flutter_test/flutter_test.dart';

final _today = DateTime(2026, 6, 20);

void main() {
  CycleGlance glance(
    List<int> lengths, {
    int cycleDay = 10,
    int periodDays = 5,
    int? age,
    bool hormonal = false,
    bool showFertile = true,
    bool marks = true,
  }) {
    var start = addCalendarDays(_today, 1 - cycleDay);
    CycleEvent event(DateTime start) => CycleEvent(
      id: '$start',
      startDate: start,
      endDate: addCalendarDays(start, periodDays - 1),
    );
    final periods = [event(start)];
    for (final length in lengths) {
      start = addCalendarDays(start, -length);
      periods.add(event(start));
    }
    return CycleGlance.of(
      periods: periods,
      today: _today,
      age: age,
      lutealLength: 13,
      showFertile: showFertile,
      marks: marks,
      policy: resolveEstimatePolicy(
        goal: TrackingGoal.trackPeriods,
        pregnancyActive: false,
        postpartum: false,
        hormonalContraception: hormonal,
        predictPeriods: true,
      ),
    );
  }

  test('two finished cycles are the least for an average', () {
    expect(glance(const [28]).hasEnough, isFalse);
    final two = glance(const [28, 30]);
    expect(two.hasEnough, isTrue);
    expect((two.usual.cycle, two.usual.period), (29, 5));
  });

  test('one range: 24 to 38 days, or 21 to 45 before 18', () {
    // "Usual" says how much they vary too, so it waits for the pattern
    // check's six cycles (review 3.1, finding 11).
    expect(
      glance(const [28, 28, 28, 28, 28, 28]).usual.cycleMark,
      UsualMark.usual,
    );
    expect(glance(const [28, 28]).usual.cycleMark, UsualMark.notYet);
    expect(glance(const [22, 22]).usual.cycleMark, UsualMark.shorter);
    expect(glance(const [42, 42]).usual.cycleMark, UsualMark.longer);
    expect(
      glance(const [42, 42, 42, 42, 42, 42], age: 15).usual.cycleMark,
      UsualMark.usual,
    );
    expect(
      glance(const [28, 28], periodDays: 9).usual.periodMark,
      UsualMark.longer,
    );
  });

  test('bleeds on hormones are not compared with anything', () {
    final result = glance(const [28, 28], hormonal: true);
    expect((result.usual.cycleMark, result.usual.periodMark), (null, null));
    expect(
      result.cycles.expand((c) => c.days),
      isNot(contains(GlanceDay.ovulation)),
    );
  });

  test('one dot a day, ovulation counted back from the next start', () {
    final cycles = glance(const [28, 30, 27]).cycles;
    expect(cycles.map((c) => c.length), [10, 28, 30]);
    expect(cycles.first.running, isTrue);
    final past = cycles[1].days;
    expect(past.take(5), everyElement(GlanceDay.period));
    expect(past.indexOf(GlanceDay.ovulation), 28 - 13);
    expect(past.where((d) => d == GlanceDay.fertile), hasLength(5));
  });

  test('nothing is placed in a gap that may hide a period, or when hidden', () {
    final long = glance(const [70, 28]).cycles[1].days;
    expect(long, isNot(contains(GlanceDay.ovulation)));
    expect(
      glance(const [28, 28], showFertile: false).cycles[1].days,
      isNot(contains(GlanceDay.fertile)),
    );
  });

  // Review 3.1, finding 11: Home and Insights read the same check.
  test('far apart lengths are never called usual', () {
    expect(glance(const [20, 50]).usual.cycleMark, UsualMark.notYet);
    expect(glance(const [20, 50, 22, 48]).usual.cycleMark, UsualMark.varies);
    expect(
      glance(const [20, 50, 22, 48, 30, 40]).usual.cycleMark,
      UsualMark.varies,
    );
  });

  test('with the pattern checks off there is no mark', () {
    expect(
      glance(const [28, 28, 28, 28, 28, 28], marks: false).usual.cycleMark,
      isNull,
    );
  });
}
