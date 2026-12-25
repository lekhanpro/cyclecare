import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cyclecare/core/platform/home_widget_bridge.dart';
import 'package:cyclecare/core/storage/encrypted_preferences_store.dart';
import 'package:cyclecare/core/storage/erase_hooks.dart';
import 'package:cyclecare/core/storage/erase_service.dart';
import 'package:cyclecare/core/storage/secure_preferences.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

import 'fakes.dart';

class _Widgets extends HomeWidgetBridge {
  _Widgets();

  String? shown;

  @override
  Future<bool> update(String snapshotJson) async {
    shown = snapshotJson;
    return true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory temp;
  late Directory support;
  late Directory cache;
  late PlainStore plain;
  late FakeVault vault;
  late _Widgets widgets;
  late int cancelled;
  late SharedPreferencesStorePlatform original;

  EraseService service() => EraseService(
        widgets: widgets,
        cancelNotifications: () async => cancelled++,
        supportDir: () async => support,
        cacheDir: () async => cache,
      );

  setUp(() async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    temp = Directory.systemTemp.createTempSync('cc_erase');
    support = Directory('${temp.path}/support')..createSync();
    cache = Directory('${temp.path}/cache')..createSync();
    File('${cache.path}/report.pdf').writeAsStringSync('health');
    Directory('${cache.path}/file_picker').createSync();
    plain = PlainStore({'flutter.cc.haptics': false});
    vault = FakeVault();
    widgets = _Widgets();
    cancelled = 0;
    original = SharedPreferencesStorePlatform.instance;
    SharedPreferences.resetStatic();
    FlutterSecureStorage.setMockInitialValues({'cyclecare.pin': 'x'});
    SecurePreferences.instance = SecurePreferences(
      supportDir: support.path,
      vault: vault,
      plain: plain,
    );
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    SecurePreferences.instance = null;
    SharedPreferencesStorePlatform.instance = original;
    SharedPreferences.resetStatic();
    temp.deleteSync(recursive: true);
  });

  test('leaves nothing, and the app works again straight away', () async {
    expect(await SecurePreferences.install(), isA<StoreOpened>());
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('cyclecare.periods.v1', 'records');
    await prefs.setString('cc.unlisted.key', 'also a record');
    final oldKey = vault.value;
    Directory('${support.path}/reminder_inbox').createSync();

    final report = await service().eraseEverything();
    expect(report.complete, isTrue);
    expect(report.notReached, isEmpty);
    expect(prefs.getKeys(), isEmpty);
    expect(cancelled, 1);
    expect(widgets.shown, '{}');
    expect(cache.listSync(), isEmpty);
    expect(await const FlutterSecureStorage().readAll(), isEmpty);
    expect(vault.value, isNot(oldKey), reason: 'a new key for a new start');

    expect(await prefs.setBool('cc.haptics', true), isTrue);
    await prefs.reload();
    expect(prefs.getKeys(), {'cc.haptics'});
    expect(support.listSync(), hasLength(1), reason: 'the new, empty store');
  });

  test('keeps only what is needed to finish on the partner server', () async {
    FlutterSecureStorage.setMockInitialValues({
      'cc.partner.erase_later.v1': 'anonymous',
      'cc.partner.session.v1': 'session',
    });
    await SecurePreferences.install();
    await service().eraseEverything();
    expect(await const FlutterSecureStorage().readAll(),
        {'cc.partner.erase_later.v1': 'anonymous'});
  });

  test('a save that was on its way does not bring a record back', () async {
    await SecurePreferences.install();
    final prefs = await SharedPreferences.getInstance();
    final late = prefs.setString('cyclecare.periods.v1', 'records');
    await service().eraseEverything();
    await late;
    await prefs.reload();
    expect(prefs.getKeys(), isEmpty);
  });

  test('unreadable stores set aside earlier are erased too', () async {
    await SecurePreferences.install();
    await SecurePreferences.instance!.startFresh();
    expect(support.listSync(), hasLength(2));
    await service().eraseEverything();
    expect(support.listSync(), hasLength(1));
  });

  test('an erase cut short is finished at the next start', () async {
    await SecurePreferences.install();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('cyclecare.periods.v1', 'records');
    File('${support.path}/cc_erase_pending').createSync();

    // A new process.
    SharedPreferences.resetStatic();
    SecurePreferences.instance = SecurePreferences(
      supportDir: support.path,
      vault: vault,
      plain: plain,
    );
    await service().finishInterrupted();
    final opening = await SecurePreferences.install();
    expect((opening! as StoreOpened).brandNew, isTrue);
    expect(File('${support.path}/cc_erase_pending').existsSync(), isFalse);
    expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);

    // And only once.
    await (await SharedPreferences.getInstance()).setBool('cc.haptics', true);
    await service().finishInterrupted();
    expect((await SharedPreferences.getInstance()).getKeys(), {'cc.haptics'});
  });

  test('hooks run while the records exist, and offline does not stop it',
      () async {
    await SecurePreferences.install();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('cc.partner.server.v1', jsonEncode({'url': 'x'}));
    String? seen;
    EraseHooks.register('Partner connections', () async {
      seen = prefs.getString('cc.partner.server.v1');
      throw const SocketException('offline');
    });
    addTearDown(() => EraseHooks.unregister('Partner connections'));

    final report = await service().eraseEverything();
    expect(seen, isNotNull);
    expect(report.notReached, ['Partner connections']);
    expect(report.complete, isTrue);
    expect(prefs.getKeys(), isEmpty);
  });

  test('a hook that never answers is given up on', () async {
    EraseHooks.register('Slow', () => Completer<void>().future);
    addTearDown(() => EraseHooks.unregister('Slow'));
    expect(
      await EraseHooks.runAll(timeout: const Duration(milliseconds: 20)),
      ['Slow'],
    );
  });

  test('reports what stayed, and later records are not erased', () async {
    await SecurePreferences.install();
    final failing = EraseService(
      widgets: widgets,
      cancelNotifications: () => throw StateError('no plugin'),
      supportDir: () async => support,
      cacheDir: () async => cache,
    );
    final report = await failing.eraseEverything();
    expect(report.leftOnPhone, ['Reminders']);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('cc.haptics', true);
    await service().finishInterrupted();
    expect(prefs.getKeys(), {'cc.haptics'});
  });
}
