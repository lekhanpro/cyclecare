import 'dart:typed_data';

import 'package:cyclecare/core/platform/web_place.dart';
import 'package:cyclecare/core/services/secret_hasher.dart';
import 'package:cyclecare/core/services/security_service.dart';
import 'package:cyclecare/core/storage/device_secrets.dart';
import 'package:cyclecare/core/storage/encrypted_preferences_store.dart';
import 'package:cyclecare/core/storage/erase_service.dart';
import 'package:cyclecare/core/storage/secure_preferences.dart';
import 'package:cyclecare/core/storage/web/web_owner_auth.dart';
import 'package:cyclecare/core/storage/web/web_records.dart';
import 'package:cyclecare/core/storage/web/web_vault.dart';
import 'package:cyclecare/features/app/web/made_up_records.dart';
import 'package:cyclecare/features/settings/application/full_backup_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fake_security.dart';
import 'fakes.dart';
import 'web_fakes.dart';

const cheap = Argon2Cost(memory: 64, iterations: 1);
const phrase = 'purple tram sings';

/// A new start of the page on the same browser storage.
WebRecords boot(FakeHost host, {PlainStore? plain, OldSecrets? old}) {
  SecurePreferences.instance = null;
  return WebRecords(
    host,
    plain: plain ?? PlainStore({}),
    oldSecrets: old ?? OldSecrets(),
    vault: WebVault(
      host.table,
      host.deviceKeys,
      passkeys: host.passkeys,
      phraseCost: cheap,
    ),
  )..install();
}

