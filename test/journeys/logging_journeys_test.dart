import 'package:cyclecare/core/utils/date_helpers.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shots/shot_harness.dart';
import 'robot.dart';

void main() {
  journey('log a period today from Home', (tester) async {
    final robot = await Robot.launch(tester, route: '/home', prefs: ShotSeed.empty());
    expect(robot.stored.periods, isEmpty);

    await robot.tap(robot.chooseFirstPeriodButton);
    await robot.tap(robot.todayChoice);

    expect(robot.stored.periods, hasLength(1));
    expect(dateOnly(robot.stored.periods.single.startDate), robot.today);
    expect(robot.periodDayOne, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  journey('log a symptom today from the Log screen', (tester) async {
    final robot = await Robot.launch(tester, route: '/log', prefs: ShotSeed.empty());
    expect(robot.stored.logFor(robot.today), isNull);

    await robot.chooseLogOption('symptoms', 'symptomsBody', 'Cramps');
    await robot.waitForAutosave();

    final saved = robot.stored.logFor(robot.today);
    expect(saved, isNotNull);
    expect(saved!.symptoms, contains('Cramps'));
    expect(tester.takeException(), isNull);
  });

  journey('edit a past day: add a symptom to an existing log', (tester) async {
    final robot = await Robot.launch(tester, route: '/home', prefs: ShotSeed.typical());
    final past = robot.today.subtract(const Duration(days: 2));
    final before = robot.stored.logFor(past);
    expect(before, isNotNull, reason: 'the seed logs two days ago');
    expect(before!.symptoms, isNot(contains('Headache')));

    await robot.openLogFor(past);
    await robot.chooseLogOption('symptoms', 'symptomsBody', 'Headache');
    await robot.waitForAutosave();

    final after = robot.stored.logFor(past)!;
    expect(after.symptoms, contains('Headache'));
    expect(after.symptoms, containsAll(before.symptoms), reason: 'earlier entries stay');
    expect(after.mood, before.mood);
    expect(robot.stored.logFor(robot.today)?.symptoms, ['Bloating'], reason: 'today untouched');
    expect(tester.takeException(), isNull);
  });

  journey('the Log button opens on today whatever day was looked at', (tester) async {
    final robot = await Robot.launch(tester, route: '/home', prefs: ShotSeed.typical());
    await robot.openLogFor(robot.today.subtract(const Duration(days: 2)));
    expect(robot.stored.selectedDate, isNot(robot.today));
    await robot.closeLog();
    expect(robot.location, '/calendar');
    await robot.openLog();
    expect(robot.location, '/log');
    expect(robot.stored.selectedDate, robot.today);
  });
}
