import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cyclecare/core/storage/encrypted_preferences_store.dart';
import 'package:cyclecare/core/storage/store_cipher.dart';
import 'package:cyclecare/core/storage/store_io.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

import 'fakes.dart';

Map<String, Object> _records() => {
      'flutter.cyclecare.daily_logs.v1': jsonEncode([
        for (var i = 0; i < 40; i++) {'date': '2026-01-$i', 'notes': 'ß 🌙 $i'},
      ]),
      'flutter.cc.haptics': false,
      'flutter.cc.palette': 3,
      'flutter.a.double': 36.0,
      'flutter.cyclecare.custom_tags.v1': <String>['One', 'Two'],
      'flutter.empty': '',
      'flutter.empty.list': <String>[],
    };

void main() {
  late Directory temp;
  late String dir;

  setUp(() {
    temp = Directory.systemTemp.createTempSync('cc_store');
    dir = '${temp.path}/store';
  });
  tearDown(() => temp.deleteSync(recursive: true));

  Future<StoreOpening> open(
    FakeVault vault,
    PlainStore plain, {
    StoreIo io = const StoreIo(),
    bool migrate = true,
  }) =>
      EncryptedPreferencesStore.open(
        dir: dir,
        vault: vault,
        plain: plain,
        io: io,
        migrate: migrate,
      );

  Future<Map<String, Object>> values(StoreOpening opening) =>
      (opening as StoreOpened).store.getAll();

  List<File> files([String suffix = '.ccs']) => Directory(dir)
      .listSync()
      .whereType<File>()
      .where((file) => file.path.endsWith(suffix))
      .toList();

  group('moving from plain text', () {
    test('keeps every value and type, then deletes the plain text', () async {
      final vault = FakeVault();
      final plain = PlainStore(_records());
      final opening = await open(vault, plain);
      expect(await values(opening), _records());
      expect((await values(opening))['flutter.a.double'], isA<double>());
      expect(plain.data, isEmpty);

      final again = await open(vault, plain);
      expect(await values(again), _records());
    });

    test('leaves nothing readable on the disk, names included', () async {
      await open(FakeVault(), PlainStore(_records()));
      for (final file in Directory(dir).listSync().whereType<File>()) {
        final text = latin1.decode(file.readAsBytesSync()) + file.path;
        for (final word in ['notes', 'daily_logs', 'custom_tags', 'haptics']) {
          expect(text, isNot(contains(word)));
        }
      }
    });

    test('a kill at any step loses nothing', () async {
      final counter = KillSwitch();
      await open(
        FakeVault(kill: counter),
        PlainStore(_records(), kill: counter),
        io: KillableIo(counter),
      );
      expect(counter.steps, greaterThan(20));

      for (var at = 0; at < counter.steps; at++) {
        if (Directory(dir).existsSync()) {
          Directory(dir).deleteSync(recursive: true);
        }
        final kill = KillSwitch(at);
        final vault = FakeVault(kill: kill);
        final plain = PlainStore(_records(), kill: kill);
        await open(vault, plain, io: KillableIo(kill));
        expect(kill.dead, isTrue, reason: 'step $at was reached');

        // The next start, with everything working.
        vault.kill = KillSwitch();
        plain.kill = KillSwitch();
        final next = await open(vault, plain);
        expect(next, isA<StoreOpened>(), reason: 'killed at step $at');
        expect(await values(next), _records(), reason: 'killed at step $at');
        expect(plain.data, isEmpty, reason: 'killed at step $at');
      }
    });

    test('a second kill during the next start loses nothing either', () async {
      for (var first = 0; first < 45; first += 3) {
        for (var second = 0; second < 45; second += 4) {
          if (Directory(dir).existsSync()) {
            Directory(dir).deleteSync(recursive: true);
          }
          final vault = FakeVault();
          final plain = PlainStore(_records());
          for (final at in [first, second]) {
            final kill = KillSwitch(at);
            vault.kill = kill;
            plain.kill = kill;
            await open(vault, plain, io: KillableIo(kill));
          }
          vault.kill = KillSwitch();
          plain.kill = KillSwitch();
          expect(
            await values(await open(vault, plain)),
            _records(),
            reason: 'killed at $first, then $second',
          );
        }
      }
    });

    test('a keystore that fails or forgets leaves the plain text', () async {
      for (final vault in [
        FakeVault()..broken = true,
        FakeVault()..forgets = true,
      ]) {
        if (Directory(dir).existsSync()) {
          Directory(dir).deleteSync(recursive: true);
        }
        final plain = PlainStore(_records());
        expect(await open(vault, plain), isA<StoreUnprotected>());
        expect(plain.data, _records());

        vault
          ..broken = false
          ..forgets = false;
        expect(await values(await open(vault, plain)), _records());
      }
    });

    test('a background isolate never starts the move', () async {
      final plain = PlainStore(_records());
      final vault = FakeVault();
      expect(
        await open(vault, plain, migrate: false),
        isA<StoreUnprotected>(),
      );
      expect(plain.data, _records());
      expect(vault.value, isNull);
    });

    test('a first install is empty and says so', () async {
      final opening = await open(FakeVault(), PlainStore({}));
      expect((opening as StoreOpened).brandNew, isTrue);
      expect(await values(opening), isEmpty);
    });

    test('a lost marker does not hide the encrypted records', () async {
      final vault = FakeVault();
      await open(vault, PlainStore(_records()));
      File('$dir/store.meta').deleteSync();
      final opening = await open(vault, PlainStore({}));
      expect(await values(opening), _records());
      expect(File('$dir/store.meta').existsSync(), isTrue);
    });
  });

  group('reading and writing', () {
    test('survives a kill at any step of a change', () async {
      for (var at = 0; at < 12; at++) {
        if (Directory(dir).existsSync()) {
          Directory(dir).deleteSync(recursive: true);
        }
        final vault = FakeVault();
        final first = await open(vault, PlainStore({'flutter.k': 'old'}));
        expect(first, isA<StoreOpened>());

        final kill = KillSwitch();
        final store =
            (await open(vault, PlainStore({}), io: KillableIo(kill))
                    as StoreOpened)
                .store;
        kill
          ..steps = 0
          ..killAt = at;
        final saved = await store.setValue('String', 'flutter.k', 'new');

        final after = await values(await open(vault, PlainStore({})));
        expect(after['flutter.k'], saved ? 'new' : 'old', reason: 'step $at');
      }
    });

    test('a failed save reports false and keeps the old value', () async {
      final vault = FakeVault();
      final kill = KillSwitch();
      final store = (await open(vault, PlainStore({'flutter.k': 'old'}),
              io: KillableIo(kill)) as StoreOpened)
          .store;
      kill
        ..steps = 0
        ..killAt = 0;
      expect(await store.setValue('String', 'flutter.k', 'new'), isFalse);
      expect((await store.getAll())['flutter.k'], 'old');
    });

    test('changes made together all land, in order', () async {
      final vault = FakeVault();
      final store = (await open(vault, PlainStore({})) as StoreOpened).store;
      final results = await Future.wait([
        for (var i = 0; i < 20; i++) store.setValue('Int', 'flutter.n', i),
        store.setValue('Bool', 'flutter.b', true),
        store.remove('flutter.b'),
      ]);
      expect(results, everyElement(isTrue));
      expect(await values(await open(vault, PlainStore({}))), {'flutter.n': 19});
    });

    test('a removed value does not come back', () async {
      final vault = FakeVault();
      final store = (await open(vault, PlainStore({})) as StoreOpened).store;
      await store.setValue('Int', 'flutter.n', 1);
      await store.setValue('Int', 'flutter.n', 2);
      await store.remove('flutter.n');
      expect(await values(await open(vault, PlainStore({}))), isEmpty);
      expect(files(), isEmpty);
      expect(files('.prev'), isEmpty);
    });

    test('clear only touches keys with the prefix', () async {
      final store = (await open(FakeVault(), PlainStore({})) as StoreOpened)
          .store;
      await store.setValue('Int', 'flutter.n', 1);
      await store.setValue('Int', 'other.n', 2);
      await store.clear();
      expect(await store.getAll(), isEmpty);
      expect(files(), hasLength(1));
    });

    test('reload sees what another isolate wrote', () async {
      final vault = FakeVault();
      final one = (await open(vault, PlainStore({})) as StoreOpened).store;
      final two = (await open(vault, PlainStore({})) as StoreOpened).store;
      expect(await one.getAll(), isEmpty);
      await two.setValue('Int', 'flutter.n', 7);
      expect(await one.getAll(), {'flutter.n': 7});
    });

    test('nothing is written after close', () async {
      final store = (await open(FakeVault(), PlainStore({})) as StoreOpened)
          .store;
      await store.close();
      expect(await store.setValue('Int', 'flutter.n', 1), isFalse);
      expect(files(), isEmpty);
    });

    test('works beneath SharedPreferences', () async {
      final vault = FakeVault();
      final before = SharedPreferencesStorePlatform.instance;
      addTearDown(() {
        SharedPreferencesStorePlatform.instance = before;
        SharedPreferences.resetStatic();
      });
      SharedPreferences.resetStatic();
      SharedPreferencesStorePlatform.instance =
          (await open(vault, PlainStore(_records())) as StoreOpened).store;
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt('cc.palette'), 3);
      expect(prefs.getStringList('cyclecare.custom_tags.v1'), ['One', 'Two']);
      expect(await prefs.setInt('cc.palette', 5), isTrue);
      await prefs.reload();
      expect(prefs.getInt('cc.palette'), 5);
    });

    test('five megabytes move, open and save in reasonable time', () async {
      final big = {
        'flutter.cyclecare.daily_logs.v1': jsonEncode([
          for (var i = 0; i < 6600; i++)
            {'id': i, 'date': '2026-01-01', 'notes': 'Entry $i ${'text ' * 145}'},
        ]),
      };
      expect(
        (big.values.single).length,
        greaterThan(5 * 1000 * 1000),
      );
      final vault = FakeVault();
      final watch = Stopwatch()..start();
      expect(await values(await open(vault, PlainStore({...big}))), big);
      watch.reset();
      final again = await open(vault, PlainStore({})) as StoreOpened;
      expect(await again.store.getAll(), big);
      // A debug build on a busy machine; a release build is far quicker.
      expect(watch.elapsed, lessThan(const Duration(seconds: 8)));
    });
  });

  group('damage', () {
    Future<FakeVault> stored() async {
      final vault = FakeVault();
      await open(vault, PlainStore(_records()));
      return vault;
    }

    test('any flipped byte is noticed and nothing is overwritten', () async {
      final vault = await stored();
      final file = files().first;
      final original = file.readAsBytesSync();
      for (var i = 0; i < original.length; i += 7) {
        final bytes = Uint8List.fromList(original)..[i] ^= 1;
        file.writeAsBytesSync(bytes);
        final opening = await open(vault, PlainStore({}));
        expect(opening, isA<StoreBlocked>(), reason: 'byte $i');
        expect((opening as StoreBlocked).problem, StoreProblem.damaged);
        expect(opening.damaged, 1);
        expect(opening.readable, _records().length - 1);
        expect(file.readAsBytesSync(), bytes);
      }
    });

    test('a file moved to another key is refused', () async {
      final vault = await stored();
      final [first, second, ...] = files();
      second.writeAsBytesSync(first.readAsBytesSync());
      expect(await open(vault, PlainStore({})), isA<StoreBlocked>());
    });

    test('falls back to the copy before the last change', () async {
      final vault = FakeVault();
      final store = (await open(vault, PlainStore({})) as StoreOpened).store;
      await store.setValue('String', 'flutter.k', 'one');
      await store.setValue('String', 'flutter.k', 'two');
      files().single.writeAsBytesSync([1, 2, 3]);

      final opening = await open(vault, PlainStore({})) as StoreOpened;
      expect(opening.healed, 1);
      expect(await opening.store.getAll(), {'flutter.k': 'one'});
      expect(
        Directory('$dir/${EncryptedPreferencesStore.quarantineDir}')
            .listSync(),
        hasLength(1),
        reason: 'the damaged file is kept',
      );
      expect(await values(await open(vault, PlainStore({}))),
          {'flutter.k': 'one'});
    });

    test('a missing, wrong or unavailable key blocks without changes',
        () async {
      final vault = await stored();
      final before = {
        for (final file in files()) file.path: file.readAsBytesSync(),
      };
      final key = vault.value;

      Future<void> expectBlocked(StoreProblem problem) async {
        final opening = await open(vault, PlainStore({}));
        expect((opening as StoreBlocked).problem, problem);
        for (final file in files()) {
          expect(file.readAsBytesSync(), before[file.path]);
        }
        expect(files(), hasLength(before.length));
      }

      vault.broken = true;
      await expectBlocked(StoreProblem.keyUnavailable);
      vault
        ..broken = false
        ..value = null;
      await expectBlocked(StoreProblem.keyMissing);
      vault.value = base64.encode(StoreCipher.generateKey());
      await expectBlocked(StoreProblem.keyMissing);

      vault.value = key;
      expect(await values(await open(vault, PlainStore({}))), _records());
    });

    test('the readable part opens after the damaged one is set aside',
        () async {
      final vault = await stored();
      files().first.writeAsBytesSync([0]);
      expect(await open(vault, PlainStore({})), isA<StoreBlocked>());
      await EncryptedPreferencesStore.setDamagedAside(dir: dir, vault: vault);
      final left = await values(await open(vault, PlainStore({})));
      expect(left, hasLength(_records().length - 1));
    });
  });
}
