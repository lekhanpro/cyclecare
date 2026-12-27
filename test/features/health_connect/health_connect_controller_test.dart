import 'dart:convert';

import 'package:cyclecare/core/providers/today_provider.dart';
import 'package:cyclecare/core/storage/erase_hooks.dart';
import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/health_connect/application/health_connect_controller.dart';
import 'package:cyclecare/features/health_connect/data/health_connect_bridge.dart';
import 'package:cyclecare/features/health_connect/domain/phone_merge.dart';
import 'package:cyclecare/features/health_connect/domain/phone_record.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_phone_bridge.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakePhoneBridge phone;
  var now = DateTime(2026, 5, 20, 10);

  Map<String, Object> stored({
    List<CycleEvent> periods = const [],
    List<DailyLog> logs = const [],
    TrackingGoal goal = TrackingGoal.trackPeriods,
    Map<String, Object> more = const {},
  }) => {
    'cyclecare.preferences.v1': jsonEncode(
      CyclePreferences(onboardingCompleted: true, goal: goal).toJson(),
    ),
    'cyclecare.periods.v1': jsonEncode([for (final p in periods) p.toJson()]),
    'cyclecare.daily_logs.v1': jsonEncode([for (final l in logs) l.toJson()]),
    ...more,
  };

  Future<ProviderContainer> open([Map<String, Object>? values]) async {
    if (values != null) SharedPreferences.setMockInitialValues(values);
    final container = ProviderContainer(
      overrides: [
        phoneBridgeProvider.overrideWithValue(phone),
        clockProvider.overrideWithValue(() => now),
      ],
    );
    addTearDown(container.dispose);
    await container.read(cycleTrackerControllerProvider.future);
    container.listen(healthConnectProvider, (_, __) {});
    await container.read(healthConnectProvider.future);
    return container;
  }

  CycleTrackerState tracker(ProviderContainer container) =>
      container.read(cycleTrackerControllerProvider).requireValue;
  PhoneState state(ProviderContainer container) =>
      container.read(healthConnectProvider).requireValue;
  HealthConnectController controller(ProviderContainer container) =>
      container.read(healthConnectProvider.notifier);
  CycleTrackerController records(ProviderContainer container) =>
      container.read(cycleTrackerControllerProvider.notifier);
  Future<void> settle() => pumpEventQueue(times: 50);

  int at(DateTime day, int hour) =>
      DateTime(day.year, day.month, day.day, hour).millisecondsSinceEpoch;

  PhoneRecord sleep(String id, DateTime woke, int hours) => PhoneRecord(
    id: id,
    kind: PhoneKind.sleep,
    start: at(woke, 7) - hours * 3600000,
    end: at(woke, 7),
    value: hours * 3600000,
    package: 'com.example.watch',
    app: 'Watch',
  );
  PhoneRecord reading(String id, PhoneKind kind, DateTime day, double value) =>
      PhoneRecord(
        id: id,
        kind: kind,
        start: at(day, 8),
        value: value,
        package: 'com.example.watch',
        app: 'Watch',
      );
  PhoneRecord period(String id, DateTime first, DateTime last) => PhoneRecord(
    id: id,
    kind: PhoneKind.period,
    start: at(first, 0),
    end: at(addCalendarDays(last, 1), 0),
    package: 'com.example.other',
    app: 'Other tracker',
  );

  final day = DateTime(2026, 5, 18);

  setUp(() {
    phone = FakePhoneBridge();
    now = DateTime(2026, 5, 20, 10);
  });

  test('nothing is asked of Health Connect while every switch is off', () async {
    final container = await open(stored());
    phone.put(sleep('a', day, 8));
    await controller(container).refresh();
    expect(phone.calls, 0);
    expect(tracker(container).logs, isEmpty);
  });

  test('a switch asks for its own permission and no other', () async {
    final container = await open(stored());
    expect(
      await controller(container).setReading(PhoneType.sleep, true),
      isTrue,
    );
    expect(phone.asked, [
      {'android.permission.health.READ_SLEEP'},
    ]);

    phone.grants = false;
    expect(
      await controller(container).setReading(PhoneType.weight, true),
      isFalse,
    );
    expect(state(container).settings.reading.keys, [PhoneType.sleep]);
  });

  test('what is read is in the log, with where it came from', () async {
    phone.put(sleep('a', day, 8));
    final container = await open(stored());
    await controller(container).setReading(PhoneType.sleep, true);
    expect(tracker(container).logFor(day)!.sleepHours, 8);
    expect(
      state(container).marks[fieldMark(day, 'sleepHours')]!.source,
      'Watch',
    );
    expect(
      container.read(phoneDayProvider(day)).read['sleepHours']!.source,
      'Watch',
    );
    expect(state(container).settings.lastRead, now);
  });

  test('what somebody typed is never changed', () async {
    phone
      ..put(sleep('a', day, 8))
      ..put(reading('b', PhoneKind.basalTemperature, day, 36.4));
    final container = await open(
      stored(logs: [DailyLog(date: day, sleepHours: 5, notes: 'Bad night')]),
    );
    await controller(container).setReading(PhoneType.sleep, true);
    await controller(container).setReading(PhoneType.basalTemperature, true);
    final log = tracker(container).logFor(day)!;
    expect(log.sleepHours, 5);
    expect(log.notes, 'Bad night');
    expect(log.temperatureCelsius, 36.4);
    expect(
      container.read(phoneDayProvider(day)).read.keys,
      ['temperatureCelsius'],
    );
  });

  test('a value that was corrected here stays, whatever comes later', () async {
    phone.put(sleep('a', day, 8));
    final container = await open(stored());
    await controller(container).setReading(PhoneType.sleep, true);

    final before = tracker(container).logFor(day)!;
    await records(container).saveLog(
      before.copyWith(sleepHours: 6.5),
      base: before,
    );
    // And back again: it is theirs now, even with the same number.
    final mine = tracker(container).logFor(day)!;
    await records(container).saveLog(
      mine.copyWith(sleepHours: 8.0),
      base: mine,
    );
    await settle();
    expect(container.read(phoneDayProvider(day)).read, isEmpty);

    phone.put(sleep('a', day, 7));
    await controller(container).refresh();
    expect(tracker(container).logFor(day)!.sleepHours, 8);
    phone.delete('a');
    await controller(container).refresh();
    expect(tracker(container).logFor(day)!.sleepHours, 8);
  });

  test('a value that was cleared here is not read again', () async {
    phone.put(sleep('a', day, 8));
    final container = await open(stored());
    await controller(container).setReading(PhoneType.sleep, true);
    await records(container).deleteLog(day);
    await settle();
    await controller(container).refresh();
    phone.put(sleep('a', day, 7));
    await controller(container).refresh();
    expect(tracker(container).logFor(day), isNull);
  });

  test('a record that arrives twice is one record', () async {
    phone.put(reading('a', PhoneKind.hydration, day, 300));
    final container = await open(stored());
    await controller(container).setReading(PhoneType.hydration, true);
    phone.put(reading('a', PhoneKind.hydration, day, 300));
    await controller(container).refresh();
    // From the start again, as after 30 days away.
    phone.tokensExpire = true;
    await controller(container).refresh();
    await controller(container).setReading(PhoneType.hydration, false);
    await controller(container).setReading(PhoneType.hydration, true);
    expect(tracker(container).logFor(day)!.waterMl, 300);
    expect(state(container).records, hasLength(1));
  });

  test('changes and deletions over there are followed', () async {
    phone
      ..put(reading('a', PhoneKind.hydration, day, 300))
      ..put(reading('b', PhoneKind.hydration, day, 200));
    final container = await open(stored());
    await controller(container).setReading(PhoneType.hydration, true);
    expect(tracker(container).logFor(day)!.waterMl, 500);

    phone.put(reading('b', PhoneKind.hydration, day, 250));
    await controller(container).refresh();
    expect(tracker(container).logFor(day)!.waterMl, 550);

    phone
      ..delete('a')
      ..delete('b');
    await controller(container).refresh();
    // The day held nothing else, so it is not a check-in any more.
    expect(tracker(container).logFor(day), isNull);
    expect(state(container).marks, isEmpty);
  });

  test('something deleted while the token ran out is noticed too', () async {
    phone.put(sleep('a', day, 8));
    final container = await open(stored());
    await controller(container).setReading(PhoneType.sleep, true);
    phone
      ..delete('a')
      ..tokensExpire = true;
    await controller(container).refresh();
    expect(tracker(container).logFor(day), isNull);
  });

  test('a token Health Connect no longer knows starts over', () async {
    phone.put(sleep('a', day, 8));
    final container = await open(stored());
    await controller(container).setReading(PhoneType.sleep, true);
    phone
      ..put(sleep('a', day, 7))
      ..tokensUnknown = true;
    expect(await controller(container).refresh(), isTrue);
    expect(tracker(container).logFor(day)!.sleepHours, 7);
  });

  test('a record out of reach is not taken for a deleted one', () async {
    phone.put(sleep('a', day, 8));
    final container = await open(stored());
    await controller(container).setReading(PhoneType.sleep, true);
    // Two months later, with a permission given again, only newer ones come.
    now = DateTime(2026, 7, 25, 10);
    phone
      ..records.clear()
      ..tokensExpire = true;
    container.invalidate(clockProvider);
    await controller(container).refresh();
    expect(tracker(container).logFor(day)!.sleepHours, 8);
  });

  group('a permission taken back', () {
    test('keeps what was read, and is named', () async {
      phone
        ..put(sleep('a', day, 8))
        ..put(reading('b', PhoneKind.weight, day, 61));
      final container = await open(stored());
      await controller(container).setReading(PhoneType.sleep, true);
      await controller(container).setReading(PhoneType.weight, true);
      phone
        ..revoke(PhoneType.sleep)
        ..put(reading('c', PhoneKind.weight, day, 62));
      expect(await controller(container).refresh(), isTrue);
      expect(state(container).refused, {PhoneType.sleep});
      expect(tracker(container).logFor(day)!.sleepHours, 8);
      expect(tracker(container).logFor(day)!.weightKg, 62);

      // Allowed again, from the page.
      await controller(container).setReading(PhoneType.sleep, true);
      expect(state(container).refused, isEmpty);
    });

    test('Health Connect not answering changes nothing', () async {
      phone.put(sleep('a', day, 8));
      final container = await open(stored());
      await controller(container).setReading(PhoneType.sleep, true);
      phone.broken = PhoneProblem.unavailable;
      expect(await controller(container).refresh(), isFalse);
      expect(state(container).failed, isTrue);
      expect(state(container).busy, isFalse);
      expect(tracker(container).logFor(day)!.sleepHours, 8);
    });
  });

  test('a missing app reads nothing and loses nothing', () async {
    phone.put(sleep('a', day, 8));
    final container = await open(stored());
    await controller(container).setReading(PhoneType.sleep, true);
    phone.accessState = PhoneAccess.needsApp;
    expect(await controller(container).refresh(), isFalse);
    expect(state(container).access, PhoneAccess.needsApp);
    expect(tracker(container).logFor(day)!.sleepHours, 8);
  });

  test('coming back at once does not read again', () async {
    final container = await open(stored());
    await controller(container).setReading(PhoneType.sleep, true);
    final calls = phone.calls;
    await controller(container).refresh(quiet: true);
    expect(phone.calls, calls);
    now = now.add(const Duration(minutes: 2));
    await controller(container).refresh(quiet: true);
    expect(phone.calls, greaterThan(calls));
  });

  group('periods', () {
    final first = DateTime(2026, 5, 4), last = DateTime(2026, 5, 8);

    test('are read once, and grow with the other app', () async {
      phone.put(period('p', first, DateTime(2026, 5, 6)));
      final container = await open(stored());
      await controller(container).setReading(PhoneType.menstruation, true);
      phone.put(period('p', first, last));
      await controller(container).refresh();
      final read = tracker(container).periods.single;
      expect(read.startDate, first);
      expect(read.endDate, last);
      expect(
        container.read(phoneDayProvider(first)).period,
        'Other tracker',
      );
      phone.delete('p');
      await controller(container).refresh();
      expect(tracker(container).periods, isEmpty);
    });

    test('leave a typed one alone, even where they differ', () async {
      final typed = CycleEvent(
        id: 'mine',
        startDate: DateTime(2026, 5, 5),
        endDate: DateTime(2026, 5, 7),
      );
      phone
        ..put(period('p', first, last))
        ..put(reading('f', PhoneKind.flow, DateTime(2026, 5, 8), 1));
      final container = await open(stored(periods: [typed]));
      await controller(container).setReading(PhoneType.menstruation, true);
      expect(
        tracker(container).periods.single.toJson(),
        typed.toJson(),
      );
      // The flow of a day nobody filled in is still useful.
      expect(
        tracker(container).logFor(DateTime(2026, 5, 8))!.flow,
        FlowIntensity.light,
      );
    });

    test('changed here are no longer followed', () async {
      phone.put(period('p', first, last));
      final container = await open(stored());
      await controller(container).setReading(PhoneType.menstruation, true);
      await records(container).setPeriodDay(last, false);
      await settle();
      phone.put(period('p', first, DateTime(2026, 5, 9)));
      await controller(container).refresh();
      expect(
        tracker(container).periods.single.endDate,
        DateTime(2026, 5, 7),
      );

      await records(container).deletePeriod(
        tracker(container).periods.single.id,
      );
      await settle();
      await controller(container).refresh();
      expect(tracker(container).periods, isEmpty);
    });

    test('are not made from a day of "no bleeding" somebody logged', () async {
      phone.put(reading('f', PhoneKind.flow, first, 2));
      final container = await open(
        stored(logs: [DailyLog(date: first, flow: FlowIntensity.none)]),
      );
      await controller(container).setReading(PhoneType.menstruation, true);
      expect(tracker(container).periods, isEmpty);
      expect(tracker(container).logFor(first)!.flow, FlowIntensity.none);
    });

    test('bleeding in a pregnancy is never one, not even later', () async {
      phone.put(reading('f', PhoneKind.flow, first, 2));
      final container = await open(stored(goal: TrackingGoal.pregnancy));
      await controller(container).setReading(PhoneType.menstruation, true);
      expect(tracker(container).periods, isEmpty);
      expect(tracker(container).logFor(first)!.flow, FlowIntensity.medium);

      await records(container).updatePreferences(
        tracker(container).preferences.copyWith(goal: TrackingGoal.trackPeriods),
      );
      await controller(container).refresh();
      expect(tracker(container).periods, isEmpty);
    });

    test('flow soon after a period does not start another', () async {
      phone.put(reading('f', PhoneKind.flow, DateTime(2026, 5, 17), 1));
      final container = await open(
        stored(
          periods: [CycleEvent(id: 'mine', startDate: first, endDate: last)],
        ),
      );
      await controller(container).setReading(PhoneType.menstruation, true);
      expect(tracker(container).periods, hasLength(1));
    });
  });

  group('steps', () {
    test('stay a number of their own, and a corrected day is corrected',
        () async {
      phone.stepsByDay
        ..['2026-05-20'] = const PhoneSteps(4812, 'Watch')
        ..['2026-05-19'] = const PhoneSteps(9000, 'Watch');
      final container = await open(stored());
      await controller(container).setReading(PhoneType.steps, true);
      expect(state(container).steps['2026-05-20']!.count, 4812);
      expect(tracker(container).logs, isEmpty);

      phone.stepsByDay.remove('2026-05-19');
      await controller(container).refresh();
      expect(state(container).steps.keys, ['2026-05-20']);
    });
  });

  group('writing', () {
    final first = DateTime(2026, 5, 4), last = DateTime(2026, 5, 8);
    final own = [
      DailyLog(date: first, flow: FlowIntensity.heavy, temperatureCelsius: 36.4),
      DailyLog(date: DateTime(2026, 5, 15), flow: FlowIntensity.light),
      DailyLog(date: day, waterMl: 1200),
    ];
    final mine = CycleEvent(id: 'mine', startDate: first, endDate: last);

    test('each switch writes its own kind and nothing else', () async {
      final container = await open(stored(periods: [mine], logs: own));
      await controller(container).setWriting(PhoneWrite.menstruation, true);
      expect(phone.asked, [
        {'android.permission.health.WRITE_MENSTRUATION'},
      ]);
      // Bleeding outside a period is not menstruation.
      expect(phone.written.keys, {'cc-period-mine', 'cc-flow-2026-05-04'});
      expect(phone.written['cc-period-mine']!.start, first);
      expect(phone.written['cc-period-mine']!.end, DateTime(2026, 5, 9));

      await controller(container).setWriting(PhoneWrite.hydration, true);
      expect(phone.written.keys, contains('cc-water-2026-05-18'));
      expect(phone.written.keys, isNot(contains('cc-bbt-2026-05-04')));
    });

    test('is never read back as new', () async {
      final container = await open(stored(periods: [mine], logs: own));
      await controller(container).setWriting(PhoneWrite.menstruation, true);
      await controller(container).setWriting(PhoneWrite.hydration, true);
      await controller(container).setReading(PhoneType.menstruation, true);
      await controller(container).setReading(PhoneType.hydration, true);
      await controller(container).refresh();
      expect(state(container).records, isEmpty);
      expect(state(container).marks, isEmpty);
      expect(tracker(container).logFor(day)!.waterMl, 1200);
    });

    test('what was read is not written, nor a total that includes it',
        () async {
      phone.put(reading('a', PhoneKind.hydration, day, 300));
      final container = await open(stored());
      await controller(container).setReading(PhoneType.hydration, true);
      await controller(container).setWriting(PhoneWrite.hydration, true);
      expect(phone.written, isEmpty);
      final before = tracker(container).logFor(day)!;
      await records(container).saveLog(
        before.copyWith(waterMl: 550),
        base: before,
      );
      await settle();
      expect(phone.written, isEmpty);
    });

    test('follows edits, and a deleted day is taken out', () async {
      final container = await open(stored(logs: own));
      await controller(container).setWriting(PhoneWrite.hydration, true);
      final before = tracker(container).logFor(day)!;
      await records(container).saveLog(
        before.copyWith(waterMl: 1500),
        base: before,
      );
      await settle();
      expect(phone.written['cc-water-2026-05-18']!.value, 1500);
      await records(container).deleteLog(day);
      await settle();
      expect(phone.written, isEmpty);
    });

    test('nothing is written into the future', () async {
      final today = DateTime(2026, 5, 20);
      final container = await open(
        stored(logs: [DailyLog(date: today, waterMl: 500)]),
      );
      await controller(container).setWriting(PhoneWrite.hydration, true);
      expect(phone.written.values.single.end, now);
      // The next day it is written once more, for the whole day.
      now = DateTime(2026, 5, 21, 9);
      container.invalidate(clockProvider);
      await controller(container).refresh();
      expect(phone.written.values.single.end, DateTime(2026, 5, 21));
    });

    test('can be taken back, by itself and by erasing everything', () async {
      final container = await open(stored(periods: [mine], logs: own));
      await controller(container).setWriting(PhoneWrite.menstruation, true);
      expect(await controller(container).removeWritten(), isTrue);
      expect(phone.written, isEmpty);
      expect(state(container).settings.writing, isEmpty);
      expect(await EraseHooks.runAll(), isEmpty);

      await controller(container).setWriting(PhoneWrite.menstruation, true);
      expect(await EraseHooks.runAll(), isEmpty);
      expect(phone.written, isEmpty);
      phone.broken = PhoneProblem.unavailable;
      expect(await EraseHooks.runAll(), [healthConnectCopies]);
      phone.broken = null;
      await controller(container).removeWritten();
    });
  });

  group('forgetting', () {
    test('takes out what was read, keeps what was typed, and undoes', () async {
      phone
        ..put(sleep('a', day, 8))
        ..put(period('p', DateTime(2026, 5, 4), DateTime(2026, 5, 8)))
        ..stepsByDay['2026-05-20'] = const PhoneSteps(4812, 'Watch');
      final container = await open(
        stored(logs: [DailyLog(date: day, notes: 'Mine')]),
      );
      for (final type in [
        PhoneType.sleep,
        PhoneType.menstruation,
        PhoneType.steps,
      ]) {
        await controller(container).setReading(type, true);
      }
      expect(tracker(container).periods, hasLength(1));

      final undo = await controller(container).forget();
      expect(tracker(container).periods, isEmpty);
      expect(tracker(container).logFor(day)!.sleepHours, isNull);
      expect(tracker(container).logFor(day)!.notes, 'Mine');
      expect(state(container).hasRead, isFalse);
      expect(state(container).settings.reading, isEmpty);

      await undo();
      await settle();
      expect(tracker(container).periods, hasLength(1));
      expect(tracker(container).logFor(day)!.sleepHours, 8);
      expect(state(container).steps, isNotEmpty);
      expect(state(container).settings.reading, hasLength(3));
      expect(
        container.read(phoneDayProvider(day)).read['sleepHours']!.source,
        'Watch',
      );
    });
  });

  test('everything survives a restart, and a restore starts nothing', () async {
    phone.put(sleep('a', day, 8));
    final container = await open(stored());
    await controller(container).setReading(PhoneType.sleep, true);
    final again = await open();
    expect(state(again).settings.reading.keys, [PhoneType.sleep]);
    expect(state(again).records.keys, ['a']);
    expect(state(again).marks, hasLength(1));

    // A backup has the records and the marks, and not the switches.
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('cc.health_connect.settings.v1');
    final calls = phone.calls;
    final restored = await open();
    await controller(restored).refresh();
    expect(phone.calls, calls);
    expect(
      restored.read(phoneDayProvider(day)).read['sleepHours']!.source,
      'Watch',
    );
  });
}
