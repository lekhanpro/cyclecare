import 'dart:io';

import 'package:cyclecare/core/storage/device_secrets.dart';
import 'package:flutter_test/flutter_test.dart';

/// These settings decide whether an update keeps people's records.
void main() {
  test('stored secrets are neither converted nor deleted', () {
    final options = deviceSecrets.aOptions.toMap();
    expect(options['resetOnError'], 'false');
    expect(options['migrateOnAlgorithmChange'], 'false');
    // What every version up to 3.3 wrote.
    expect(options['keyCipherAlgorithm'], 'RSA_ECB_PKCS1Padding');
    expect(options['storageCipherAlgorithm'], 'AES_CBC_PKCS7Padding');
  });

  test('nothing else in the app opens secure storage with other options', () {
    final others = [
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File &&
            file.path.endsWith('.dart') &&
            !file.path.endsWith('device_secrets.dart') &&
            file.readAsStringSync().contains(RegExp(r'FlutterSecureStorage\(')))
          file.path,
    ];
    expect(others, isEmpty);
  });

  test('the package stays on version 10, the last that reads our format', () {
    final lock = File('pubspec.lock').readAsStringSync();
    final version = RegExp(
      r'^  flutter_secure_storage:\n(?:    .*\n|      .*\n)*?    version: "(\d+)\.',
      multiLine: true,
    ).firstMatch(lock)?.group(1);
    expect(
      version,
      '10',
      reason: 'Version 11 cannot read what app versions up to 3.3 wrote.',
    );
  });
}
