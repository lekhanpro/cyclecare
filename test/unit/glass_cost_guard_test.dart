import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'only GlassBackdrop, the moving lens and the alert read what is behind',
    () {
      // A stray BackdropFilter costs several passes over the whole screen at
      // every frame. Glass goes through GlassSurface or GlassBlur.
      final readers = [
        for (final file in Directory('lib').listSync(recursive: true))
          if (file is File &&
              file.path.endsWith('.dart') &&
              RegExp(
                r'BackdropFilter(\.grouped)?\(',
              ).hasMatch(file.readAsStringSync()))
            file.uri.pathSegments.last,
      ]..sort();
      // The lens reads only while a finger has it out of the bar.
      expect(readers, [
        'app_feedback.dart',
        'liquid_lens.dart',
        'refractive_pane.dart',
      ]);
    },
  );

  test('nothing in the app asks for a mask or a colour filter layer', () {
    final costly = RegExp(
      r'\b(ShaderMask|ColorFiltered|ImageFiltered)\(|'
      r'antiAliasWithSaveLayer|\.saveLayer\(',
    );
    final users = [
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File &&
            file.path.endsWith('.dart') &&
            costly.hasMatch(file.readAsStringSync()))
          file.uri.pathSegments.last,
    ]..sort();
    // Two pictures of the partner pages, and neither under a list that scrolls: the
    // lantern's reflection in the lake, and the companion taking the room's light.
    // Nothing is drawn once those scenes sleep.
    expect(users, ['evening_lake.dart', 'room_sill.dart']);
  });
}
