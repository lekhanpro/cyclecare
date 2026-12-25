import 'package:flutter_test/flutter_test.dart';

import '../shots/shot_harness.dart';
import 'robot.dart';

void main() {
  journey('first run: landing, onboarding, then Home with no period yet', (tester) async {
    final robot = await Robot.launch(tester, prefs: ShotSeed.firstRun());
    expect(robot.getStartedButton, findsOneWidget);
    expect(robot.stored.preferences.onboardingCompleted, isFalse);

    await robot.completeFirstRun();

    expect(robot.homeHeadline, findsOneWidget);
    expect(robot.stored.preferences.onboardingCompleted, isTrue);
    expect(robot.stored.periods, isEmpty);
    expect(robot.stored.logs, isEmpty);
    expect(tester.takeException(), isNull);
  });
}