Future<SharedPreferences> get prefs => SharedPreferences.getInstance();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    WebRecords.instance = null;
    SecurePreferences.instance = null;
    SecurePreferences.forWeb = null;
  });

  test('a first start keeps records and secrets, none of it readable', () async {
    final host = FakeHost();
    var records = boot(host);
    expect(
      await records.start(),
      isA<WebReady>().having((r) => r.brandNew, 'new', isTrue),
    );
    await (await prefs).setString('cyclecare.daily_logs.v1', 'cramps');
    await deviceSecrets.write(key: 'cyclecare.pin', value: 'the-hash');
    final everything = host.table.readable;
    for (final word in ['cramps', 'daily_logs', 'the-hash', 'cyclecare.pin']) {
      expect(everything, isNot(contains(word)));
    }

    records = boot(host);
    expect(await records.start(), isA<WebReady>());
    expect((await prefs).getString('cyclecare.daily_logs.v1'), 'cramps');
    expect(await deviceSecrets.read(key: 'cyclecare.pin'), 'the-hash');
  });

  test('what an earlier build left readable is moved, then deleted', () async {
    final plain = PlainStore({'flutter.a': 'one', 'flutter.n': 3});
    final old = OldSecrets({'cc.assistant.connection.v1': 'sk'});
    final host = FakeHost();
    await boot(host, plain: plain, old: old).start();
    expect((await prefs).getString('a'), 'one');
    expect((await prefs).getInt('n'), 3);
    expect(await deviceSecrets.read(key: 'cc.assistant.connection.v1'), 'sk');
    expect(plain.data, isEmpty);
    expect(old.values, isEmpty);
  });

  test('a kill at any step of the move loses nothing', () async {
    for (var at = 0; at < 60; at++) {
      final kill = KillSwitch(at);
      final plain = PlainStore({'flutter.a': 'one', 'flutter.b': 'two'});
      final old = OldSecrets({'cyclecare.pin': 'hash'});
      final host = FakeHost(table: FakeTable(kill));
      await boot(host, plain: plain, old: old).start();

      host.table.kill = KillSwitch();
      final opening = await boot(host, plain: plain, old: old).start();
      expect(opening, isA<WebReady>(), reason: 'step $at');
      expect((await prefs).getString('a'), 'one', reason: 'step $at');
      expect((await prefs).getString('b'), 'two', reason: 'step $at');
      expect(await deviceSecrets.read(key: 'cyclecare.pin'), 'hash');
    }
  });

  test('a save is there completely or not at all, and a full disk says no',
      () async {
    final host = FakeHost();
    await boot(host).start();
    await (await prefs).setString('a', 'old');
    for (var at = 0; at < 4; at++) {
      host.table.kill = KillSwitch(at);
      final saved = await (await prefs).setString('a', 'new $at');
      host.table.kill = KillSwitch();
      await boot(host).start();
      final now = (await prefs).getString('a');
      if (saved) expect(now, 'new $at');
      expect(now, isNotNull);
    }
    final before = (await prefs).getString('a');
    host.table.full = true;
    expect(await (await prefs).setString('a', 'too much'), isFalse);
    host.table.full = false;
    await boot(host).start();
    expect((await prefs).getString('a'), before);
  });

  test('any single damaged or missing row is survived', () async {
    final host = FakeHost();
    await boot(host).start();
    for (final value in ['one', 'two']) {
      await (await prefs).setString('a', value);
    }
    await deviceSecrets.write(key: 'cyclecare.pin', value: 'hash');
    final whole = {...host.table.rows};
    for (final row in whole.keys) {
      for (final gone in [true, false]) {
        host.table.rows
          ..clear()
          ..addAll(whole);
        if (gone || whole[row] is! Uint8List) {
          host.table.rows.remove(row);
        } else {
          host.table.flip(row);
        }
        final reason = '$row ${gone ? 'gone' : 'changed'}';
        expect(await boot(host).start(), isA<WebReady>(), reason: reason);
        expect((await prefs).getString('a'), isIn(['one', 'two']));
        expect(await deviceSecrets.read(key: 'cyclecare.pin'), 'hash',
            reason: reason);
      }
    }
  });

  test('lost keys or a lost database lead to the recovery screen', () async {
    final host = FakeHost();
    await boot(host).start();
    await (await prefs).setString('a', 'one');
    final whole = {...host.table.rows};

    host.table.rows.removeWhere((key, _) => key.startsWith('vault/device'));
    var opening = await boot(host).start();
    expect((opening as WebBlocked).problem.problem, StoreProblem.keyMissing);
    expect(host.table.rows.keys.where((k) => k.startsWith('records/')),
        whole.keys.where((k) => k.startsWith('records/')));

    host.table.rows.clear();
    final records = boot(host);
    opening = await records.start();
    expect((opening as WebBlocked).problem.problem, StoreProblem.gone);
    expect(await records.startFresh(), isA<StoreOpened>());
    expect(await (await prefs).setString('a', 'again'), isTrue);
  });

  group('passphrase', () {
    late FakeHost host;
    late WebRecords records;

    setUp(() async {
      host = FakeHost();
      records = boot(host);
      await records.start();
      await (await prefs).setString('a', 'one');
      await deviceSecrets.write(key: 'cyclecare.pin', value: 'hash');
    });

    test('is needed after the next start, and new keys are used', () async {
      final before = host.table.rows.keys.toSet();
      await records.protect(phrase);
      expect(
        host.table.rows.keys
            .toSet()
            .intersection(before)
            .where((k) => !k.endsWith('store.meta')),
        isEmpty,
      );
      expect(host.table.rows.values, everyElement(isA<Uint8List>()));
      // It goes on working, and the shared instance still has everything.
      expect((await prefs).getString('a'), 'one');
      expect(await (await prefs).setString('b', 'two'), isTrue);

      records = boot(host);
      expect(await records.start(), isA<WebLocked>());
      await expectLater(
        deviceSecrets.read(key: 'cyclecare.pin'),
        throwsStateError,
      );
      expect(await records.openWithPhrase('$phrase!'), isNull);
      expect(await records.openWithPhrase(phrase), isA<WebReady>());
      expect((await prefs).getString('b'), 'two');
      expect(await deviceSecrets.read(key: 'cyclecare.pin'), 'hash');
      expect(records.takeJustUnlocked(), isTrue);
      expect(records.takeJustUnlocked(), isFalse);
    });

    test('a kill while locking leaves the old way or the new way in', () async {
      final whole = {...host.table.rows};
      var locked = 0;
      for (var at = 0; at < 30; at++) {
        host.table.rows
          ..clear()
          ..addAll(whole);
        records = boot(host);
        await records.start();
        host.table.kill = KillSwitch(at);
        try {
          await records.protect(phrase);
        } catch (_) {}
        host.table.kill = KillSwitch();
        records = boot(host);
        var opening = await records.start();
        if (opening is WebLocked) {
          locked++;
          opening = (await records.openWithPhrase(phrase))!;
        }
        expect(opening, isA<WebReady>(), reason: 'step $at');
        expect((await prefs).getString('a'), 'one', reason: 'step $at');
        expect(await deviceSecrets.read(key: 'cyclecare.pin'), 'hash');
      }
      expect(locked, inInclusiveRange(1, 29));
    });

    test('a full disk while locking changes nothing', () async {
      host.table.full = true;
      await expectLater(records.protect(phrase), throwsA(anything));
      host.table.full = false;
      expect((await prefs).getString('a'), 'one');
      expect(await (await prefs).setString('a', 'two'), isTrue);
      expect(await boot(host).start(), isA<WebReady>());
    });

    test('a lost passkey does not lose the records', () async {
      await records.protect(
        phrase,
        passkey: await records.vault.newPasskey(),
      );
      records = boot(host);
      await records.start();
      expect(records.vault.hasPasskey, isTrue);
      expect(await records.openWithPasskey(), isA<WebReady>());
      expect((await prefs).getString('a'), 'one');

      host.passkeys.lost = true;
      records = boot(host);
      await records.start();
      await expectLater(
        records.openWithPasskey(),
        throwsA(isA<PasskeyFailure>()),
      );
      expect(await records.openWithPhrase(phrase), isA<WebReady>());
    });

    test('a passkey survives a new passphrase, the old phrase does not',
        () async {
      await records.protect(phrase, passkey: await records.vault.newPasskey());
      await records.protect(
        'seven quiet lamps',
        passkey: await records.vault.currentPasskey(),
      );
      records = boot(host);
      await records.start();
      expect(await records.openWithPhrase(phrase), isNull);
      expect(await records.openWithPasskey(), isA<WebReady>());
      expect(await records.vault.confirmWithPhrase('seven quiet lamps'), true);
    });

    test('a browser without PRF is found out and leaves nothing', () async {
      host.passkeys.withoutSecret = true;
      await expectLater(
        records.vault.newPasskey(),
        throwsA(
          isA<PasskeyFailure>().having(
            (f) => f.problem,
            'problem',
            PasskeyProblem.noSecret,
          ),
        ),
      );
      expect(host.passkeys.forgotten, 1);
      expect(records.vault.protected, isFalse);
    });

    test('a second tap goes on with the passkey already made', () async {
      host.passkeys.cancels = true;
      await expectLater(records.vault.newPasskey(), throwsA(anything));
      host.passkeys.cancels = false;
      await records.vault.newPasskey();
      expect(host.passkeys.made, 1);
    });

    test('turned off, the records open by themselves again', () async {
      await records.protect(phrase, passkey: await records.vault.newPasskey());
      await records.vault.unprotect();
      records = boot(host);
      expect(await records.start(), isA<WebReady>());
      expect(records.vault.protected, isFalse);
      expect((await prefs).getString('a'), 'one');
    });

    test('it can replace a forgotten PIN, and the passkey can unlock',
        () async {
      await deviceSecrets.delete(key: 'cyclecare.pin');
      final security = SecurityService(
        hasher: const FastHasher(),
        localAuth: WebOwnerAuth(records.vault),
      );
      await security.setPin('4826');
      expect(await security.canUseBiometric, isFalse);
      await records.protect(phrase, passkey: await records.vault.newPasskey());
      expect(await security.canUseBiometric, isTrue);
      expect(await security.authenticateWithBiometric(), isTrue);
      host.passkeys.cancels = true;
      expect(await security.authenticateWithBiometric(), isFalse);

      expect(
        await security.confirmDeviceOwner(
          proof: () => records.vault.confirmWithPhrase('wrong words'),
        ),
        isFalse,
      );
      await expectLater(security.resetPin('9182'), throwsStateError);
      expect(
        await security.confirmDeviceOwner(
          proof: () => records.vault.confirmWithPhrase(phrase),
        ),
        isTrue,
      );
      await security.resetPin('9182');
      expect(await security.checkPin('9182'), isA<PinAccepted>());
    });
  });

  group('erase', () {
    test('leaves nothing but what the partner server still needs', () async {
      final host = FakeHost();
      final records = boot(host, plain: PlainStore({'flutter.old': 'x'}));
      await records.start();
      await (await prefs).setString('a', 'one');
      await records.protect(phrase, passkey: await records.vault.newPasskey());
      await deviceSecrets.write(key: 'cyclecare.pin', value: 'hash');
      await deviceSecrets.write(key: 'cc.partner.erase_later.v1', value: 'id');

      final report = await WebEraseService(records).eraseEverything();
      expect(report.complete, isTrue);
      expect(host.passkeys.forgotten, 1);
      expect(host.table.rows.keys.where((k) => k.startsWith('records/')),
          isEmpty);
      expect(await deviceSecrets.readAll(), {'cc.partner.erase_later.v1': 'id'});

      expect(
        await records.start(),
        isA<WebReady>().having((r) => r.brandNew, 'new', isTrue),
      );
      expect((await prefs).getKeys(), isEmpty);
    });

    test('cut short at any step, the next start finishes it', () async {
      for (var at = 0; at < 25; at++) {
        final host = FakeHost();
        final records = boot(host);
        await records.start();
        await (await prefs).setString('a', 'one');
        host.table.kill = KillSwitch(at);
        final left = await records.erase();
        final died = host.table.kill.dead;
        host.table.kill = KillSwitch();
        final opening = await boot(host).start();
        final now = (await prefs).getString('a');
        // Before the first step nothing was erased. The app said so.
        if (now != null) expect(left, isNotEmpty, reason: 'step $at');
        if (!died) expect(now, isNull);
        expect(opening, isA<WebReady>(), reason: 'step $at');
      }
    });

    test('says what would not go', () async {
      final host = FakeHost()..stuck = const ['Saved pages'];
      final records = boot(host);
      await records.start();
      final report = await WebEraseService(records).eraseEverything();
      expect(report.leftOnPhone, ['Saved pages']);
    });
  });

  test('another tab stops the saving here', () async {
    final host = FakeHost()..taken = true;
    final records = boot(host);
    expect(await records.start(), isA<WebElsewhere>());
    expect(host.table.rows, isEmpty);
    expect(await records.start(takeOver: true), isA<WebReady>());
    final told = expectLater(records.lost, emits(null));
    host.onLost();
    await told;
    expect(await (await prefs).setString('a', 'ghost'), isFalse);
  });

  group('the gate', () {
    test('knows where it is', () {
      WebPlace read(String agent, {int touch = 0, bool installed = false}) =>
          WebPlace.read(
            userAgent: agent,
            touchPoints: touch,
            installed: installed,
          );
      const webkit = 'AppleWebKit/605.1.15 (KHTML, like Gecko)';
      final iphone = read(
        'Mozilla/5.0 (iPhone; CPU iPhone OS 18_7 like Mac OS X) $webkit '
        'CriOS/140.0 Mobile/15E148 Safari/604.1',
      );
      expect((iphone.device, iphone.forgets), (WebDevice.iphone, true));
      const mac =
          'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) $webkit '
          'Version/26.0 Safari/605.1.15';
      expect(read(mac, touch: 5).device, WebDevice.ipad);
      expect(read(mac).device, WebDevice.mac);
      expect(read(mac).forgets, isTrue);
      expect(read(mac, installed: true).forgets, isFalse);
      final chrome = read(
        'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 '
        '(KHTML, like Gecko) Chrome/140.0.0.0 Safari/537.36',
      );
      expect((chrome.device, chrome.forgets), (WebDevice.mac, false));
      expect(
        read('Mozilla/5.0 (Linux; Android 16) Chrome/140 Mobile').device,
        WebDevice.android,
      );
      expect(
        read('Mozilla/5.0 (X11; Linux x86_64) Chrome/140').device,
        WebDevice.computer,
      );
    });

    test('nothing is started in a tab on an iPhone or iPad', () async {
      for (final device in [WebDevice.iphone, WebDevice.ipad]) {
        final host = FakeHost(place: WebPlace(device: device, safari: true));
        final opening = await boot(host).start();
        expect((opening as WebAtGate).gate, WebGateKind.homeScreen);
        expect(opening.hasRecords, isFalse);
        expect(host.table.rows, isEmpty);
        host.place = WebPlace(device: device, safari: true, installed: true);
        expect(await boot(host).start(), isA<WebReady>());
      }
    });

    test('records already in such a tab can still be opened', () async {
      final host = FakeHost(
        place: const WebPlace(device: WebDevice.iphone, safari: true),
      );
      final plain = PlainStore({'flutter.a': 'one'});
      final records = boot(host, plain: plain);
      expect(((await records.start()) as WebAtGate).hasRecords, isTrue);
      expect(await records.start(pastGate: true), isA<WebReady>());
      expect((await prefs).getString('a'), 'one');
    });

    test('Safari on a Mac and Android are asked once', () async {
      for (final (place, gate) in [
        (
          const WebPlace(device: WebDevice.mac, safari: true),
          WebGateKind.dock,
        ),
        (
          const WebPlace(device: WebDevice.android),
          WebGateKind.androidApp,
        ),
      ]) {
        final host = FakeHost(place: place);
        expect(((await boot(host).start()) as WebAtGate).gate, gate);
        expect(await boot(host).start(pastGate: true), isA<WebReady>());
        expect(await boot(host).start(), isA<WebReady>());
      }
    });

    test('a browser that cannot encrypt gets no records', () async {
      final host = FakeHost(
        place: const WebPlace(device: WebDevice.computer, canKeep: false),
      );
      expect(await boot(host).start(), isA<WebCannot>());
      expect(await (await prefs).setString('a', 'one'), isFalse);
    });
  });

  test('looking around touches no storage at all', () async {
    final host = FakeHost();
    final plain = PlainStore({});
    final records = boot(host, plain: plain);
    await records.lookAround(madeUpRecords(DateTime(2026, 12, 28)));
    expect(await records.start(), isA<WebReady>());
    expect((await prefs).getString('cyclecare.periods.v1'), isNotNull);
    await (await prefs).setString('a', 'one');
    await deviceSecrets.write(key: 'cyclecare.pin', value: 'hash');
    expect(host.table.rows, isEmpty);
    expect(plain.data, isEmpty);
    expect((await const FullBackupService().status()).due, isFalse);
    await WebEraseService(records).eraseEverything();
    expect(host.reloads, 1);
  });

  test('backups are asked for sooner than on a phone', () async {
    final day = DateTime(2026, 12, 28);
    final host = FakeHost();
    await boot(host).start();
    final service = FullBackupService(clock: () => day);
    expect((await service.status()).due, isFalse);
    await (await prefs).setString(
      'cyclecare.periods.v1',
      '[{"id":"1","startDate":"2026-12-20T00:00:00.000"}]',
    );
    expect(await service.hasRecords(), isTrue);
    expect((await service.status()).due, isTrue);
    await service.snoozeReminder();
    expect((await service.status()).due, isFalse);
    DateTime later(int days) => DateTime(2026, 12, 28 + days);
    expect((await FullBackupService(clock: () => later(3)).status()).due, true);
    await service.markBackedUp();
    expect(
      (await FullBackupService(clock: () => later(13)).status()).due,
      isFalse,
    );
    expect((await FullBackupService(clock: () => later(14)).status()).due, true);
  });
}
