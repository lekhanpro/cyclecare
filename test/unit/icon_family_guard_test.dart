// The app speaks one icon family: AppIcons (Lucide plus a few CycleCare
// drawings on the same grid, compiled into CycleCareIcons). Material's
// Icons.* and emoji are refused in production code — both look different from
// the family, and emoji also render differently per platform and are read out
// by their Unicode names.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

final _materialIcon = RegExp(r'(?<![A-Za-z_.])Icons\.[a-z_0-9]+');
final _emoji = RegExp(
  '[\u{1F300}-\u{1FAFF}\u{1F000}-\u{1F2FF}\u{2600}-\u{27BF}\u{2B50}\u{2B55}\u{FE0F}]',
  unicode: true,
);

Iterable<(String, int, String)> _hits(RegExp pattern) sync* {
  for (final entity in Directory('lib').listSync(recursive: true)) {
    if (entity is! File || !entity.path.endsWith('.dart')) continue;
    final lines = entity.readAsLinesSync();
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i].trimLeft();
      if (line.startsWith('//')) continue;
      if (pattern.hasMatch(line)) yield (entity.path, i + 1, line);
    }
  }
}

void main() {
  test('production code uses AppIcons, never Material Icons.*', () {
    final hits = _hits(_materialIcon).map((h) => '${h.$1}:${h.$2}  ${h.$3}');
    expect(hits, isEmpty);
  });

  test('production code renders no emoji', () {
    final hits = _hits(_emoji).map((h) => '${h.$1}:${h.$2}  ${h.$3}');
    expect(hits, isEmpty);
  });
}
