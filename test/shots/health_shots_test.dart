// Health hub, help sheet, assistant and Learn.
// Run with --dart-define=SHOTS=true; writes build/shots/health-*.png.
import 'package:cyclecare/features/health/application/help_region_controller.dart';
import 'package:cyclecare/features/health/presentation/premenstrual_screen.dart';
import 'package:cyclecare/features/health/presentation/get_help_sheet.dart';
import 'package:cyclecare/features/health/domain/urgent_advice.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'shot_harness.dart';

void main() {
  final india = [deviceCountryProvider.overrideWithValue('IN')];
  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';
    testShot('health hub $mode', (tester) async {
      await pumpShotApp(tester, route: '/health', dark: dark, height: 1300);
      await captureShot(tester, 'health-hub-$mode');
      await tester.tap(find.text('Pain'));
      await settleShot(tester);
      await captureShot(tester, 'health-pain-$mode');
    });
    testShot('assistant $mode', (tester) async {
      await pumpShotApp(
        tester,
        route: '/ai-chat',
        dark: dark,
        height: 1300,
        overrides: india,
      );
      await tester.enterText(find.byType(TextField), 'What helps with cramps?');
      await tester.pump();
      await tester.tap(find.bySemanticsLabel('Send'));
      await settleShot(tester);
      await captureShot(tester, 'health-assistant-$mode');
    });
    testShot('report $mode', (tester) async {
      await pumpShotApp(
        tester,
        route: '/health-report',
        dark: dark,
        height: 1700,
      );
      await captureShot(tester, 'health-report-form-$mode');
      await tester.tap(find.text('Preview report'));
      await settleShot(tester);
      await captureShot(tester, 'health-report-preview-$mode');
    });
    testShot('check-in $mode', (tester) async {
      await pumpShotScreen(
        tester,
        const PremenstrualScreen(),
        dark: dark,
        height: 1500,
      );
      await captureShot(tester, 'health-checkin-$mode');
    });
    testShot('help $mode', (tester) async {
      await pumpShotScreen(
        tester,
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () =>
                  showGetHelpSheet(context, reason: UrgentReason.heavyBleeding),
              child: const Text('Open'),
            ),
          ),
        ),
        dark: dark,
        height: 1000,
        overrides: india,
      );
      await tester.tap(find.text('Open'));
      await settleShot(tester);
      await captureShot(tester, 'health-help-$mode');
    });
  }
}
