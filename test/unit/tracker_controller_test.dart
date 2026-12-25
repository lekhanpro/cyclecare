import 'dart:convert';

import 'package:cyclecare/core/providers/today_provider.dart';
import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/settings/application/backup_service.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/tracking/application/life_stage_provider.dart';
import 'package:cyclecare/features/tracking/data/cycle_repository.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/daily_log_validator.dart';
import 'package:cyclecare/features/tracking/domain/ovulation_signals.dart';
import 'package:cyclecare/features/tracking/domain/period_editing.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

final today = DateTime(2026, 6, 20);
DateTime ago(int days) => addCalendarDays(today, -days);

void main() {
  late DateTime now;

  ProviderContainer open([Map<String, Object> stored = const {}]) {
    SharedPreferences.setMockInitialValues(stored);
    now = today.add(const Duration(hours: 9));
    final container = ProviderContainer(
      overrides: [clockProvider.overrideWithValue(() => now)],
    );
    addTearDown(container.dispose);
    return container;
  }

  CycleTrackerController tracker(ProviderContainer c) =>
      c.read(cycleTrackerControllerProvider.notifier);
  Future<CycleTrackerState> read(ProviderContainer c) =>
      c.read(cycleTrackerControllerProvider.future);

  String periodsJson(List<CycleEvent> periods) =>
      jsonEncode([for (final p in periods) p.toJson()]);

  test('overlapping writes keep every change', () async {
    final c = open();
    final control = tracker(c);
    await Future.wait([
      control.saveLog(DailyLog(date: today, mood: 'Calm')),
      control.startPeriod(ago(1)),
      control.patchLog(today, (log) => log.copyWith(waterMl: 250)),
      control.patchLog(today, (log) => log.copyWith(waterMl: log.waterMl! + 250)),
      control.saveLog(DailyLog(date: ago(1), energy: 'Low')),
    ]);
    final state = await read(c);
    expect(state.logFor(today)!.mood, 'Calm');
    expect(state.logFor(today)!.waterMl, 500);
    expect(state.logFor(ago(1))!.energy, 'Low');
    expect(state.periods.single.startDate, ago(1));
    final stored = CycleRepository(await SharedPreferences.getInstance());
    expect(stored.loadLogs().length, 2);
    expect(stored.loadPeriods().length, 1);
  });

  test('a form saves only what it changed', () async {
    final c = open();
    final control = tracker(c);
    await control.saveLog(DailyLog(
      date: today,
      mood: 'Calm',
      symptoms: const ['Cramps', 'Bloating'],
    ));
    final base = (await read(c)).logFor(today)!;
    // Meanwhile Home adds water and the companion a symptom.
    await control.patchLog(
      today,
      (log) => log.copyWith(waterMl: 250, symptoms: [...log.symptoms, 'Acne']),
    );
    await control.saveLog(
      base.copyWith(mood: 'Happy', symptoms: ['Cramps', 'Headache']),
      base: base,
    );
    final log = (await read(c)).logFor(today)!;
    expect(log.waterMl, 250);
    expect(log.moods, ['Happy']);
    expect(log.symptoms, ['Cramps', 'Acne', 'Headache']);
  });

  test('saving does not move the selected day; a blank day is removed',
      () async {
    final c = open();
    final control = tracker(c);
    await control.selectDate(ago(3));
    await control.saveLog(DailyLog(date: ago(1), waterMl: 250));
    await control.startPeriod(ago(10));
    expect((await read(c)).selectedDate, ago(3));
    await control.patchLog(ago(1), (log) => log.copyWith(waterMl: null));
    expect((await read(c)).logs, isEmpty);
  });

  test('days that have not happened cannot be saved', () async {
    final c = open();
    await expectLater(
      tracker(c).saveLog(DailyLog(date: ago(-1), mood: 'Calm')),
      throwsA(isA<InvalidDailyLogException>()),
    );
    expect((await read(c)).logs, isEmpty);
    // The queue goes on after a failure.
    await tracker(c).saveLog(DailyLog(date: today, mood: 'Calm'));
    expect((await read(c)).logs.length, 1);
  });

  test('a value stored by an old version does not block other changes',
      () async {
    final c = open({
      'cyclecare.daily_logs.v1': jsonEncode([
        DailyLog(date: today, sleepHours: 30).toJson(),
      ]),
    });
    await tracker(c).patchLog(today, (log) => log.copyWith(waterMl: 250));
    expect((await read(c)).logFor(today)!.waterMl, 250);
  });

  test('a positive LH test updates the forecast at once', () async {
    final c = open();
    final control = tracker(c);
    await control.startPeriod(ago(16));
    await control.saveLog(DailyLog(date: today, ovulationTest: 'Positive'));
    expect(
      (await read(c)).prediction!.ovulationSource,
      OvulationSource.lhTest,
    );
  });

  test('the forecast follows the day without a restart', () async {
    final c = open();
    c.listen(cycleTrackerControllerProvider, (_, __) {});
    await tracker(c).startPeriod(ago(5));
    expect((await read(c)).prediction!.cycleDay, 6);
    now = today.add(const Duration(days: 1, hours: 9));
    c.read(todayProvider.notifier).refresh();
    await pumpEventQueue();
    final state = await read(c);
    expect(state.prediction!.cycleDay, 7);
    expect(state.today, ago(-1));
    expect(state.selectedDate, ago(-1), reason: 'it was following today');
  });

  group('bleeding logged on a day', () {
    test('starts a period, then extends it, with an undo', () async {
      final c = open();
      final control = tracker(c);
      final first = await control.saveLog(
        DailyLog(date: ago(1), flow: FlowIntensity.medium),
      );
      expect(first.periodChange!.outcome, PeriodOutcome.started);
      final second = await control.saveLog(
        DailyLog(date: today, flow: FlowIntensity.heavy),
      );
      expect(second.periodChange!.outcome, PeriodOutcome.continued);
      expect((await read(c)).activePeriod!.day, 2);
      expect(await control.undoPeriodChange(second.periodChange!), isTrue);
      expect((await read(c)).periods.single.lastRecordedDay, ago(1));
    });

    test('spotting never does, and is not a period day', () async {
      final c = open();
      final result = await tracker(c).saveLog(
        DailyLog(date: today, flow: FlowIntensity.spotting),
      );
      expect(result.periodChange, isNull);
      final state = await read(c);
      expect(state.periods, isEmpty);
      expect(state.statusFor(today), DayStatus.spotting);
    });

    test('is never a period in pregnancy, and only asked about after birth',
        () async {
      final c = open({'cc.preg.active': true});
      final log = DailyLog(date: today, flow: FlowIntensity.heavy);
      final result = await tracker(c).saveLog(log);
      expect((result.periodChange, result.offer), (null, null));

      final after = open();
      await after.read(postpartumProvider.notifier).begin(ago(20), birth: true);
      final offered = await tracker(after).saveLog(log);
      expect(offered.periodChange, isNull);
      expect(offered.offer!.kind, PeriodOfferKind.start);
    });
  });

  test('expected days are marked as estimates and never as recorded', () async {
    final c = open();
    await tracker(c).startPeriod(ago(1));
    final state = await read(c);
    expect(state.statusFor(ago(1)), DayStatus.period);
    expect(state.statusFor(today), DayStatus.predictedPeriod);
    expect(state.isExpectedPeriodDay(today), isTrue);
    expect(state.periodFor(today), isNull);
  });

  test('day status obeys the estimate policy', () async {
    final c = open({'cc.preg.active': true});
    await tracker(c).startPeriod(ago(14));
    await c.read(pregnancyActiveForTest.future);
    final state = await read(c);
    final status = c.read(dayStatusProvider);
    expect(status(ago(14)), DayStatus.period, reason: 'records always show');
    for (var i = -60; i < 14; i++) {
      expect(status(ago(i)), DayStatus.normal);
    }
    expect(state.statusFor(state.prediction!.ovulationDate),
        DayStatus.ovulation);
    // Pregnancy moves the goal itself when it finds it out of step; let that
    // write finish before the container is disposed.
    await pumpEventQueue();
  });

  group('repeated starts', () {
    final repeats = [
      CycleEvent(id: 'b', startDate: ago(9)),
      CycleEvent(id: 'a', startDate: ago(10)),
    ];

    test('are merged once, reported, and can be put back for good', () async {
      final c = open({'cyclecare.periods.v1': periodsJson(repeats)});
      var state = await read(c);
      expect(state.periods.single.startDate, ago(10));
      expect(state.merges.seen, isFalse);
      expect(state.merges.merges.single.originals.length, 2);

      await tracker(c).undoPeriodMerges();
      c.invalidate(cycleTrackerControllerProvider);
      state = await read(c);
      expect(state.periods.length, 2);
      expect(state.merges.merges, isEmpty);
    });

    test('acknowledging hides the notice', () async {
      final c = open({'cyclecare.periods.v1': periodsJson(repeats)});
      await read(c);
      await tracker(c).acknowledgePeriodMerges();
      expect((await read(c)).merges.seen, isTrue);
    });
  });

  group('damaged records', () {
    final good = DailyLog(date: ago(1), mood: 'Calm').toJson();
    final bad = {'date': 'not a date', 'schema': 2};

    test('are set aside while the rest opens and saves', () async {
      final c = open({
        'cyclecare.daily_logs.v1': jsonEncode([good, bad]),
        'cyclecare.periods.v1': '{broken',
      });
      final state = await read(c);
      expect(state.logs.single.mood, 'Calm');
      expect(state.unreadable.length, 2);
      await tracker(c).saveLog(DailyLog(date: today, mood: 'Happy'));
      await tracker(c).startPeriod(ago(3));
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(TrackingKeys.quarantine), contains('not a date'));
      expect(prefs.getString(TrackingKeys.quarantine), contains('{broken'));
      final export = await tracker(c).exportJson();
      expect(export, contains('not a date'));
      expect(const BackupService().inspect(export), isA<BackupReady>());
    });

    test('return when a later version can read them', () async {
      final c = open({
        TrackingKeys.quarantine: jsonEncode([
          {'kind': 'log', 'raw': jsonEncode(good), 'reason': 'x'},
        ]),
      });
      final state = await read(c);
      expect(state.logs.single.mood, 'Calm');
      expect(state.unreadable, isEmpty);
    });
  });
}

/// Pregnancy state loads on its own; wait for it before reading the policy.
final pregnancyActiveForTest = FutureProvider<BleedingContext>(
  (ref) => ref.watch(bleedingContextProvider.future),
);
