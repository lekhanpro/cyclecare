import 'dart:io';
import 'dart:typed_data';

import 'package:cyclecare/core/storage/encrypted_preferences_store.dart';
import 'package:cyclecare/core/storage/store_io.dart';
import 'package:cyclecare/core/storage/unsaved_changes.dart';
import 'package:cyclecare/features/app/cyclecare_app.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

import '../../journeys/robot.dart';
import '../../shots/shot_harness.dart';
import 'fakes.dart';

class _FullDisk extends StoreIo {
  bool full = false;

  @override
  Future<void> write(String path, Uint8List bytes) {
    if (full) throw const FileSystemException('No space left on device');
    return super.write(path, bytes);
  }
}

/// The disk works in real time, the app in the test's own.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }
}

void main() {
  late Directory temp;
  final disk = _FullDisk();

  setUp(() {
    temp = Directory.systemTemp.createTempSync('cc_unsaved');
    disk.full = false;
    UnsavedChanges.now.value = null;
  });
  tearDown(() {
    UnsavedChanges.now.value = null;
    temp.deleteSync(recursive: true);
  });

  Future<EncryptedPreferencesStore> open(FakeVault vault) async {
    final opening = await EncryptedPreferencesStore.open(
      dir: '${temp.path}/store',
      vault: vault,
      plain: PlainStore({}),
      io: disk,
    );
    return (opening as StoreOpened).store;
  }

  test('a refused change waits and goes in with the next that works', () async {
    final vault = FakeVault();
    final store = await open(vault);
    await store.setValue('String', 'flutter.a', 'old');
    disk.full = true;
    expect(await store.setValue('String', 'flutter.a', 'one'), isFalse);
    expect(await store.setValue('String', 'flutter.a', 'two'), isFalse);
    expect(UnsavedChanges.now.value!.keys, {'flutter.a'});
    expect(await UnsavedChanges.now.value!.tryAgain(), isFalse);
    expect(UnsavedChanges.now.value, isNotNull);

    disk.full = false;
    expect(await store.setValue('Int', 'flutter.b', 1), isTrue);
    await pumpEventQueue(times: 200);
    expect(UnsavedChanges.now.value, isNull);
    final again = await open(vault);
    expect((await again.getAll())['flutter.a'], 'two');
  });

  test('a newer save of the same thing replaces the one that waits', () async {
    final vault = FakeVault();
    final store = await open(vault);
    disk.full = true;
    await store.setValue('String', 'flutter.a', 'old');
    disk.full = false;
    expect(await store.setValue('String', 'flutter.a', 'new'), isTrue);
    await pumpEventQueue(times: 200);
    expect(UnsavedChanges.now.value, isNull);
    expect((await (await open(vault)).getAll())['flutter.a'], 'new');
  });

  test('erasing ends the waiting', () async {
    final store = await open(FakeVault());
    disk.full = true;
    await store.setValue('String', 'flutter.a', 'x');
    await store.close();
    expect(UnsavedChanges.now.value, isNull);
    expect(await store.setValue('String', 'flutter.a', 'y'), isFalse);
    expect(UnsavedChanges.now.value, isNull);
  });

  journey('the app says so on every page until it is saved', (tester) async {
    late EncryptedPreferencesStore store;
    await tester.runAsync(() async => store = await open(FakeVault()));
    await Robot.launch(tester, prefs: ShotSeed.typical());
    final before = SharedPreferencesStorePlatform.instance;
    addTearDown(() => SharedPreferencesStorePlatform.instance = before);
    SharedPreferencesStorePlatform.instance = store;
    expect(find.textContaining('This was not saved.'), findsNothing);

    disk.full = true;
    final prefs = await SharedPreferences.getInstance();
    await tester.runAsync(() => prefs.setString('a', 'only on the screen'));
    await tester.pump();
    expect(find.byType(CycleCareApp), findsOneWidget);
    expect(find.textContaining('This was not saved.'), findsOneWidget);
    expect(find.text('Save a backup'), findsWidgets);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Try again'));
    await settle(tester);
    expect(find.textContaining('It still does not work.'), findsOneWidget);

    disk.full = false;
    await tester.tap(find.text('Try again'));
    await settle(tester);
    expect(find.textContaining('This was not saved.'), findsNothing);
  });
}
