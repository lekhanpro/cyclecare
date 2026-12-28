import 'dart:convert';

import 'package:crypto/crypto.dart' as crypto;
import 'package:cryptography/dart.dart';

import '../storage/apart.dart';
import '../storage/store_cipher.dart';

/// Argon2id cost. Memory is in KiB.
class Argon2Cost {
  const Argon2Cost({
    required this.memory,
    required this.iterations,
    this.parallelism = 1,
  });

  /// OWASP's minimum for Argon2id (19 MiB, 2 passes, 1 lane):
  /// https://cheatsheetseries.owasp.org/cheatsheets/Password_Storage_Cheat_Sheet.html
  static const Argon2Cost standard =
      Argon2Cost(memory: 19 * 1024, iterations: 2);

  final int memory;
  final int iterations;
  final int parallelism;

  /// Limits for numbers read from a file, so a crafted backup cannot ask the
  /// phone for gigabytes of memory.
  bool get acceptable =>
      memory >= 8 * parallelism &&
      memory <= 256 * 1024 &&
      iterations >= 1 &&
      iterations <= 10 &&
      parallelism >= 1 &&
      parallelism <= 4;
}

/// Derives a 32-byte key off the UI isolate. In a browser it runs in place and
/// pauses now and then so the screen can be drawn.
Future<List<int>> deriveArgon2id(
  String secret,
  List<int> salt, {
  Argon2Cost cost = Argon2Cost.standard,
}) =>
    runApart(() => _argon2id(secret, salt, cost));

Future<List<int>> _argon2id(
  String secret,
  List<int> salt,
  Argon2Cost cost,
) async {
  final key = await DartArgon2id(
    memory: cost.memory,
    iterations: cost.iterations,
    parallelism: cost.parallelism,
    hashLength: 32,
    // Already on a background isolate.
    maxIsolates: 0,
  ).deriveKeyFromPassword(password: secret, nonce: salt);
  return key.extractBytes();
}

/// Hashes the app lock PIN.
///
/// A PIN has at most a million values, so no hash can protect it once copied.
/// What protects it is that the hash sits behind the platform keystore; the
/// salt and the slow hash make every guess cost real time on top of that.
class PinHasher {
  const PinHasher({this.cost = Argon2Cost.standard});

  final Argon2Cost cost;

  static final RegExp _format =
      RegExp(r'^\$argon2id\$v=19\$m=(\d+),t=(\d+),p=(\d+)\$([^$]+)\$([^$]+)$');
  static final RegExp _legacy = RegExp(r'^[0-9a-f]{64}$');

  Future<String> hash(String pin) async {
    final salt = StoreCipher.randomBytes(16);
    final digest = await deriveArgon2id(pin, salt, cost: cost);
    return '\$argon2id\$v=19'
        '\$m=${cost.memory},t=${cost.iterations},p=${cost.parallelism}'
        '\$${base64.encode(salt)}\$${base64.encode(digest)}';
  }

  Future<bool> verify(String pin, String stored) async {
    if (_legacy.hasMatch(stored)) {
      return _constantTimeEquals(
        utf8.encode(crypto.sha256.convert(utf8.encode(pin)).toString()),
        utf8.encode(stored),
      );
    }
    final match = _format.firstMatch(stored);
    if (match == null) return false;
    final storedCost = Argon2Cost(
      memory: int.parse(match[1]!),
      iterations: int.parse(match[2]!),
      parallelism: int.parse(match[3]!),
    );
    if (!storedCost.acceptable) return false;
    return _constantTimeEquals(
      await deriveArgon2id(pin, base64.decode(match[4]!), cost: storedCost),
      base64.decode(match[5]!),
    );
  }

  /// True for the unsalted SHA-256 that versions up to 2.4 stored.
  bool needsRehash(String stored) => _legacy.hasMatch(stored);

  static bool _constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var difference = 0;
    for (var i = 0; i < a.length; i++) {
      difference |= a[i] ^ b[i];
    }
    return difference == 0;
  }
}
