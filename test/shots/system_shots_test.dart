// The app icon page and the widgets page.
import 'package:cyclecare/core/services/security_service.dart';
import 'package:cyclecare/features/settings/application/app_lock_controller.dart';
import 'package:cyclecare/features/system/data/system_bridge.dart';
import 'package:flutter_test/flutter_test.dart';

import 'shot_harness.dart';

class _Phone extends SystemBridge {
  const _Phone();

  @override
  Future<bool> canPin() async => true;

  @override
  Future<bool> canOfferTile() async => true;
}

void main() {
  final phone = [
    systemBridgeProvider.overrideWithValue(const _Phone()),
    lockStatusProvider.overrideWith(
      (_) async => const LockStatus(
        enabled: false,
        type: LockType.pin,
        biometricAvailable: false,
      ),
    ),
  ];
  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';
    for (final (route, height) in [('discreet', 1500.0), ('widgets', 2350.0)]) {
      testShot('system $route $mode', (tester) async {
        await pumpShotApp(
          tester,
          route: '/$route',
          dark: dark,
          height: height,
          overrides: phone,
        );
        await captureShot(tester, 'sys-$route-$mode');
        expect(tester.takeException(), isNull);
      });
      if (!dark) {
        testShot('system $route 320 large', (tester) async {
          await pumpShotApp(
            tester,
            route: '/$route',
            width: 320,
            height: height * 1.6,
            textScale: 2,
            overrides: phone,
          );
          await captureShot(tester, 'sys-$route-320-large');
          expect(tester.takeException(), isNull);
        });
      }
    }
  }
}
