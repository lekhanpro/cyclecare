// Writes the fictional screenshot dataset (ShotSeed.typical) to
// build/shots/device-seed.json so tool/dev can seed a debug build on an
// emulator for on-device glass/shader verification. Skipped unless SHOTS=true.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'shot_harness.dart';

void main() {
  test('export device seed', () {
    final seed = ShotSeed.typical();
    final typed = {
      for (final e in seed.entries)
        e.key: {
          'type': switch (e.value) {
            bool() => 'bool',
            int() => 'int',
            double() => 'double',
            List() => 'list',
            _ => 'string',
          },
          'value': e.value,
        },
    };
    Directory('build/shots').createSync(recursive: true);
    File('build/shots/device-seed.json').writeAsStringSync(jsonEncode(typed));
  }, skip: !shotsEnabled);
}
