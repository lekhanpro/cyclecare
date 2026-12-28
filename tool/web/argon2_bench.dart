// How long Argon2id takes in a browser. dart compile js -O4, then run it.
import 'dart:convert';

import 'package:cryptography/dart.dart';
import 'package:cyclecare/core/services/argon2_web.dart';

Future<void> main() async {
  final salt = List<int>.generate(16, (i) => i);
  for (final (memory, passes) in [(19 * 1024, 2), (64 * 1024, 2), (64 * 1024, 3)]) {
    final watch = Stopwatch()..start();
    final key = await argon2idSingleLane('482915', salt, memory: memory, iterations: passes);
    print('ours $memory KiB, $passes passes: ${watch.elapsedMilliseconds} ms ${base64.encode(key)}');
  }
  if (const bool.fromEnvironment('package')) {
    final watch = Stopwatch()..start();
    final key = await DartArgon2id(memory: 19 * 1024, iterations: 2, parallelism: 1, hashLength: 32)
        .deriveKeyFromPassword(password: '482915', nonce: salt);
    print('package 19456 KiB, 2 passes: ${watch.elapsedMilliseconds} ms ${base64.encode(await key.extractBytes())}');
  }
}
