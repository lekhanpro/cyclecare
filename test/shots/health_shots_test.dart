// Health hub, help sheet, assistant and Learn.
// Run with --dart-define=SHOTS=true; writes build/shots/health-*.png.
import 'package:cyclecare/features/health/application/help_region_controller.dart';
import 'package:cyclecare/features/health/domain/self_checks.dart';
import 'package:cyclecare/features/health/presentation/premenstrual_screen.dart';
import 'package:cyclecare/features/health/presentation/self_check_screen.dart';
import 'package:cyclecare/features/health/presentation/get_help_sheet.dart';
import 'package:cyclecare/features/health/domain/urgent_advice.dart';
import 'package:cyclecare/features/health/health_screen.dart';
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
      await tester.tap(find.text('Self checks'));
      await settleShot(tester);
      await captureShot(tester, 'health-checks-$mode');
    });
    testShot('self check $mode', (tester) async {
      await pumpShotScreen(
        tester,
        SelfCheckScreen(check: selfChecks.last),
        dark: dark,
      );
      await captureShot(tester, 'health-check-intro-$mode');
      await tester.tap(find.byKey(const ValueKey('self-check-start')));
      await settleShot(tester);
      await captureShot(tester, 'health-check-question-$mode');
      for (var i = 0; i < 2; i++) {
        await tester.tap(find.byKey(const ValueKey('answer-true')));
        await settleShot(tester);
      }
      await captureShot(tester, 'health-check-support-$mode');
      await tester.ensureVisible(find.byKey(const ValueKey('self-check-next')));
      await tester.tap(find.byKey(const ValueKey('self-check-next')));
      await settleShot(tester);
      for (var i = 2; i < 7; i++) {
        await tester.tap(find.byKey(const ValueKey('answer-true')));
        await settleShot(tester);
      }
      await captureShot(tester, 'health-check-result-$mode');
    });
    testShot('breast check $mode', (tester) async {
      await pumpShotApp(tester, route: '/breast-check', dark: dark);
      await captureShot(tester, 'health-breast-0-$mode');
      await tester.tap(find.byKey(const ValueKey('breast-check-start')));
      await settleShot(tester);
      for (var i = 1; i <= 3; i++) {
        await captureShot(tester, 'health-breast-$i-$mode');
        if (i == 3) break;
        await tester.tap(find.byKey(const ValueKey('breast-check-next')));
        await settleShot(tester);
      }
      await tester.tap(find.byKey(const ValueKey('breast-check-changed')));
      await settleShot(tester);
      await captureShot(tester, 'health-breast-changed-$mode');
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
  testShot('health at large text', (tester) async {
    await pumpShotScreen(
      tester,
      const HealthScreen(),
      width: 320,
      height: 2600,
      textScale: 2,
    );
    await captureShot(tester, 'health-hub-320-large');
    await tester.tap(find.text('Self checks'));
    await settleShot(tester);
    await captureShot(tester, 'health-checks-320-large');
    await pumpShotScreen(
      tester,
      SelfCheckScreen(check: selfChecks.last),
      width: 320,
      textScale: 2,
    );
    await tester.ensureVisible(find.byKey(const ValueKey('self-check-start')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('self-check-start')));
    await settleShot(tester);
    await captureShot(tester, 'health-check-question-320-large');
  });
}
