import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../features/system/domain/app_look.dart';
import '../storage/device_secrets.dart';
import 'secret_hasher.dart';

enum LockType { none, pin, biometric }

/// The answer to a PIN.
sealed class PinCheck {
  const PinCheck();
}

final class PinAccepted extends PinCheck {
  const PinAccepted();
}

/// Not the PIN. [wait] is set when the next try is held back.
final class PinRejected extends PinCheck {
  const PinRejected([this.wait]);

  final Duration? wait;
}

/// Not checked: earlier failures still hold the lock.
final class PinHeld extends PinCheck {
  const PinHeld(this.remaining);

  final Duration remaining;
}

/// The app lock: one PIN, optional biometrics on top of it, and what happens
/// after wrong tries. Nothing here changes or removes the PIN without first
/// checking the current one or the phone's own screen lock.
class SecurityService {
  SecurityService({
    FlutterSecureStorage? secureStorage,
    LocalAuthentication? localAuth,
    PinHasher hasher = const PinHasher(),
    DateTime Function() clock = DateTime.now,
  })  : _secureStorage = secureStorage ?? deviceSecrets,
        _localAuth = localAuth ?? LocalAuthentication(),
        _hasher = hasher,
        _clock = clock;

  final FlutterSecureStorage _secureStorage;
  final LocalAuthentication _localAuth;
  final PinHasher _hasher;
  final DateTime Function() _clock;

  static const _pinKey = 'cyclecare.pin';
  static const _attemptsKey = 'cc.lock.attempts.v1';
  static const _lockTypeKey = 'cyclecare.lock_type';
  static const _lockEnabledKey = 'cyclecare.lock_enabled';
  static const _graceKey = 'cc.lock.grace_seconds';
  static const _deviceResetKey = 'cc.lock.device_reset';

  static const int minPinLength = 4;
  static const int maxPinLength = 6;

  /// Offered choices for "Lock after".
  static const List<Duration> graceChoices = [
    Duration.zero,
    Duration(minutes: 1),
    Duration(minutes: 5),
  ];

  /// Wrong tries before the first wait.
  static const int freeAttempts = 4;

  static const List<Duration> _delays = [
    Duration(seconds: 30),
    Duration(minutes: 1),
    Duration(minutes: 5),
    Duration(minutes: 15),
    Duration(hours: 1),
  ];

  DateTime? _deviceOwnerConfirmedAt;

  static bool isValidPin(String pin) =>
      RegExp('^\\d{$minPinLength,$maxPinLength}\$').hasMatch(pin);

  // ── State ─────────────────────────────────────────────────────────────────

