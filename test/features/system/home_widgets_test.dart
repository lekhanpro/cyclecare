import 'dart:convert';
import 'dart:io';

import 'package:cyclecare/core/providers/today_provider.dart';
import 'package:cyclecare/core/services/security_service.dart';
import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/settings/application/app_lock_controller.dart';
import 'package:cyclecare/features/system/application/quick_log_filing.dart';
import 'package:cyclecare/features/system/data/system_bridge.dart';
import 'package:cyclecare/features/system/domain/app_look.dart';
import 'package:cyclecare/features/system/domain/companion_lines.dart';
import 'package:cyclecare/features/system/domain/quick_log.dart';
import 'package:cyclecare/features/system/presentation/widget_previews.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/life_stage.dart';
import 'package:cyclecare/features/tracking/domain/logging_catalog_groups.dart';
import 'package:cyclecare/features/widgets/application/home_widget_preferences.dart';
import 'package:cyclecare/features/widgets/application/home_widget_source.dart';
import 'package:cyclecare/features/widgets/domain/home_widget_snapshot.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../shots/shot_harness.dart' show ShotSeed;

/// The Android side of the quick log.
class FakePhone extends SystemBridge {
  FakePhone([Map<String, List<String>> waiting = const {}])
    : waiting = {...waiting};

  Map<String, List<String>> waiting;
  (String, List<String>)? marks;
  int marksSet = 0;

  @override
  bool get supported => true;

  @override
  Future<Map<String, List<String>>> waitingLogs() async => {...waiting};

  @override
  Future<bool> logsFiled(String day, List<String> ids) async {
    waiting[day] = [
      for (final id in waiting[day] ?? const <String>[])
        if (!ids.contains(id)) id,
    ];
    return true;
  }

  @override
  Future<bool> setMarks(String day, List<String> ids) async {
    marks = (day, ids);
    marksSet++;
    return true;
  }
}

