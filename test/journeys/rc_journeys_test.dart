import 'package:cyclecare/core/utils/date_helpers.dart';
import 'package:cyclecare/features/pet/pet_models.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shots/shot_harness.dart';
import 'robot.dart';

void main() {
  journey('paint period days in the calendar, then take them back', (tester) async {
    final robot = await Robot.launch(tester, route: '/home', prefs: ShotSeed.empty());
    final from = robot.today.subtract(const Duration(days: 3));

    await robot.paintPeriodDays(from, robot.today);

    final period = robot.stored.periods.single;
    expect(dateOnly(period.startDate), from);
    expect(dateOnly(period.lastRecordedDay), robot.today);

    await robot.tap(robot.undoButton);
    expect(robot.stored.periods, isEmpty);
    expect(tester.takeException(), isNull);
  });

  journey('end a period from the Log', (tester) async {
    final robot = await Robot.launch(
      tester,
      route: '/home',
      prefs: ShotSeed.typical(cycleDay: 3),
    );
    final current = robot.stored.periods
        .firstWhere((p) => p.endDate == null, orElse: () => robot.stored.periods.first);
    expect(robot.stored.activePeriod, isNotNull);

    await robot.endPeriodToday();

    final ended = robot.stored.periods.firstWhere((p) => p.id == current.id);
    expect(ended.endDate, isNotNull);
    expect(dateOnly(ended.endDate!), robot.today);
    expect(robot.stored.activePeriod?.endRecorded ?? true, isTrue);
    expect(tester.takeException(), isNull);
  });

  journey('quick log on Home, then undo it', (tester) async {
    final robot = await Robot.launch(tester, route: '/home', prefs: ShotSeed.typical());
    final before = robot.stored.logFor(robot.today)!;
    expect(before.symptoms, isNot(contains('Headache')));

    await robot.quickLog('Headache');
    expect(robot.stored.logFor(robot.today)!.symptoms, contains('Headache'));

    await robot.tap(robot.undoButton);
    final after = robot.stored.logFor(robot.today)!;
    expect(after.symptoms, before.symptoms);
    expect(after.moods, before.moods);
    expect(tester.takeException(), isNull);
  });

  journey('first run without a companion: none anywhere', (tester) async {
    final robot = await Robot.launch(tester, prefs: ShotSeed.firstRun());

    await robot.completeFirstRun(companion: 'No companion, thanks');

    expect(robot.companionVisibility, CompanionVisibility.hide);
    expect(robot.companionOnHome, findsNothing);
    await robot.tap(robot.careTab);
    expect(robot.companionCharacter, findsNothing);
    expect(robot.textContaining('garden'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  journey('a garden visit opens the day behind a plant', (tester) async {
    final robot = await Robot.launch(tester, route: '/home', prefs: ShotSeed.typical());
    final day = robot.today.subtract(const Duration(days: 2));
    expect(robot.stored.logFor(day), isNotNull, reason: 'the seed logs it');

    await robot.visitGarden(day);
    await robot.tap(robot.openGardenDayButton);

    expect(robot.location, '/log');
    expect(robot.stored.selectedDate, day);
    expect(tester.takeException(), isNull);
  });
}
