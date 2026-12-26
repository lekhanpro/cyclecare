import 'dart:convert';

import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/pregnancy/application/pregnancy_controller.dart';
import 'package:cyclecare/features/stages/application/after_birth_controller.dart';
import 'package:cyclecare/features/stages/application/antenatal_controller.dart';
import 'package:cyclecare/features/stages/application/first_period_controller.dart';
import 'package:cyclecare/features/stages/application/movement_diary_controller.dart';
import 'package:cyclecare/features/stages/domain/after_birth.dart';
import 'package:cyclecare/features/stages/domain/antenatal_schedules.dart';
import 'package:cyclecare/features/stages/domain/movement_diary.dart';
import 'package:cyclecare/features/stages/presentation/after_birth_screen.dart';
import 'package:cyclecare/features/stages/presentation/baby_movements_screen.dart';
import 'package:cyclecare/features/stages/presentation/fertility_chart_screen.dart';
import 'package:cyclecare/features/stages/presentation/first_period_screen.dart';
import 'package:cyclecare/features/stages/presentation/pregnancy_checklist_screen.dart';
import 'package:cyclecare/features/stages/presentation/pregnancy_foods_screen.dart';
import 'package:cyclecare/features/stages/presentation/two_week_wait_screen.dart';
import 'package:cyclecare/features/tracking/application/life_stage_provider.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../pregnancy/fakes.dart';

