import 'dart:convert';
import 'dart:io';

import 'package:cyclecare/core/platform/home_widget_bridge.dart';
import 'package:cyclecare/core/providers/today_provider.dart';
import 'package:cyclecare/core/storage/encrypted_preferences_store.dart';
import 'package:cyclecare/core/storage/erase_service.dart';
import 'package:cyclecare/core/storage/secure_preferences.dart';
import 'package:cyclecare/core/storage/storage_registry.dart';
import 'package:cyclecare/features/settings/application/full_backup.dart';
import 'package:cyclecare/features/settings/application/full_backup_service.dart';
import 'package:cyclecare/features/together/application/together_controller.dart';
import 'package:cyclecare/features/together/data/together_store.dart';
import 'package:cyclecare/features/together/domain/together_card.dart';
import 'package:cyclecare/features/together/domain/together_records.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

import '../../unit/storage/fakes.dart';

class _NoWidgets extends HomeWidgetBridge {
  const _NoWidgets();
  @override
  Future<bool> update(String snapshotJson) async => true;
}

final _records = TogetherRecords(
  since: DateTime(2023, 10, 14),
  kept: [
    KeptThing(id: 'l', text: 'Beans by candle.', on: DateTime(2026, 12, 20)),
    KeptThing(
      id: 'c',
      text: 'What do I do that calms you?',
      cardId: 'closer/what-calms',
      on: DateTime(2026, 12, 2),
    ),
  ],
  plans: [
    SharedPlan(
      id: 'p',
      name: 'Night train',
      symbol: 'train',
      day: DateTime(2027, 1, 7),
      yearly: true,
    ),
    const SharedPlan(id: 'i', name: 'Dumplings', symbol: 'pot'),
  ],
  ownCards: {
    CardDeck.easy: const [DeckCard('o', 'Window seat?', own: true)],
  },
  seen: {
    CardDeck.whatIf: const ['what-if/our-boat'],
  },
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<String?> raw() async => (await SharedPreferences.getInstance())
      .getString(TogetherStore.storageKey);

  ProviderContainer container() {
    final c = ProviderContainer(
      overrides: [
        clockProvider.overrideWithValue(() => DateTime(2026, 12, 26, 21)),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  void same(TogetherRecords a, TogetherRecords b) => expect(
    jsonEncode(TogetherStore.encode(a)),
    jsonEncode(TogetherStore.encode(b)),
  );

  test('everything comes back as it was stored', () async {
    await const TogetherStore().save(_records);
    final back = await const TogetherStore().load();
    same(back, _records);
    expect(back.kept.first.isCard, isFalse);
    expect(back.keeps('closer/what-calms'), isTrue);
    expect(back.plans.first.yearly, isTrue);
    expect(back.ownCards[CardDeck.easy]!.single.own, isTrue);
  });

  test('nothing is written until somebody keeps something', () async {
    final c = container();
    expect((await c.read(togetherProvider.future)).isEmpty, isTrue);
    expect(await raw(), isNull);
  });

  test('says nothing about when it was used', () async {
    await const TogetherStore().save(_records);
    final stored = (await raw())!;
    expect(stored, isNot(matches(RegExp(r'\d\d:\d\d'))));
    expect((jsonDecode(stored) as Map).keys.toSet(), {
      'version',
      'rows',
      'seen',
    });
  });

  test('broken rows are left out and the rest is read', () async {
    SharedPreferences.setMockInitialValues({
      TogetherStore.storageKey: jsonEncode({
        'version': 1,
        'rows': [
          {'id': 'a', 'kind': 'kept', 'text': '', 'on': '2026-01-01'},
          {'id': 'b', 'kind': 'kept', 'text': 'Fine', 'on': 'never'},
          {'id': 'c', 'kind': 'plan', 'name': 'Good', 'day': 'soon'},
          {'id': 'd', 'kind': 'own', 'deck': 'nowhere', 'text': 'x'},
          {'kind': 'plan', 'name': 'No id'},
          {'id': 'e', 'kind': 'later'},
          'text',
        ],
        'seen': {
          'easy': 'x',
          'closer': [1, 'closer/home'],
        },
      }),
    });
    final back = await const TogetherStore().load();
    expect(back.kept, isEmpty);
    expect(back.plans.single.name, 'Good');
    expect(back.plans.single.day, isNull);
    expect(back.ownCards, isEmpty);
    expect(back.seen, {
      CardDeck.closer: ['closer/home'],
    });
    SharedPreferences.setMockInitialValues({TogetherStore.storageKey: '{'});
    expect((await const TogetherStore().load()).isEmpty, isTrue);
  });

  test(
    'a newer version is never overwritten, and the screen says the truth',
    () async {
      final newer = jsonEncode({'version': 2, 'rows': <Object>[]});
      SharedPreferences.setMockInitialValues({TogetherStore.storageKey: newer});
      final c = container();
      await expectLater(
        c.read(togetherProvider.notifier).keepLine('Lost?'),
        throwsStateError,
      );
      expect(await raw(), newer);
      expect(c.read(togetherProvider).value!.kept, isEmpty);
    },
  );

  test('keeping, letting go, and undo', () async {
    final c = container();
    final notifier = c.read(togetherProvider.notifier);
    await notifier.keepLine('  Two   lines\nof it ');
    await notifier.keepLine('   ');
    await notifier.toggleCard('closer/home', 'What does home mean to you?');
    var now = c.read(togetherProvider).value!;
    expect(
      [for (final k in now.kept) k.text],
      ['What does home mean to you?', 'Two lines of it'],
    );
    expect(now.kept.last.on, DateTime(2026, 12, 26));
    await notifier.toggleCard('closer/home', 'What does home mean to you?');
    expect(c.read(togetherProvider).value!.keeps('closer/home'), isFalse);
    now = c.read(togetherProvider).value!;
    await notifier.removeAllKept();
    expect((await const TogetherStore().load()).kept, isEmpty);
    await notifier.restore(now);
    expect((await const TogetherStore().load()).kept, hasLength(1));
  });

  test('a line is cut at 140 letters', () async {
    final c = container();
    await c.read(togetherProvider.notifier).keepLine('a' * 200);
    expect(c.read(togetherProvider).value!.kept.single.text, hasLength(140));
  });

  test('changes made at once are all stored, in order', () async {
    final c = container();
    final notifier = c.read(togetherProvider.notifier);
    await c.read(togetherProvider.future);
    await Future.wait([
      notifier.savePlan(name: 'One', symbol: 'cake'),
      notifier.setSince(DateTime(2020, 5, 6, 13)),
      notifier.setSeen(CardDeck.easy, ['easy/kettle']),
      notifier.addCard(CardDeck.easy, 'Ours'),
    ]);
    final back = await const TogetherStore().load();
    expect(back.plans.single.name, 'One');
    expect(back.since, DateTime(2020, 5, 6));
    expect(back.seen[CardDeck.easy], ['easy/kettle']);
    expect(back.ownCards[CardDeck.easy]!.single.text, 'Ours');
    await notifier.removeEverything();
    expect((await const TogetherStore().load()).isEmpty, isTrue);
  });

  group('backup', () {
    final service = FullBackupService(clock: () => DateTime(2026, 12, 26));

    test('holds all of it and brings it back on another phone', () async {
      expect(storageKeys[TogetherStore.storageKey]?.kind, StorageKind.backup);
      await const TogetherStore().save(_records);
      final bytes = await BackupFile.encode(await service.create());

      SharedPreferences.setMockInitialValues({});
      final opened = await BackupFile.open(bytes) as BackupOpened;
      await service.restore(opened.backup, RestoreMode.replace);
      same(await const TogetherStore().load(), _records);
    });

    test('merges row by row, and what is on this phone wins', () async {
      await const TogetherStore().save(_records);
      final bytes = await BackupFile.encode(await service.create());

      SharedPreferences.setMockInitialValues({});
      await const TogetherStore().save(
        TogetherRecords(
          since: DateTime(2021, 2, 3),
          plans: const [
            SharedPlan(id: 'i', name: 'Dumplings again', symbol: 'pot'),
            SharedPlan(id: 'new', name: 'Kite', symbol: 'kite'),
          ],
        ),
      );
      final opened = await BackupFile.open(bytes) as BackupOpened;
      await service.restore(opened.backup, RestoreMode.merge);
      final back = await const TogetherStore().load();
      expect(back.since, DateTime(2021, 2, 3));
      expect(
        [for (final p in back.plans) p.name],
        ['Dumplings again', 'Kite', 'Night train'],
      );
      expect(back.kept, hasLength(2));
    });
  });

  test('erase everything leaves none of it', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final original = SharedPreferencesStorePlatform.instance;
    final temp = Directory.systemTemp.createTempSync('cc_together_erase');
    addTearDown(() {
      debugDefaultTargetPlatformOverride = null;
      SecurePreferences.instance = null;
      SharedPreferencesStorePlatform.instance = original;
      SharedPreferences.resetStatic();
      temp.deleteSync(recursive: true);
    });
    final support = Directory('${temp.path}/support')..createSync();
    final cache = Directory('${temp.path}/cache')..createSync();
    SharedPreferences.resetStatic();
    FlutterSecureStorage.setMockInitialValues({});
    SecurePreferences.instance = SecurePreferences(
      supportDir: support.path,
      vault: FakeVault(),
      plain: PlainStore({}),
    );
    // The encrypted store of the real app, and the real erase.
    expect(await SecurePreferences.install(), isA<StoreOpened>());
    await const TogetherStore().save(_records);
    expect(await raw(), contains('Beans by candle.'));

    final report = await EraseService(
      widgets: const _NoWidgets(),
      cancelNotifications: () async {},
      supportDir: () async => support,
      cacheDir: () async => cache,
    ).eraseEverything();

    expect(report.leftOnPhone, isEmpty);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey(TogetherStore.storageKey), isFalse);
    expect((await const TogetherStore().load()).isEmpty, isTrue);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect((await container.read(togetherProvider.future)).isEmpty, isTrue);
  });
}
