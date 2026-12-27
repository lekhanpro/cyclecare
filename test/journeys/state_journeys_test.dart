import 'package:cyclecare/core/utils/date_helpers.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shots/shot_harness.dart';
import 'robot.dart';

void main() {
  journey('late period: Home asks gently, and logging the start clears the alert', (tester) async {
    final robot = await Robot.launch(tester, route: '/home', prefs: ShotSeed.late());
    expect(robot.lateAlert, findsOneWidget);
    expect(robot.stored.prediction, isNotNull);
    final periodsBefore = robot.stored.periods.length;

    await robot.tap(robot.periodStartedButton);

    expect(robot.stored.periods, hasLength(periodsBefore + 1));
    expect(dateOnly(robot.stored.periods.first.startDate), robot.today);
    expect(robot.lateAlert, findsNothing);
    expect(tester.takeException(), isNull);
  });

  journey('pregnancy on: due date from the sheet turns the mode on', (tester) async {
    final robot = await Robot.launch(tester, route: '/home', prefs: ShotSeed.typical());
    expect(robot.pregnancyOn, isFalse);

    await robot.startPregnancy();

    expect(robot.pregnancyOn, isTrue);
    expect(robot.setDueDateButton, findsNothing, reason: 'the empty state is replaced');
    expect(tester.takeException(), isNull);
  });
}
