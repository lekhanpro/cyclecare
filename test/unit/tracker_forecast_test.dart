import 'dart:convert';

import 'package:cyclecare/core/providers/today_provider.dart';
import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/birth_control/application/birth_control_controller.dart';
import 'package:cyclecare/features/birth_control/domain/birth_control_method.dart';
import 'package:cyclecare/features/health/application/health_controller.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/tracking/application/life_stage_provider.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/estimate_change.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The forecast as the tracker keeps it: what moves it, why, and what the
/// person can answer.
void main() {
  final today = DateTime(2026, 6, 20);
  DateTime ago(int days) => addCalendarDays(today, -days);
  late DateTime now;

  ProviderContainer open(List<int> startsAgo) {
    now = today;
    SharedPreferences.setMockInitialValues({
      'cyclecare.periods.v1': jsonEncode([
        for (final days in startsAgo)
          CycleEvent(id: '$days', startDate: ago(days)).toJson(),
      ]),
    });
    final container = ProviderContainer(
      overrides: [clockProvider.overrideWithValue(() => now)],
    );
    addTearDown(container.dispose);
    container.listen(cycleTrackerControllerProvider, (_, __) {});
    return container;
  }

  Future<CycleTrackerState> read(ProviderContainer c) async {
    await c.read(cycleTrackerControllerProvider.future);
    await pumpEventQueue();
    return c.read(cycleTrackerControllerProvider).requireValue;
  }

  CycleTrackerController tracker(ProviderContainer c) =>
      c.read(cycleTrackerControllerProvider.notifier);

  test('a gap can be confirmed as real, and is then learned', () async {
    final c = open([5, 33, 61, 117, 145]);
    final gap = (await read(c)).prediction!.missedPeriodGaps.single;
    expect((gap.eventId, gap.days), ('117', 56));
    await tracker(c).confirmCycleLength(gap.eventId);
    expect((await read(c)).prediction!.missedPeriodGaps, isEmpty);
  });

  test('a long wait asks instead of counting, until told "not yet"', () async {
    final c = open([60, 88, 116, 144, 172, 200]);
    var state = await read(c);
    expect(state.prediction!.isTimingUnknown, isTrue);
    expect(state.estimateChange, isNull);
    for (var i = -30; i < 60; i++) {
      expect(state.statusFor(ago(-i)), DayStatus.normal,
          reason: 'no made-up dates on the calendar');
    }
    await tracker(c).confirmNoPeriodYet();
    state = await read(c);
    expect(state.prediction!.missedLogProbability, 0);
    expect(state.prediction!.nextPeriodStart.isAfter(today), isTrue);
  });

  test('says why the estimate moved, and remembers across restarts', () async {
    final c = open([20, 48, 76, 104]);
    expect((await read(c)).estimateChange, isNull);
    await tracker(c).saveLog(DailyLog(date: ago(1), ovulationTest: 'Positive'));
    final change = (await read(c)).estimateChange!;
    expect(change.reason, EstimateChangeReason.ovulationSignal);
    expect(change.movedDays, greaterThan(0));

    c.invalidate(cycleTrackerControllerProvider);
    expect((await read(c)).estimateChange!.summary, change.summary);

    await tracker(c).patchLog(today, (log) => log.copyWith(waterMl: 250));
    expect((await read(c)).estimateChange!.summary, change.summary,
        reason: 'water does not move an estimate');
  });

  test('PCOS and stopping hormonal contraception widen the estimate', () async {
    final c = open([5, 33, 61]);
    int width(CycleTrackerState s) => calendarDaysBetween(
          s.prediction!.nextPeriodEarliest!,
          s.prediction!.nextPeriodLatest!,
        );
    final plain = width(await read(c));
    await c.read(myConditionsProvider.notifier).toggle('pcos');
    expect(width(await read(c)), greaterThan(plain));

    await c
        .read(birthControlProvider.notifier)
        .setMethod(BirthControlMethod.pill);
    await read(c);
    expect(c.read(hormoneSpanProvider).value!.until, isNull);
    now = addCalendarDays(today, 40);
    c.read(todayProvider.notifier).refresh();
    await c
        .read(birthControlProvider.notifier)
        .setMethod(BirthControlMethod.none);
    final after = await read(c);
    expect(after.context.hormonesFrom, today);
    expect(after.context.hormonesUntil, now);
  });
}