LockStatus lock({required bool on}) =>
    LockStatus(enabled: on, type: LockType.pin, biometricAvailable: false);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const builder = HomeWidgetSnapshotBuilder();
  const preferences = CyclePreferences(onboardingCompleted: true);
  final today = DateTime(2026, 6, 10);
  List<CycleEvent> cycles(DateTime last, {DateTime? end}) => [
    CycleEvent(id: 'p0', startDate: last, endDate: end),
    for (var i = 1; i <= 6; i++)
      CycleEvent(
        id: 'p$i',
        startDate: addCalendarDays(last, -28 * i),
        endDate: addCalendarDays(last, -28 * i + 4),
      ),
  ];
  EstimatePolicy policy({
    TrackingGoal goal = TrackingGoal.trackPeriods,
    bool postpartum = false,
    bool hormonal = false,
  }) => resolveEstimatePolicy(
    goal: goal,
    pregnancyActive: goal == TrackingGoal.pregnancy,
    postpartum: postpartum,
    hormonalContraception: hormonal,
    predictPeriods: true,
  );

  group('Snapshot', () {
    test('the ring and the week move on with the date', () {
      final snapshot = builder.build(
        periods: cycles(DateTime(2026, 6), end: DateTime(2026, 6, 5)),
        preferences: preferences,
        logs: [DailyLog(date: DateTime(2026, 6, 9), mood: 'Calm')],
        today: today,
        policy: policy(),
        days: 30,
      );
      final now = snapshot.entryFor(today)!;
      expect(now.ring!.day, 10);
      expect(now.ring!.length, 28);
      expect(now.week, hasLength(13));
      // Jun 4 and 5 were the period; the 9th has a record.
      expect(now.week.substring(0, 2), 'pp');
      expect(now.week[5], anyOf(HomeWidgetMark.logged, 'F', 'O'));

      final later = snapshot.entryFor(DateTime(2026, 6, 27))!;
      expect(later.ring!.day, 27);
      expect(later.week.substring(6), contains(HomeWidgetMark.expected));
      expect(
        later.week.substring(0, 6),
        isNot(contains(HomeWidgetMark.expected)),
      );
    });

    test('a period going on is recorded so far and expected after', () {
      final snapshot = builder.build(
        periods: cycles(DateTime(2026, 6, 9)),
        preferences: preferences,
        today: today,
        policy: policy(),
        days: 1,
      );
      final week = snapshot.entries.single.week;
      expect(week[5], HomeWidgetMark.period);
      expect(week.substring(6, 10), 'eeee');
    });

    test('an estimate is given as a range', () {
      final entry = builder.build(
        periods: cycles(DateTime(2026, 6), end: DateTime(2026, 6, 5)),
        preferences: preferences,
        today: today,
        policy: policy(),
        days: 1,
      ).entries.single;
      expect(entry.subtitle, contains('est.'));
      expect(entry.subtitle, contains('–'));
    });

    test('nothing cyclic in pregnancy or after it', () {
      for (final quiet in [
        policy(goal: TrackingGoal.pregnancy),
        policy(postpartum: true),
      ]) {
        final snapshot = builder.build(
          periods: cycles(DateTime(2026, 6), end: DateTime(2026, 6, 5)),
          preferences: preferences,
          logs: [
            DailyLog(date: DateTime(2026, 6, 9), flow: FlowIntensity.light),
          ],
          today: today,
          policy: quiet,
          days: 20,
        );
        for (final entry in snapshot.entries) {
          expect(entry.ring, isNull);
          expect(entry.week, matches(RegExp(r'^[.+]{13}$')));
        }
      }
    });

    test('on hormonal contraception no phase is named or drawn', () {
      final entry = builder.build(
        periods: cycles(DateTime(2026, 6), end: DateTime(2026, 6, 5)),
        preferences: preferences,
        today: today,
        policy: policy(hormonal: true),
        days: 1,
      ).entries.single;
      expect(entry.phase, HomeWidgetPhase.neutral);
      expect(entry.detail, isNot(contains('Follicular')));
      expect(entry.ring!.fertileFrom, 0);
      expect(entry.ring!.ovulation, 0);
      expect(entry.week.toLowerCase(), isNot(contains('f')));
    });

    test('a discreet one holds no cycle, no companion and no choices', () {
      final text = builder.build(
        periods: cycles(DateTime(2026, 6)),
        preferences: preferences,
        logs: [DailyLog(date: today, mood: 'Calm')],
        today: today,
        discreet: true,
        quick: const [
          HomeWidgetQuickItem(id: 'mood|Calm', label: 'Calm', symbol: 'calm'),
        ],
        companion: HomeWidgetCompanion(
          asset: 'luna',
          name: 'Luna',
          line: (_) => 'Hello',
        ),
      ).encode();
      for (final word in ['Calm', 'Luna', 'ring', 'week"', 'Period', 'Hello']) {
        expect(text, isNot(contains(word)), reason: word);
      }
    });

    test('Android gets its own number for the first day of the week', () {
      for (final (day, android) in [
        (DateTime.monday, 2),
        (DateTime.saturday, 7),
        (DateTime.sunday, 1),
      ]) {
        final json = jsonDecode(
          builder.build(
            periods: const [],
            preferences: preferences,
            today: today,
            weekStart: day,
            days: 1,
          ).encode(),
        ) as Map<String, dynamic>;
        expect(json['weekStart'], android);
      }
    });
  });

  test('the companion never asks for a visit, and is quiet after a loss', () {
    final lines = {
      for (var i = 0; i < 40; i++) companionLine('Luna', addCalendarDays(today, i)),
    };
    expect(lines.length, greaterThan(8));
    for (final line in lines) {
      expect(line, startsWith('Luna '));
      expect(line, isNot(matches(RegExp('miss|come back|period|cycle|day'))));
    }
    expect(companionLine('Luna', today, loss: true), 'Luna is here with you.');
  });

  group('Quick log', () {
    test('favourites first, and nothing that should not be seen', () {
      final picks = quickLogPicks([
        LogPick.tryParse('mood|Horny')!,
        LogPick.tryParse('symptomsBody|Vaginal dryness')!,
        LogPick.tryParse('symptomsBody|Migraine')!,
      ]);
      expect(picks.first.id, 'symptomsBody|Migraine');
      expect(picks, hasLength(quickLogLimit));
      expect(picks.map((p) => p.id), isNot(contains('mood|Horny')));
      for (final pick in picks) {
        expect(privateLogGroups, isNot(contains(logGroupOf(pick.field.id)!.id)));
        final drawing =
            'android/app/src/main/res/drawable/'
            'symbol_${quickLogSymbol(pick)}.xml';
        expect(File(drawing).existsSync(), isTrue, reason: drawing);
      }
    });

    ProviderContainer app(FakePhone phone, {bool locked = false}) {
      final container = ProviderContainer(
        overrides: [
          systemBridgeProvider.overrideWithValue(phone),
          lockStatusProvider.overrideWith((_) async => lock(on: locked)),
        ],
      );
      addTearDown(container.dispose);
      return container;
    }

    Future<void> ready(ProviderContainer app) async {
      await app.read(cycleTrackerControllerProvider.future);
      await app.read(lockStatusProvider.future);
      await app.read(homeWidgetDiscreetProvider.future);
    }

    test('files each tap on its own day beside what is there', () async {
      SharedPreferences.setMockInitialValues(ShotSeed.typical());
      final phone = FakePhone();
      final container = app(phone);
      await ready(container);
      final now = container.read(todayProvider);
      final yesterday = addCalendarDays(now, -1);
      phone.waiting = {
        homeWidgetDateKey(now): ['mood|Tired', 'symptomsBody|Cramps'],
        homeWidgetDateKey(yesterday): ['symptomsBody|Headache'],
      };
      final before = container
          .read(cycleTrackerControllerProvider)
          .requireValue
          .logFor(now)!;

      await container.read(quickLogFilingProvider).sync();

      final tracker = container
          .read(cycleTrackerControllerProvider)
          .requireValue;
      final log = tracker.logFor(now)!;
      expect(log.moods, [...before.moods, 'Tired']);
      expect(log.symptoms, [...before.symptoms, 'Cramps']);
      expect(tracker.logFor(yesterday)!.symptoms, contains('Headache'));
      expect(phone.waiting.values.expand((ids) => ids), isEmpty);
      expect(
        phone.marks!.$2,
        containsAll(['mood|Calm', 'mood|Tired', 'symptomsBody|Cramps']),
      );

      // The same tap twice changes nothing, and nothing is told twice.
      phone.waiting = {
        homeWidgetDateKey(now): ['mood|Tired'],
      };
      await container.read(quickLogFilingProvider).sync();
      expect(
        container
            .read(cycleTrackerControllerProvider)
            .requireValue
            .logFor(now)!
            .moods,
        log.moods,
      );
      expect(phone.marksSet, 1);
    });

    test('what can never be stored does not wait for ever', () async {
      SharedPreferences.setMockInitialValues(ShotSeed.typical());
      final phone = FakePhone({
        '2999-01-01': ['mood|Calm'],
        'not a day': ['mood|Calm'],
        '2026-01-01': ['mood|Nonsense'],
      });
      final container = app(phone);
      await ready(container);
      await container.read(quickLogFilingProvider).sync();
      expect(phone.waiting.values.expand((ids) => ids), isEmpty);
    });

    test('with the app lock on the widget is told of nothing', () async {
      SharedPreferences.setMockInitialValues(ShotSeed.typical());
      final phone = FakePhone();
      final container = app(phone, locked: true);
      await ready(container);
      expect(
        container.read(widgetsPrivateProvider).requireValue,
        WidgetsPrivate.appLock,
      );
      await container.read(quickLogFilingProvider).sync();
      expect(phone.marks!.$2, isEmpty);
    });
  });

  test('another name makes the widgets private', () {
    addTearDown(() => CurrentLook.value = AppLook.classic);
    CurrentLook.value = AppLook.moon;
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(
      container.read(widgetsPrivateProvider).requireValue,
      WidgetsPrivate.discreetIcon,
    );
  });

  test('the previews have the colours of the widgets', () {
    Map<String, int> read(String folder) => {
      for (final match in RegExp(
        'name="widget_([a-z_]+)">#([0-9A-F]+)<',
      ).allMatches(
        File(
          'android/app/src/main/res/$folder/colors.xml',
        ).readAsStringSync(),
      ))
        match[1]!: int.parse(match[2]!.padLeft(8, 'F'), radix: 16),
    };
    final light = read('values');
    final dark = read('values-night');
    expect(light.keys.toSet(), dark.keys.toSet());
    for (final MapEntry(:key, :value) in WidgetPalette.colours.entries) {
      expect((light[key], dark[key]), value, reason: key);
    }
  });
}