  Future<bool> get isLockEnabled async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getBool(_lockEnabledKey);
    if (stored != null) return stored;
    // The setting is missing: a first run, or it was lost with a damaged
    // file. A PIN that still exists means the person had locked the app.
    try {
      return await _secureStorage.read(key: _pinKey) != null;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  Future<LockType> get lockType async {
    final prefs = await SharedPreferences.getInstance();
    final value = prefs.getString(_lockTypeKey);
    return LockType.values.firstWhere(
      (e) => e.name == value,
      orElse: () => LockType.none,
    );
  }

  /// Whether a face or fingerprint is enrolled, not only whether the phone
  /// has a sensor.
  Future<bool> get canUseBiometric async =>
      await _localAuth.canCheckBiometrics &&
      (await _localAuth.getAvailableBiometrics()).isNotEmpty;

  /// Whether the phone itself has a screen lock that can confirm its owner.
  Future<bool> get canUseDeviceCredential => _localAuth.isDeviceSupported();

  Future<Duration> get gracePeriod async {
    final prefs = await SharedPreferences.getInstance();
    final stored = Duration(seconds: prefs.getInt(_graceKey) ?? 0);
    return graceChoices.contains(stored) ? stored : Duration.zero;
  }

  Future<void> setGracePeriod(Duration value) async {
    final prefs = await SharedPreferences.getInstance();
    await _require(prefs.setInt(_graceKey, value.inSeconds));
  }

  /// Whether a forgotten PIN may be replaced after the phone's own screen
  /// lock. Someone who shares their phone code can switch this off.
  Future<bool> get allowsDeviceReset async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_deviceResetKey) ?? true;
  }

  Future<void> setAllowsDeviceReset(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await _require(prefs.setBool(_deviceResetKey, value));
  }

  // ── PIN ───────────────────────────────────────────────────────────────────

  /// Turns the lock on. Refused while a lock is on; use [changePin].
  Future<void> setPin(String pin) async {
    if (await isLockEnabled) {
      throw StateError('The current PIN is needed to change it.');
    }
    await _storePin(pin);
    final prefs = await SharedPreferences.getInstance();
    await _require(prefs.setString(_lockTypeKey, LockType.pin.name));
    await _require(prefs.setBool(_lockEnabledKey, true));
  }

  /// Checks [pin], counting failures across restarts.
  ///
  /// The try is counted before it is checked, so closing the app in between
  /// does not give a free one.
  Future<PinCheck> checkPin(String pin) async {
    final held = await holdRemaining();
    if (held != null) return PinHeld(held);

    final stored = await _secureStorage.read(key: _pinKey);
    if (stored == null) return const PinRejected();
    final failures = (await _readAttempts()).count + 1;
    await _writeAttempts(failures);

    if (!await _hasher.verify(pin, stored)) {
      return PinRejected(_delayAfter(failures));
    }
    await _secureStorage.delete(key: _attemptsKey);
    if (_hasher.needsRehash(stored)) {
      try {
        await _storePin(pin);
      } catch (_) {
        // The old hash still works. The next unlock tries again.
      }
    }
    return const PinAccepted();
  }

  /// How long until the next try is allowed, or null when it is now.
  Future<Duration?> holdRemaining() async {
    final attempts = await _readAttempts();
    final delay = _delayAfter(attempts.count);
    final last = attempts.last;
    if (delay == null || last == null) return null;
    final now = _clock();
    if (now.isBefore(last)) {
      // The clock was set back. Start this wait again from now: keeping the
      // old time could hold the owner out for as long as the clock is off.
      await _writeAttempts(attempts.count);
      return delay;
    }
    final remaining = delay - now.difference(last);
    return remaining > Duration.zero ? remaining : null;
  }

  Future<PinCheck> changePin({
    required String current,
    required String next,
  }) async {
    final check = await checkPin(current);
    if (check is PinAccepted) await _storePin(next);
    return check;
  }

  Future<PinCheck> turnOffLock(String current) async {
    final check = await checkPin(current);
    if (check is PinAccepted) await _removeLock();
    return check;
  }

  static Duration? _delayAfter(int failures) {
    if (failures <= freeAttempts) return null;
    final step = failures - freeAttempts - 1;
    return _delays[step < _delays.length ? step : _delays.length - 1];
  }

  Future<void> _storePin(String pin) async {
    if (!isValidPin(pin)) {
      throw ArgumentError('A PIN has $minPinLength to $maxPinLength digits.');
    }
    final hash = await _hasher.hash(pin);
    await _secureStorage.write(key: _pinKey, value: hash);
    // A PIN that was not kept would lock its owner out.
    if (await _secureStorage.read(key: _pinKey) != hash) {
      throw StateError('The PIN could not be saved on this phone.');
    }
  }

  Future<void> _removeLock() async {
    final prefs = await SharedPreferences.getInstance();
    await _require(prefs.setBool(_lockEnabledKey, false));
    await _require(prefs.setString(_lockTypeKey, LockType.none.name));
    await clearPin();
  }

  /// Deletes the PIN and its failure count, for a phone without records.
  Future<void> clearPin() async {
    await _secureStorage.delete(key: _pinKey);
    await _secureStorage.delete(key: _attemptsKey);
  }

  Future<({int count, DateTime? last})> _readAttempts() async {
    final raw = await _secureStorage.read(key: _attemptsKey);
    if (raw == null) return (count: 0, last: null);
    try {
      final json = jsonDecode(raw) as Map<String, Object?>;
      return (
        count: json['count']! as int,
        last: DateTime.fromMillisecondsSinceEpoch(json['last']! as int),
      );
    } catch (_) {
      return (count: 0, last: null);
    }
  }

  Future<void> _writeAttempts(int count) => _secureStorage.write(
        key: _attemptsKey,
        value: jsonEncode({
          'count': count,
          'last': _clock().millisecondsSinceEpoch,
        }),
      );

  // ── Biometrics and the phone's own lock ───────────────────────────────────

  Future<bool> authenticateWithBiometric() => _authenticate(
        reason: 'Unlock ${CurrentLook.value.appName}',
        biometricOnly: true,
      );

  /// Biometrics on top of an existing PIN.
  Future<void> setBiometric(bool enabled) async {
    if (!await isLockEnabled) {
      throw StateError('Biometric unlock needs a PIN first.');
    }
    final prefs = await SharedPreferences.getInstance();
    await _require(
      prefs.setString(
        _lockTypeKey,
        (enabled ? LockType.biometric : LockType.pin).name,
      ),
    );
  }

  /// Asks the phone to confirm its owner, so a forgotten PIN can be replaced
  /// with [resetPin] straight after.
  ///
  /// [proof] asks something stronger instead: in a browser, the passphrase
  /// the records are encrypted with.
  Future<bool> confirmDeviceOwner({Future<bool> Function()? proof}) async {
    if (proof == null && !await allowsDeviceReset) return false;
    final confirmed = proof != null
        ? await proof()
        : await _authenticate(
            reason:
                'Confirm it is you to set a new ${CurrentLook.value.appName} '
                'PIN',
            biometricOnly: false,
          );
    _deviceOwnerConfirmedAt = confirmed ? _clock() : null;
    return confirmed;
  }

  /// Replaces the PIN within five minutes of [confirmDeviceOwner].
  Future<void> resetPin(String next) async {
    final confirmedAt = _deviceOwnerConfirmedAt;
    if (confirmedAt == null ||
        _clock().difference(confirmedAt).abs() > const Duration(minutes: 5)) {
      throw StateError('Confirm the screen lock of this phone first.');
    }
    await _storePin(next);
    await _secureStorage.delete(key: _attemptsKey);
    _deviceOwnerConfirmedAt = null;
  }

  Future<bool> _authenticate({
    required String reason,
    required bool biometricOnly,
  }) async {
    try {
      return await _localAuth.authenticate(
        localizedReason: reason,
        biometricOnly: biometricOnly,
        persistAcrossBackgrounding: true,
      );
    } on LocalAuthException {
      // Cancelled, timed out, locked out or not set up: not confirmed.
      return false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  Future<void> _require(Future<bool> write) async {
    if (!await write) {
      throw StateError('CycleCare could not save this setting.');
    }
  }
}
