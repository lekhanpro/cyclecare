// Found while trying out the web version: choosing Reduced under Motion closed
// the settings page it was chosen on.

import 'package:cyclecare/features/settings/presentation/appearance_settings_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../journeys/robot.dart';
import '../shots/shot_harness.dart';

void main() {
  journey('choosing less motion leaves the page open', (tester) async {
    await Robot.launch(
      tester,
      route: '/settings',
      prefs: ShotSeed.typical(),
      reducedMotion: false,
    );
    Navigator.of(tester.element(find.byType(Scrollable).first)).push(
      MaterialPageRoute<void>(builder: (_) => const AppearanceSettingsPage()),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Reduced'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(AppearanceSettingsPage), findsOneWidget);
  });
}
