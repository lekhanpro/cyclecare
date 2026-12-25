// Privacy, backup, erase, lock and recovery screens.
// Run with --dart-define=SHOTS=true; writes build/shots/security-*.png.
import 'package:cyclecare/core/services/security_service.dart';
import 'package:cyclecare/core/storage/encrypted_preferences_store.dart';
import 'package:cyclecare/features/app/app_lock_screen.dart';
import 'package:cyclecare/features/app/storage_recovery_screen.dart';
import 'package:cyclecare/features/settings/application/app_lock_controller.dart';
import 'package:cyclecare/features/settings/data_backup_screen.dart';
import 'package:cyclecare/features/settings/data_erase_screen.dart';
import 'package:cyclecare/features/settings/data_restore_screen.dart';
import 'package:cyclecare/features/settings/data_settings_screen.dart';
import 'package:cyclecare/features/settings/security_settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_security.dart';
import 'shot_harness.dart';

void main() {
  final screens = <String, Widget>{
    'settings': const SecuritySettingsScreen(),
    'data': const DataSettingsScreen(),
    'backup': const DataBackupScreen(),
    'restore': const DataRestoreScreen(),
    'erase': const DataEraseScreen(),
    'lock': const AppLockScreen(child: SizedBox()),
    'recovery': StorageRecoveryScreen(
      problem: const StoreBlocked(
        StoreProblem.damaged,
        damaged: 1,
        readable: 24,
      ),
      onOpened: (_) {},
    ),
  };
  for (final MapEntry(key: name, value: screen) in screens.entries) {
    for (final dark in [false, true]) {
      testShot('security $name ${dark ? 'dark' : 'light'}', (tester) async {
        FlutterSecureStorage.setMockInitialValues({'cyclecare.pin': 'fast:2580'});
        final security = SecurityService(
          localAuth: FakeAuth()..answer = false,
          hasher: const FastHasher(),
        );
        await pumpShotScreen(
          tester,
          screen,
          dark: dark,
          height: 900,
          prefs: {
            ...ShotSeed.typical(),
            'cyclecare.lock_enabled': true,
            'cyclecare.lock_type': 'biometric',
          },
          overrides: [securityServiceProvider.overrideWithValue(security)],
        );
        await captureShot(tester, 'security-$name-${dark ? 'dark' : 'light'}');
        expect(tester.takeException(), isNull);
      });
    }
  }
}
