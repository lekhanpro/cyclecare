import 'dart:io';

import 'package:cyclecare/core/storage/storage_registry.dart';
import 'package:flutter_test/flutter_test.dart';

/// Literals that look like storage keys and are not.
const _notStorage = {
  // A notification timezone and grouping label built per reminder.
  r'cyclecare.reminder.$id',
  // The website.
  'cyclecare.lekhanhr.online',
  'cyclecare.lekhanhr.online/app',
};

void main() {
  /// Every `cc.` or `cyclecare.` string literal in the app.
  Map<String, String> literals() {
    final found = <String, String>{};
    final pattern = RegExp('''['"]((?:cc|cyclecare)\\.[^'"\\s]*)['"]''');
    for (final file in Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'))) {
      if (file.path.endsWith('storage_registry.dart')) continue;
      for (final match in pattern.allMatches(file.readAsStringSync())) {
        found[match[1]!] = file.path;
      }
    }
    return found;
  }

  test('every storage key in lib is classified', () {
    final missing = {
      for (final MapEntry(:key, :value) in literals().entries)
        if (!storageKeys.containsKey(key) && !_notStorage.contains(key))
          key: value,
    };
    expect(
      missing,
      isEmpty,
      reason: 'Add these to storageRegistry in '
          'lib/core/storage/storage_registry.dart as backup, deviceOnly or '
          'secret.',
    );
  });

  test('the registry lists each key once', () {
    expect(storageKeys, hasLength(storageRegistry.length));
  });

  test('only a secret without records may outlive an erase', () {
    expect(
      [
        for (final entry in storageRegistry)
          if (entry.survivesErase) entry.key,
      ],
      ['cc.partner.erase_later.v1'],
    );
  });

  test('credentials and partner data are never part of a backup', () {
    for (final entry in backupKeys) {
      expect(entry.key, isNot(contains('partner')));
      expect(entry.key, isNot(contains('lock')));
      expect(entry.key, isNot(contains('pin')));
      expect(entry.key, isNot(contains('assistant')));
      expect(entry.key, isNot(contains('store.key')));
    }
  });
}
