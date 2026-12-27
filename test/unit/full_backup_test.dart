import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cyclecare/core/services/secret_hasher.dart';
import 'package:cyclecare/core/storage/storage_registry.dart';
import 'package:cyclecare/features/settings/application/full_backup.dart';
import 'package:cyclecare/features/settings/application/full_backup_service.dart';
import 'package:cyclecare/features/tracking/data/cycle_repository.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

const _cost = Argon2Cost(memory: 64, iterations: 1);

String _periods(List<CycleEvent> periods) =>
    jsonEncode([for (final period in periods) period.toJson()]);
String _logs(List<DailyLog> logs) =>
    jsonEncode([for (final log in logs) log.toJson()]);

/// One value for every key a backup covers, plus things it must leave out.
Map<String, Object> _everything() => {
      for (final entry in backupKeys)
        entry.key: switch (entry.merge) {
          MergeRule.textSet => <String>['a', 'b'],
          MergeRule.encodedRowsById => <String>['{"id":"x"}'],
          MergeRule.rowsById => '[{"id":"x"}]',
          MergeRule.nestedRowsById => '{"${entry.rowsField}":[{"id":"x"}]}',
          MergeRule.mapEntries => '{"2026-01-01":true}',
          MergeRule.periods => _periods([
              CycleEvent(id: 'p1', startDate: DateTime(2026, 11, 3)),
            ]),
          MergeRule.days => _logs([
              DailyLog(date: DateTime(2026, 11, 4), notes: 'mine'),
            ]),
          MergeRule.keepMine when entry.key == cyclePreferencesKey =>
            jsonEncode(
              const CyclePreferences(onboardingCompleted: true).toJson(),
            ),
          MergeRule.keepMine when entry.json => '{}',
          MergeRule.keepMine => 'value',
        },
      'cc.partner.remote_cache.v1': 'partner words',
      'cyclecare.partner.saved_codes': <String>['CODE'],
      'cyclecare.lock_enabled': true,
      'cc.unknown.key': 'not classified',
    };

/// Fails or stops at a chosen write.
class _FlakyStore extends InMemorySharedPreferencesStore {
  _FlakyStore(super.data) : super.withData();

  int failAt = -1;
  int writes = 0;
  bool dead = false;

  /// After this write every later one is lost, as when the app is closed.
  int dieAt = -1;

  bool _allowed() {
    final write = writes++;
    if (write == dieAt) dead = true;
    return !dead && write != failAt;
  }

  @override
  Future<bool> setValue(String valueType, String key, Object value) async {
    if (!_allowed()) return false;
    return super.setValue(valueType, key, value);
  }

  @override
  Future<bool> remove(String key) async {
    if (!_allowed()) return false;
    return super.remove(key);
  }
}

