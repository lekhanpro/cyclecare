// The website's screenshots: real screens, sample records, a phone's shape.
// Written to build/shots/site-<slot>-<mode>.png; docs/site/encode_shots.py
// turns them into the sizes the pages use.
import 'dart:convert';

import 'package:cyclecare/core/services/security_service.dart';
import 'package:cyclecare/features/app/app_lock_screen.dart';
import 'package:cyclecare/features/settings/application/app_lock_controller.dart';
import 'package:cyclecare/features/stages/stage_routes.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_security.dart';
import 'shot_harness.dart';

void main() {
  const slots = {
    'home': '/home',
    'calendar': '/calendar',
    'log': '/log',
    'insights': '/insights',
    'garden': '/pet',
    'report': '/health-report',
    'pregnancy': '/pregnancy',
  };
  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';
    for (final MapEntry(key: slot, value: route) in slots.entries) {
      testShot('site $slot $mode', (tester) async {
        await pumpShotApp(tester, route: route, dark: dark);
        await captureShot(tester, 'site-$slot-$mode');
        expect(tester.takeException(), isNull);
      });
    }
  }

  testShot('site first period', (tester) async {
    await pumpShotApp(
      tester,
      route: StageRoutes.firstPeriod,
      prefs: {
        ...ShotSeed.encode(
          periods: const [],
          logs: const [],
          preferences: const CyclePreferences(onboardingCompleted: true),
        ),
        'cc.stages.first_period.v1': jsonEncode({'version': 1, 'on': true}),
      },
    );
    await captureShot(tester, 'site-first-light');
  });
  testShot('site lock', (tester) async {
    FlutterSecureStorage.setMockInitialValues({'cyclecare.pin': 'fast:2580'});
    await pumpShotScreen(
      tester,
      const AppLockScreen(child: SizedBox()),
      dark: true,
      height: 844,
      prefs: {
        ...ShotSeed.typical(),
        'cyclecare.lock_enabled': true,
        'cyclecare.lock_type': 'biometric',
      },
      overrides: [
        securityServiceProvider.overrideWithValue(
          SecurityService(localAuth: FakeAuth()..answer = false, hasher: const FastHasher()),
        ),
      ],
    );
    await captureShot(tester, 'site-lock-dark');
  });
}
