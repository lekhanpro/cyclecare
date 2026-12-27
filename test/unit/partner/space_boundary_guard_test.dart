import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Keeps the screens of the space on their side of the line: they are handed a
/// `SpaceView`, and what the other person wrote is not theirs to look at before
/// that lets them.
void main() {
  final files = Directory('lib/features/partner/space')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .toList();

  test('the screens never reach past SpaceView', () {
    expect(files, isNotEmpty);
    for (final file in files) {
      final code = file.readAsStringSync();
      for (final inside in [
        'SpaceState',
        'SpaceHalf',
        'partnerSpacesProvider',
        'PartnerSpaceStore',
        'partnerRepositoryProvider',
        'theirsAsReceived',
      ]) {
        expect(code, isNot(contains(inside)), reason: file.path);
      }
    }
  });

  test('and say nothing about silence or time', () {
    final text = RegExp(r"'([^']*)'");
    for (final file in files) {
      for (final line in file.readAsLinesSync()) {
        if (line.trimLeft().startsWith('//')) continue;
        for (final m in text.allMatches(line)) {
          expect(
            m.group(1)!.toLowerCase(),
            isNot(
              matches(
                r'waiting|has answered|not answered|last seen|seen by|ago\b|'
                r'streak|remind(?!er is set)|nudge|HH:mm',
              ),
            ),
            reason: file.path,
          );
        }
      }
    }
  });
}
