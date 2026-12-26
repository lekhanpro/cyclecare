// Health Connect, for visual review.
// Run with --dart-define=SHOTS=true; writes build/shots/phone-*.png.
import 'package:cyclecare/features/health_connect/data/health_connect_bridge.dart';
import 'package:cyclecare/features/health_connect/domain/phone_record.dart';
import 'package:cyclecare/features/health_connect/presentation/health_connect_screen.dart';
import 'package:cyclecare/features/health_connect/presentation/phone_cards.dart';
import 'package:cyclecare/features/settings/data_settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../features/health_connect/fake_phone_bridge.dart';
import '../features/health_connect/phone_seed.dart';
import 'shot_harness.dart';

void main() {
  FakePhoneBridge allowed() => FakePhoneBridge()
    ..allowed = {
      for (final type in PhoneType.values) type.permission,
      for (final type in PhoneWrite.values) type.permission,
    };
  // Steps come from the seed, not from the empty phone.
  FakePhoneBridge silent() => allowed()..broken = PhoneProblem.unavailable;

  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';
    testShot('health connect $mode', (tester) async {
      final seed = phoneSeed(ShotSeed.typical(), ShotSeed.today);
      await pumpShotScreen(
        tester,
        const HealthConnectScreen(),
        dark: dark,
        height: 1900,
        prefs: seed,
        overrides: [phoneBridgeProvider.overrideWithValue(allowed())],
      );
      await captureShot(tester, 'phone-page-$mode');
      await pumpShotApp(
        tester,
        route: '/log',
        dark: dark,
        height: 9000,
        prefs: seed,
        overrides: [phoneBridgeProvider.overrideWithValue(silent())],
      );
      await captureShot(tester, 'phone-log-$mode');
      await pumpShotApp(
        tester,
        route: '/home',
        dark: dark,
        height: 5200,
        prefs: seed,
        overrides: [phoneBridgeProvider.overrideWithValue(silent())],
      );
      await captureShot(tester, 'phone-home-$mode');
      expect(tester.takeException(), isNull);
    });
  }

  testShot('health connect other states', (tester) async {
    final seed = phoneSeed(ShotSeed.typical(), ShotSeed.today);
    await pumpShotScreen(
      tester,
      const HealthConnectScreen(),
      width: 320,
      height: 4600,
      textScale: 2,
      prefs: seed,
      overrides: [
        phoneBridgeProvider.overrideWithValue(
          allowed()..revoke(PhoneType.sleep),
        ),
      ],
    );
    await captureShot(tester, 'phone-page-large');
  });

  testShot('health connect log large', (tester) async {
    await pumpShotApp(
      tester,
      route: '/log',
      width: 320,
      height: 16000,
      textScale: 2,
      prefs: phoneSeed(ShotSeed.typical(), ShotSeed.today),
      overrides: [phoneBridgeProvider.overrideWithValue(silent())],
    );
    await captureShot(tester, 'phone-log-large');
    expect(tester.takeException(), isNull);
  });

  testShot('health connect missing', (tester) async {
    await pumpShotScreen(
      tester,
      const HealthConnectScreen(),
      height: 844,
      overrides: [
        phoneBridgeProvider.overrideWithValue(
          FakePhoneBridge()..accessState = PhoneAccess.needsApp,
        ),
      ],
    );
    await captureShot(tester, 'phone-page-missing');
  });

  testShot('health connect entry', (tester) async {
    await pumpShotScreen(
      tester,
      const DataSettingsScreen(),
      height: 1200,
      overrides: [phoneBridgeProvider.overrideWithValue(allowed())],
    );
    await captureShot(tester, 'phone-entry');
  });

  for (final (name, width, scale) in [('', 390.0, 1.0), ('-large', 320.0, 2.0)]) {
    testShot('phone cards$name', (tester) async {
      final seed = phoneSeed(ShotSeed.typical(), ShotSeed.today);
      await pumpShotScreen(
        tester,
        Scaffold(
          body: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const StepsCard(),
              const SizedBox(height: 16),
              SleepFromPhoneRow(day: ShotSeed.today),
              const SizedBox(height: 16),
              const StepsSection(),
            ],
          ),
        ),
        width: width,
        textScale: scale,
        height: scale == 1 ? 600 : 1100,
        prefs: seed,
        overrides: [phoneBridgeProvider.overrideWithValue(silent())],
      );
      await captureShot(tester, 'phone-cards$name');
      expect(tester.takeException(), isNull);
    });
  }
}
