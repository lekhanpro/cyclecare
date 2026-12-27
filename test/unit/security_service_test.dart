import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:cyclecare/core/services/secret_hasher.dart';
import 'package:cyclecare/core/services/security_service.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_security.dart';

const _storage = FlutterSecureStorage();
const _cheap = PinHasher(cost: Argon2Cost(memory: 64, iterations: 1));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late DateTime now;
  late FakeAuth auth;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    now = DateTime(2026, 12, 26, 12);
    auth = FakeAuth();
  });

  /// A new instance each time is what a restart looks like.
  SecurityService service({PinHasher hasher = const FastHasher()}) =>
      SecurityService(
        secureStorage: _storage,
        localAuth: auth,
        hasher: hasher,
        clock: () => now,
      );

  group('hash', () {
    test('is salted and slow, and only the right PIN matches', () async {
      final one = await _cheap.hash('2580');
      final two = await _cheap.hash('2580');
      expect(one, startsWith(r'$argon2id$v=19$m=64,t=1,p=1$'));
      expect(one, isNot(two));
      expect(await _cheap.verify('2580', one), isTrue);
      expect(await _cheap.verify('2581', one), isFalse);
      expect(await _cheap.verify('2580', 'nonsense'), isFalse);
    });

    test('the standard cost is the OWASP minimum', () {
      expect(Argon2Cost.standard.memory, 19456);
      expect(Argon2Cost.standard.iterations, 2);
    });

    test('the old unsalted hash is replaced at the next unlock', () async {
      SharedPreferences.setMockInitialValues({
        'cyclecare.lock_enabled': true,
        'cyclecare.lock_type': 'pin',
      });
      FlutterSecureStorage.setMockInitialValues({
        'cyclecare.pin': sha256.convert(utf8.encode('1234')).toString(),
      });
      final security = service(hasher: _cheap);
      expect(await security.checkPin('9999'), isA<PinRejected>());
      expect(await _storage.read(key: 'cyclecare.pin'), hasLength(64));
      expect(await security.checkPin('1234'), isA<PinAccepted>());
      expect(
        await _storage.read(key: 'cyclecare.pin'),
        startsWith(r'$argon2id$'),
      );
      expect(await service(hasher: _cheap).checkPin('1234'),
          isA<PinAccepted>());
    });
  });

  group('wrong tries', () {
    test('wait longer each time, and a restart does not help', () async {
      await service().setPin('2580');
      for (var i = 0; i < SecurityService.freeAttempts; i++) {
        final check = await service().checkPin('0000');
        expect((check as PinRejected).wait, isNull);
      }
      const waits = [
        Duration(seconds: 30),
        Duration(minutes: 1),
        Duration(minutes: 5),
        Duration(minutes: 15),
        Duration(hours: 1),
        Duration(hours: 1),
      ];
      for (final wait in waits) {
        final check = await service().checkPin('0000');
        expect((check as PinRejected).wait, wait);

        // Even the right PIN is not looked at while waiting.
        final held = await service().checkPin('2580');
        expect((held as PinHeld).remaining, wait);
        now = now.add(wait);
      }
      expect(await service().checkPin('2580'), isA<PinAccepted>());
      expect(await service().holdRemaining(), isNull);
      final check = await service().checkPin('0000');
      expect((check as PinRejected).wait, isNull, reason: 'the count is reset');
    });

    test('setting the clock back does not end or stretch the wait', () async {
      await service().setPin('2580');
      for (var i = 0; i <= SecurityService.freeAttempts; i++) {
        await service().checkPin('0000');
      }
      now = now.subtract(const Duration(days: 3));
      expect(await service().holdRemaining(), const Duration(seconds: 30));
      now = now.add(const Duration(seconds: 30));
      expect(await service().checkPin('2580'), isA<PinAccepted>());
    });

    test('changing the PIN counts wrong tries too', () async {
      await service().setPin('2580');
      for (var i = 0; i <= SecurityService.freeAttempts; i++) {
        await service().changePin(current: '0000', next: '1357');
      }
      expect(await service().turnOffLock('2580'), isA<PinHeld>());
    });
  });

  group('changing the lock', () {
    test('needs the current PIN', () async {
      final security = service();
      await security.setPin('2580');
      expect(() => security.setPin('1111'), throwsStateError);
      expect(
        await security.changePin(current: '1111', next: '1357'),
        isA<PinRejected>(),
      );
      expect(await security.checkPin('2580'), isA<PinAccepted>());
      expect(
        await security.changePin(current: '2580', next: '1357'),
        isA<PinAccepted>(),
      );
      expect(await security.checkPin('1357'), isA<PinAccepted>());

      expect(await security.turnOffLock('2580'), isA<PinRejected>());
      expect(await security.isLockEnabled, isTrue);
      expect(await security.turnOffLock('1357'), isA<PinAccepted>());
      expect(await security.isLockEnabled, isFalse);
      expect(await _storage.read(key: 'cyclecare.pin'), isNull);
    });

    test('a new PIN keeps biometric unlock on', () async {
      final security = service();
      await security.setPin('2580');
      await security.setBiometric(true);
      await security.changePin(current: '2580', next: '1357');
      expect(await security.lockType, LockType.biometric);
    });

    test('biometrics need a PIN and an enrolled finger or face', () async {
      final security = service();
      expect(() => security.setBiometric(true), throwsStateError);
      expect(await security.canUseBiometric, isTrue);
      auth.enrolled = false;
      expect(await security.canUseBiometric, isFalse);
      auth.throws = true;
      expect(await security.authenticateWithBiometric(), isFalse);
      auth.throws = false;
      for (final code in LocalAuthExceptionCode.values) {
        auth.fails = code;
        expect(await security.authenticateWithBiometric(), isFalse);
      }
    });

    test('refuses a PIN that is too short, too long or not digits', () async {
      for (final pin in ['123', '1234567', '12a4', '']) {
        await expectLater(service().setPin(pin), throwsArgumentError);
      }
      expect(await service().isLockEnabled, isFalse);
    });
  });

  group('forgotten PIN', () {
    test('the phone\'s own lock allows one new PIN', () async {
      final security = service();
      await security.setPin('2580');
      await expectLater(security.resetPin('1357'), throwsStateError);
      expect(await security.confirmDeviceOwner(), isTrue);
      expect(auth.biometricOnly.last, isFalse);
      await security.resetPin('1357');
      expect(await security.checkPin('1357'), isA<PinAccepted>());
      await expectLater(security.resetPin('2468'), throwsStateError);
    });

    test('a refused or old confirmation does not', () async {
      final security = service();
      await security.setPin('2580');
      auth.answer = false;
      expect(await security.confirmDeviceOwner(), isFalse);
      await expectLater(security.resetPin('1357'), throwsStateError);
      auth.answer = true;
      await security.confirmDeviceOwner();
      now = now.add(const Duration(minutes: 6));
      await expectLater(security.resetPin('1357'), throwsStateError);
    });

    test('can be switched off', () async {
      final security = service();
      await security.setPin('2580');
      await security.setAllowsDeviceReset(false);
      expect(await security.confirmDeviceOwner(), isFalse);
      expect(auth.biometricOnly, isEmpty);
    });
  });

  test('a lost lock setting with a PIN still there means locked', () async {
    await service().setPin('2580');
    SharedPreferences.setMockInitialValues({});
    expect(await service().isLockEnabled, isTrue);
  });

  test('the grace period is one of the offered choices', () async {
    expect(await service().gracePeriod, Duration.zero);
    await service().setGracePeriod(const Duration(minutes: 5));
    expect(await service().gracePeriod, const Duration(minutes: 5));
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('cc.lock.grace_seconds', 86400);
    expect(await service().gracePeriod, Duration.zero);
  });
}