void main() {
  final service = FullBackupService(clock: () => DateTime(2026, 12, 26, 9));

  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<Map<String, Object?>> stored() async {
    final prefs = await SharedPreferences.getInstance();
    return {
      for (final entry in backupKeys)
        if (prefs.containsKey(entry.key)) entry.key: prefs.get(entry.key),
    };
  }

  Future<FullBackup> reopen(Uint8List bytes, {String? passphrase}) async {
    final opening = await BackupFile.open(bytes, passphrase: passphrase);
    return (opening as BackupOpened).backup;
  }

  group('file', () {
    test('brings back every store on an empty phone', () async {
      SharedPreferences.setMockInitialValues(_everything());
      final before = await stored();
      expect(before, hasLength(backupKeys.length));
      final bytes = await BackupFile.encode(await service.create());

      SharedPreferences.setMockInitialValues({});
      await service.restore(await reopen(bytes), RestoreMode.replace);
      final after = await stored();
      expect(after.keys, before.keys);
      for (final key in before.keys) {
        if (key == periodsKey ||
            key == dailyLogsKey ||
            key == cyclePreferencesKey) {
          expect(jsonDecode(after[key]! as String),
              jsonDecode(before[key]! as String));
        } else {
          expect(after[key], before[key], reason: key);
        }
      }
    });

    test('never holds partner data, lock settings or unlisted keys', () async {
      SharedPreferences.setMockInitialValues(_everything());
      final text = utf8.decode(await BackupFile.encode(await service.create()));
      for (final word in ['partner', 'CODE', 'lock_enabled', 'unknown']) {
        expect(text, isNot(contains(word)));
      }
    });

    test('ignores keys someone added to the file', () async {
      final json = {
        'format': 'cyclecare-backup',
        'version': 2,
        'encrypted': false,
        'stores': {
          'cyclecare.lock_enabled': {'type': 'Bool', 'value': true},
          'cc.partner.server.v1': {'type': 'String', 'value': 'evil'},
          'cc.haptics': {'type': 'Bool', 'value': false},
        },
      };
      final backup = await reopen(utf8.encode(jsonEncode(json)));
      expect(backup.stores.keys, ['cc.haptics']);
    });

    test('a passphrase hides everything and only the right one opens it',
        () async {
      SharedPreferences.setMockInitialValues(_everything());
      final bytes = await BackupFile.encode(
        await service.create(),
        passphrase: 'correct horse',
        cost: _cost,
      );
      final text = utf8.decode(bytes);
      expect(text, isNot(contains('mine')));
      expect(text, isNot(contains('stores')));
      expect(text, isNot(contains('2026')));

      expect(await BackupFile.open(bytes), isA<BackupLocked>());
      final wrong = await BackupFile.open(bytes, passphrase: 'correct hose');
      expect((wrong as BackupLocked).wrong, isTrue);
      final backup = await reopen(bytes, passphrase: 'correct horse');
      expect(backup.stores, hasLength(backupKeys.length));
      expect(backup.exportedAt, DateTime(2026, 12, 26, 9));
    });

    test('changed cost numbers and changed bytes are refused', () async {
      final bytes = await BackupFile.encode(
        await service.create(),
        passphrase: 'correct horse',
        cost: _cost,
      );
      Future<BackupOpening> tamper(
        void Function(Map<String, dynamic> json) change,
      ) {
        final json = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
        change(json);
        return BackupFile.open(
          utf8.encode(jsonEncode(json)),
          passphrase: 'correct horse',
        );
      }

      expect(await tamper((json) => (json['kdf'] as Map)['iterations'] = 2),
          isA<BackupLocked>());
      expect(
        await tamper((json) => (json['kdf'] as Map)['memory'] = 1 << 30),
        isA<BackupRefused>(),
      );
      expect(
        await tamper((json) {
          final data = base64.decode(json['data'] as String);
          data[0] ^= 1;
          json['data'] = base64.encode(data);
        }),
        isA<BackupLocked>(),
      );
      expect(await tamper((json) => json['data'] = 'AA=='),
          isA<BackupRefused>());
    });

    test('refuses other files, cut files and newer versions', () async {
      SharedPreferences.setMockInitialValues(_everything());
      final bytes = await BackupFile.encode(await service.create());
      for (final bad in <List<int>>[
        [],
        [0xff, 0xd8, 0xff, 0xe0],
        utf8.encode('hello'),
        utf8.encode('[]'),
        utf8.encode('{"a":1}'),
        bytes.sublist(0, bytes.length ~/ 2),
        utf8.encode('{"format":"cyclecare-backup","version":2}'),
      ]) {
        expect(await BackupFile.open(Uint8List.fromList(bad)),
            isA<BackupRefused>());
      }
      final newer = await BackupFile.open(
        utf8.encode('{"format":"cyclecare-backup","version":3}'),
      );
      expect((newer as BackupRefused).reason, contains('newer version'));
    });

    test('leaves out damaged rows and says how many', () async {
      final prefs = await SharedPreferences.getInstance();
      final good = DailyLog(date: DateTime(2026, 11, 4)).toJson();
      await prefs.setString(dailyLogsKey, jsonEncode([good, {'date': 5}, 7]));
      final backup =
          await reopen(await BackupFile.encode(await service.create()));
      expect(backup.unreadableRows, 2);
      expect(BackupContents.of(backup).logs, 1);
    });

    test('a file that unpacks beyond the limit is refused', () async {
      // Small on disk, enormous unpacked.
      final bomb = gzip.encode(Uint8List(FullBackup.maxBytes + 1));
      expect(bomb.length, lessThan(100 * 1024));
      final bytes = await BackupFile.encodeRawForTest(
        bomb,
        passphrase: 'correct horse',
        cost: _cost,
      );
      expect(
        await BackupFile.open(bytes, passphrase: 'correct horse'),
        isA<BackupRefused>(),
      );
    });
  });

  test('the export of 2.4 still restores and leaves other stores alone',
      () async {
    final prefs = await SharedPreferences.getInstance();
    final repository = CycleRepository(prefs);
    await repository.savePeriods([
      CycleEvent(id: 'old', startDate: DateTime(2026, 9, 1)),
    ]);
    await repository.saveLogs([DailyLog(date: DateTime(2026, 9, 2))]);
    final text = await repository.exportJson();

    SharedPreferences.setMockInitialValues({
      'cyclecare.pain_entries.v1': <String>['{"id":"keep"}'],
      periodsKey: _periods([
        CycleEvent(id: 'new', startDate: DateTime(2026, 10, 1)),
      ]),
    });
    final backup = await reopen(utf8.encode(text));
    expect(backup.covers, {periodsKey, dailyLogsKey, cyclePreferencesKey});
    await service.restore(backup, RestoreMode.replace);
    final after = await SharedPreferences.getInstance();
    expect(decodePeriods(after.get(periodsKey)).rows.single.id, 'old');
    expect(after.getStringList('cyclecare.pain_entries.v1'), ['{"id":"keep"}']);
  });

  group('merge', () {
    test('adds what is missing and never changes what is here', () async {
      SharedPreferences.setMockInitialValues({
        periodsKey: _periods([
          CycleEvent(
            id: 'mine',
            startDate: DateTime(2026, 11, 3),
            endDate: DateTime(2026, 11, 7),
          ),
        ]),
        dailyLogsKey: _logs([
          DailyLog(date: DateTime(2026, 11, 4, 22, 30), notes: 'mine'),
        ]),
        'cc.palette': 4,
        'cyclecare.custom_tags.v1': <String>['A'],
        'cyclecare.pain_entries.v1': <String>['{"id":"1","notes":"mine"}'],
        'cyclecare.birth_control.checkins.v1': '{"2026-11-04":true}',
      });
      StoredValue text(String value) => (type: 'String', value: value);
      StoredValue list(List<String> value) => (type: 'StringList', value: value);
      final backup = FullBackup(
        covers: {for (final entry in backupKeys) entry.key},
        stores: {
          periodsKey: text(_periods([
            // The same bleed logged a day later on the other phone.
            CycleEvent(id: 'twin', startDate: DateTime(2026, 11, 4)),
            CycleEvent(id: 'older', startDate: DateTime(2026, 10, 5)),
          ])),
          dailyLogsKey: text(_logs([
            DailyLog(date: DateTime(2026, 11, 4), notes: 'theirs'),
            DailyLog(date: DateTime(2026, 10, 6), notes: 'extra'),
          ])),
          'cc.palette': (type: 'Int', value: 1),
          'cc.haptics': (type: 'Bool', value: false),
          'cyclecare.custom_tags.v1': list(['A', 'B']),
          'cyclecare.pain_entries.v1':
              list(['{"id":"1","notes":"theirs"}', '{"id":"2"}']),
          'cyclecare.birth_control.checkins.v1':
              text('{"2026-11-04":false,"2026-11-03":true}'),
        },
      );
      await service.restore(backup, RestoreMode.merge);

      final prefs = await SharedPreferences.getInstance();
      expect(
        [for (final p in decodePeriods(prefs.get(periodsKey)).rows) p.id],
        ['mine', 'older'],
      );
      expect(
        [for (final l in decodeLogs(prefs.get(dailyLogsKey)).rows) l.notes],
        ['mine', 'extra'],
      );
      expect(prefs.getInt('cc.palette'), 4);
      expect(prefs.getBool('cc.haptics'), isFalse);
      expect(prefs.getStringList('cyclecare.custom_tags.v1'), ['A', 'B']);
      expect(prefs.getStringList('cyclecare.pain_entries.v1'),
          ['{"id":"1","notes":"mine"}', '{"id":"2"}']);
      expect(
        jsonDecode(prefs.getString('cyclecare.birth_control.checkins.v1')!),
        {'2026-11-04': true, '2026-11-03': true},
      );
    });

    test('merging a phone\'s own backup changes nothing', () async {
      SharedPreferences.setMockInitialValues(_everything());
      final before = await stored();
      final backup =
          await reopen(await BackupFile.encode(await service.create()));
      await service.restore(backup, RestoreMode.merge);
      expect(await stored(), before);
    });
  });

  group('safety', () {
    Future<FullBackup> other() async => FullBackup(
          covers: {for (final entry in backupKeys) entry.key},
          stores: {
            periodsKey: (type: 'String', value: _periods(const [])),
            'cc.haptics': (type: 'Bool', value: false),
          },
        );

    test('undo brings back exactly what was there', () async {
      SharedPreferences.setMockInitialValues(_everything());
      final before = await stored();
      await service.restore(await other(), RestoreMode.replace);
      expect(await stored(), isNot(before));
      expect((await service.status()).undo, isNotNull);
      await service.undo();
      expect(await stored(), before);
      expect((await service.status()).undo, isNull);
      await expectLater(service.undo(), throwsStateError);
    });

    test('undo expires', () async {
      SharedPreferences.setMockInitialValues(_everything());
      await service.restore(await other(), RestoreMode.replace);
      Future<bool> canUndoAfter(int days) async {
        await FullBackupService(
          clock: () => DateTime(2026, 12, 26 + days, 9),
        ).finishInterrupted();
        return (await service.status()).undo != null;
      }

      expect(await canUndoAfter(FullBackupService.undoDays), isTrue);
      expect(await canUndoAfter(FullBackupService.undoDays + 1), isFalse);
    });

    test('a failed write at any point puts everything back', () async {
      final data = {
        for (final MapEntry(:key, :value) in _everything().entries)
          'flutter.$key': value,
      };
      for (var at = 0; at < backupKeys.length + 2; at++) {
        SharedPreferences.setMockInitialValues({});
        final store = _FlakyStore(data)..failAt = at;
        SharedPreferencesStorePlatform.instance = store;
        final before = await stored();
        await expectLater(
          service.restore(await other(), RestoreMode.replace),
          throwsStateError,
          reason: 'write $at',
        );
        await (await SharedPreferences.getInstance()).reload();
        expect(await stored(), before, reason: 'write $at');
      }
    });

    test('closing the app at any point rolls back on the next start',
        () async {
      final data = {
        for (final MapEntry(:key, :value) in _everything().entries)
          'flutter.$key': value,
      };
      for (var at = 0; at < backupKeys.length + 2; at++) {
        SharedPreferences.setMockInitialValues({});
        final store = _FlakyStore(data)..dieAt = at;
        SharedPreferencesStorePlatform.instance = store;
        final before = await stored();
        try {
          await service.restore(await other(), RestoreMode.replace);
        } catch (_) {}
        store.dead = false;
        store.dieAt = -1;
        await (await SharedPreferences.getInstance()).reload();
        await service.finishInterrupted();
        expect(await stored(), before, reason: 'closed at write $at');
      }
    });
  });

  group('reminder', () {
    Future<void> seed(int logs) async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        dailyLogsKey,
        _logs([
          for (var i = 0; i < logs; i++) DailyLog(date: DateTime(2026, 11, i + 1)),
        ]),
      );
    }

    test('waits until there is something to lose', () async {
      await seed(3);
      expect((await service.status()).due, isFalse);
      await seed(14);
      expect((await service.status()).due, isTrue);
    });

    test('rests after a backup and after being put off', () async {
      await seed(14);
      await service.markBackedUp();
      expect((await service.status()).due, isFalse);
      final later = FullBackupService(clock: () => DateTime(2027, 1, 25));
      expect((await later.status()).due, isTrue);
      await later.snoozeReminder();
      expect((await later.status()).due, isFalse);
      final muchLater = FullBackupService(clock: () => DateTime(2027, 2, 8));
      expect((await muchLater.status()).due, isTrue);
    });
  });
}
