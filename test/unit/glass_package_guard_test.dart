import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('only the refractive pane imports the lens package', () {
    final importers = [
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File &&
            file.path.endsWith('.dart') &&
            file.readAsStringSync().contains('package:liquid_glass_widgets'))
          file.uri.pathSegments.last,
    ];
    expect(importers, ['refractive_pane.dart']);
  });

  test('the lens package is pinned to one version', () {
    expect(
      File('pubspec.yaml').readAsStringSync(),
      matches(RegExp(r'liquid_glass_widgets: \d+\.\d+\.\d+\n')),
    );
  });
}
