import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/security_service.dart';
import '../../../core/storage/web/web_owner_auth.dart';
import '../../../core/storage/web/web_records.dart';

// ─────────────────────────────────────────────────────────────────────────────
// App lock status
//
// `SecurityService` answers several separate async questions. Settings, the
// widgets and the window's screenshot flag need them together, so they are
// resolved here once. Invalidate after every change to the lock.
// ─────────────────────────────────────────────────────────────────────────────

final Provider<SecurityService> securityServiceProvider =
    Provider<SecurityService>((ref) {
  final web = WebRecords.instance;
  return SecurityService(
    localAuth: web == null ? null : WebOwnerAuth(web.vault),
  );
});

@immutable
class LockStatus {
  const LockStatus({
    required this.enabled,
    required this.type,
    required this.biometricAvailable,
    this.gracePeriod = Duration.zero,
    this.deviceResetAvailable = false,
    this.allowsDeviceReset = true,
  });

  final bool enabled;
  final LockType type;

  /// False on devices with no enrolled biometrics, and on platforms where the
  /// plugin is unavailable. The toggle is disabled rather than hidden so the
  /// capability is discoverable once it exists.
  final bool biometricAvailable;

  /// How long the app may stay away before it locks.
  final Duration gracePeriod;

  /// The phone has a screen lock of its own that can confirm its owner.
  final bool deviceResetAvailable;

  /// The person lets that screen lock replace a forgotten PIN.
  final bool allowsDeviceReset;

  bool get usesBiometric => enabled && type == LockType.biometric;

  /// Short value for the settings row.
  String get badge {
    if (!enabled) return 'Off';
    return type == LockType.biometric ? 'Biometric' : 'PIN';
  }

  String get summary {
    if (!enabled) {
      return 'Anyone holding your phone can open CycleCare';
    }
    return type == LockType.biometric
        ? 'Face or fingerprint, with your PIN as backup'
        : 'A PIN is needed to open the app';
  }
}

final FutureProvider<LockStatus> lockStatusProvider =
    FutureProvider<LockStatus>((ref) async {
  final security = ref.watch(securityServiceProvider);

  // A device without a sensor throws rather than returning false, and that
  // must never take the whole settings screen down with it.
  Future<bool> supported(Future<bool> question) async {
    try {
      return await question;
    } catch (_) {
      return false;
    }
  }

  return LockStatus(
    enabled: await security.isLockEnabled,
    type: await security.lockType,
    biometricAvailable: await supported(security.canUseBiometric),
    gracePeriod: await security.gracePeriod,
    deviceResetAvailable: await supported(security.canUseDeviceCredential),
    allowsDeviceReset: await security.allowsDeviceReset,
  );
});
