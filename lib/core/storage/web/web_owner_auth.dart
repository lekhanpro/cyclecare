import 'package:local_auth/local_auth.dart';

import 'web_vault.dart';

/// The phone's face or fingerprint check, done in a browser with the passkey
/// that also unlocks the records. There is none until a passkey was added.
class WebOwnerAuth implements LocalAuthentication {
  const WebOwnerAuth(this._vault);

  final WebVault _vault;

  @override
  Future<bool> get canCheckBiometrics async => _vault.hasPasskey;

  @override
  Future<List<BiometricType>> getAvailableBiometrics() async =>
      _vault.hasPasskey ? const [BiometricType.strong] : const [];

  /// A browser cannot ask for the screen lock of the device. The passphrase
  /// does that job, see `SecurityService.confirmDeviceOwner`.
  @override
  Future<bool> isDeviceSupported() async => false;

  @override
  Future<bool> authenticate({
    required String localizedReason,
    Iterable<Object> authMessages = const [],
    bool biometricOnly = false,
    bool sensitiveTransaction = true,
    bool persistAcrossBackgrounding = false,
  }) => _vault.confirmWithPasskey();

  @override
  Future<bool> stopAuthentication() async => false;
}
