import 'package:cyclecare/core/services/secret_hasher.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

/// Checks PINs without the slow hash, which needs a real isolate.
class FastHasher extends PinHasher {
  const FastHasher();

  @override
  Future<String> hash(String pin) async => 'fast:$pin';

  @override
  Future<bool> verify(String pin, String stored) async =>
      stored == 'fast:$pin';
}

class FakeAuth implements LocalAuthentication {
  bool enrolled = true;
  bool deviceLock = true;
  bool answer = true;
  bool throws = false;
  final List<bool> biometricOnly = [];

  @override
  Future<bool> authenticate({
    required String localizedReason,
    Iterable<Object> authMessages = const [],
    AuthenticationOptions options = const AuthenticationOptions(),
  }) async {
    biometricOnly.add(options.biometricOnly);
    if (throws) throw PlatformException(code: 'no_fragment_activity');
    return answer;
  }

  @override
  Future<bool> get canCheckBiometrics async => true;

  @override
  Future<List<BiometricType>> getAvailableBiometrics() async =>
      enrolled ? const [BiometricType.strong] : const [];

  @override
  Future<bool> isDeviceSupported() async => deviceLock;

  @override
  Future<bool> stopAuthentication() async => true;
}