void main() {
  final today = DateTime(2026, 12, 26);
  late TestWorld world;
  setUp(() => world = TestWorld(today.add(const Duration(hours: 10))));

  Map<String, Object> pregnant(int week) => {
    'cc.preg.active': true,
    'cc.preg.dueDate': addCalendarDays(today, 280 - week * 7).toIso8601String(),
  };

  List<CycleEvent> cycles(int count, {int length = 28, int cycleDay = 18}) => [
    for (var i = 0; i < count; i++)
      period(addCalendarDays(today, -(cycleDay - 1) - i * length)),
  ];

  testWidgets('movements: advice first, a session, and gone when it ends', (
    tester,
  ) async {
    seed(goal: TrackingGoal.pregnancy, extra: pregnant(30));
    final container = world.container();
    await pumpScreen(tester, container, const BabyMovementsScreen());
    expect(find.text('If movements are fewer, stop or change'), findsOneWidget);
    expect(find.textContaining('Do not wait until tomorrow'), findsOneWidget);
    expect(find.textContaining('home doppler'), findsOneWidget);
    expect(find.textContaining('no number of movements'), findsOneWidget);

    await tapOn(tester, find.text('I am feeling for movements'));
    await tapOn(tester, find.text('Less, slower or weaker'));
    expect(
      find.text('Call your midwife or maternity unit now'),
      findsOneWidget,
    );
    await tapOn(tester, find.text('Save'));
    expect(
      container.read(movementSessionsProvider).requireValue.single.feel,
      MovementFeel.less,
    );
    expect(
      find.text('Call your midwife or maternity unit now'),
      findsOneWidget,
    );
    await scrollThrough(tester);

    await container.read(pregnancyProvider.notifier).endWithoutBirth(today);
    await tester.pumpAndSettle();
    expect(find.text('Nothing to show here now'), findsOneWidget);
    expect(
      find.textContaining(RegExp('baby', caseSensitive: false)),
      findsNothing,
    );
  });

  testWidgets('movements wait for 16 weeks', (tester) async {
    seed(goal: TrackingGoal.pregnancy, extra: pregnant(14));
    await pumpScreen(tester, world.container(), const BabyMovementsScreen());
    expect(find.text('Nothing to show here now'), findsOneWidget);
  });

  testWidgets('checklist: choose a schedule, tick a line', (tester) async {
    seed(goal: TrackingGoal.pregnancy, extra: pregnant(20));
    final container = world.container();
    await pumpScreen(tester, container, const PregnancyChecklistScreen());
    expect(find.text('Choose a schedule to see the weeks'), findsOneWidget);
    await tapOn(tester, find.text('UK (NHS)'));
    expect(find.text('20 weeks: '), findsNothing);
    expect(find.text('18 to 21 weeks: 20-week screening scan'), findsOneWidget);
    await tapOn(tester, find.text('Mid-pregnancy scan'));
    final choices = container.read(antenatalChoicesProvider).requireValue;
    expect(choices.region, AntenatalRegion.uk);
    expect(choices.done, {'uk.anomaly.scan'});
    await tester.scrollUntilVisible(
      find.text('Packing list'),
      400,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Packing list'), findsOneWidget);
    await scrollThrough(tester);
  });

  testWidgets('foods: search narrows the list', (tester) async {
    seed();
    await pumpScreen(tester, world.container(), const PregnancyFoodsScreen());
    await tester.enterText(find.byType(TextField), 'brie');
    await tester.pumpAndSettle();
    expect(find.text('1 food'), findsOneWidget);
    expect(
      find.text('Soft mould-ripened and soft blue cheese'),
      findsOneWidget,
    );
    await scrollThrough(tester);
  });

  testWidgets('fertility chart: cycles, shift and privacy', (tester) async {
    final periods = cycles(2);
    final start = periods.first.startDate;
    seed(
      goal: TrackingGoal.tryingToConceive,
      periods: periods,
      logs: [
        for (var d = 0; d < 18; d++)
          DailyLog(
            date: addCalendarDays(start, d),
            temperatureCelsius: d < 12 ? 36.35 : 36.8,
            temperatureContext: const ['Usual conditions'],
            ovulationTest: d == 11 ? 'Positive' : null,
            cervicalMucus: d == 10 ? 'Egg-white' : null,
            intimacy: d == 10 ? 'Partnered' : null,
          ),
      ],
    );
    await pumpScreen(tester, world.container(), const FertilityChartScreen());
    expect(find.text('Cycle 2 of 2, 18 days'), findsOneWidget);
    expect(
      find.textContaining('rose and stayed up from day 13'),
      findsOneWidget,
    );
    await tapOn(tester, find.byTooltip('Earlier cycle'));
    expect(find.text('Cycle 1 of 2, 28 days'), findsOneWidget);
    await tapOn(tester, find.text('List'));
    expect(find.textContaining('No temperatures'), findsOneWidget);
    await scrollThrough(tester);
  });

  testWidgets('fertility chart hides with private sections', (tester) async {
    seed(
      goal: TrackingGoal.tryingToConceive,
      periods: cycles(2),
      extra: {'cc.log.hide_private.v1': true},
    );
    await pumpScreen(tester, world.container(), const FertilityChartScreen());
    expect(
      find.text('Hidden while private sections are hidden'),
      findsOneWidget,
    );
  });

  testWidgets('two week wait: dates and no symptom reading', (tester) async {
    seed(goal: TrackingGoal.tryingToConceive, periods: cycles(5));
    await pumpScreen(tester, world.container(), const TwoWeekWaitScreen());
    expect(find.textContaining('until a test is reliable'), findsOneWidget);
    expect(find.textContaining('does not read them'), findsOneWidget);
    await scrollThrough(tester);
  });

  testWidgets('first periods: the switch is the public goal', (tester) async {
    seed(periods: cycles(1, cycleDay: 3));
    final container = world.container();
    await pumpScreen(tester, container, const FirstPeriodScreen());
    expect(find.textContaining('Off.'), findsOneWidget);
    await tapOn(tester, find.bySemanticsLabel('First period mode'));
    expect(container.read(firstPeriodModeOnProvider), isTrue);
    final policy = container.read(estimatePolicyProvider);
    expect(policy.fertility, isFalse);
    expect(policy.period, isFalse);
    expect(find.textContaining('a few periods are recorded'), findsWidgets);
    expect(find.text('Pads'), findsOneWidget);
    await scrollThrough(tester);
  });

  testWidgets('after birth: a feed, a nappy and a recovery check', (
    tester,
  ) async {
    final birth = addCalendarDays(today, -6);
    seed(
      extra: {
        'cc.life.postpartum_since': birth.toIso8601String(),
        'cc.life.postpartum_birth': true,
        'cc.postpartum.records.v1': jsonEncode({
          'version': 1,
          'birth': birth.toIso8601String(),
          'notes': <Object>[],
        }),
      },
    );
    final container = world.container();
    await pumpScreen(tester, container, const AfterBirthScreen());
    await tapOn(tester, find.bySemanticsLabel('Start a left feed timer'));
    expect(find.textContaining('Left, since'), findsOneWidget);
    await tapOn(tester, find.text('Stop'));
    expect(container.read(feedsProvider).requireValue.single.running, isFalse);

    await tapOn(tester, find.bySemanticsLabel('Add a wet nappy'));
    expect(find.text('Today so far: 1 wet, 0 dirty.'), findsOneWidget);

    await tapOn(tester, find.text('Start a check'));
    await tapOn(tester, find.bySemanticsLabel('Legs: Worse or worrying'));
    await tapOn(tester, find.text('Save'));
    expect(container.read(recoveryChecksProvider).requireValue.single.worse, [
      RecoveryArea.legs,
    ]);
    expect(find.text('If you have any of these, get help now'), findsOneWidget);
    await scrollThrough(tester);
  });

  testWidgets('after a loss the after-birth page shows nothing', (
    tester,
  ) async {
    seed(
      extra: {
        'cc.life.postpartum_since': today.toIso8601String(),
        'cc.life.postpartum_birth': false,
      },
    );
    await pumpScreen(tester, world.container(), const AfterBirthScreen());
    expect(find.text('Nothing to show here now'), findsOneWidget);
  });
}
