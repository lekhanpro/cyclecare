import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Nothing is folded (DESIGN.md): every choice is in sight, and what is long is
/// a page of its own. These widgets hide things behind a tap, so none is used.
///
/// A search cannot see a fold somebody builds by hand. In review, look for a
/// down arrow on a heading, an `AnimatedSize` around content, "More" and "Show
/// all" links that unfold in place.
void main() {
  final folds = RegExp(
    r'\b(ExpansionTile|ExpansionPanel(List)?|DropdownButton|DropdownMenu|'
    r'PopupMenuButton|MenuAnchor)\w*\b',
  );

  final users = {
    for (final file in Directory('lib').listSync(recursive: true))
      if (file is File &&
          file.path.endsWith('.dart') &&
          file
              .readAsLinesSync()
              .where((line) => !line.trimLeft().startsWith('//'))
              .any(folds.hasMatch))
        file.path.replaceAll(r'\', '/'),
  };

  test('nothing in the app folds or drops down', () {
    expect(users, isEmpty);
  });
}
