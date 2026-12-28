import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../platform/home_widget_bridge.dart';
import 'erase_hooks.dart';
import 'device_secrets.dart';
import 'secure_preferences.dart';
import 'storage_registry.dart';
import 'store_io.dart';
import 'web/web_records.dart';

/// What erasing could not finish. Empty lists mean everything is gone.
class EraseReport {
  const EraseReport({this.notReached = const [], this.leftOnPhone = const []});

  /// Things that needed a connection, such as ending partner connections.
  final List<String> notReached;

  /// Local places that refused. Erasing again tries them again.
  final List<String> leftOnPhone;

  bool get complete => leftOnPhone.isEmpty;
}

/// Deletes everything CycleCare keeps on this phone.
///
/// The encryption key goes first, so even an erase that is cut short leaves
/// nothing readable. A marker file makes the next start finish the job.
class EraseService {
  EraseService({
    FlutterSecureStorage? secureStorage,
    this.widgets = const HomeWidgetBridge(),
    Future<void> Function()? cancelNotifications,
    Future<Directory> Function()? supportDir,
    Future<Directory> Function()? cacheDir,
    this.io = const StoreIo(),
  })  : _secure = secureStorage ?? deviceSecrets,
        _cancelNotifications =
            cancelNotifications ?? FlutterLocalNotificationsPlugin().cancelAll,
        _supportDir = supportDir ?? getApplicationSupportDirectory,
        _cacheDir = cacheDir ?? getTemporaryDirectory;

  final FlutterSecureStorage _secure;
  final HomeWidgetBridge widgets;
  final Future<void> Function() _cancelNotifications;
  final Future<Directory> Function() _supportDir;
  final Future<Directory> Function() _cacheDir;
  final StoreIo io;

  static const String _marker = 'cc_erase_pending';

  Future<EraseReport> eraseEverything() async {
    // While the credentials still exist. Never blocks for long, and never
    // stops the erase.
    final notReached = await EraseHooks.runAll();
    final left = await _eraseLocal();
    await SecurePreferences.install();
    return EraseReport(notReached: notReached, leftOnPhone: left);
  }

  /// Finishes an erase the app was closed in the middle of. Call before the
  /// store opens.
  Future<void> finishInterrupted() async {
    final support = await _supportDir();
    if (!await io.exists('${support.path}/$_marker')) return;
    await SecurePreferences.prepare();
    await _eraseLocal();
  }

  Future<List<String>> _eraseLocal() async {
    final failed = <String>[];
    Future<void> step(String name, Future<void> Function() work) async {
      try {
        await work();
      } catch (_) {
        failed.add(name);
      }
    }

    final marker = '${(await _supportDir()).path}/$_marker';
    await step('Erase marker', () => io.write(marker, Uint8List(0)));
    await step('Keys and PIN', () async {
      final kept = <String, String>{
        for (final entry in storageRegistry)
          if (entry.survivesErase)
            if (await _secure.read(key: entry.key) case final String value)
              entry.key: value,
      };
      await SecurePreferences.instance?.deleteKey();
      await _secure.deleteAll();
      for (final MapEntry(:key, :value) in kept.entries) {
        await _secure.write(key: key, value: value);
      }
    });
    await step('Records', () async {
      final store = SecurePreferences.instance;
      if (store != null) return store.destroy();
      final prefs = await SharedPreferences.getInstance();
      if (!await prefs.clear()) throw StateError('Records remain');
    });
    // Files other parts of the app keep, such as answers to a reminder that
    // were not filed yet.
    await step('Files', () async => _empty(await _supportDir(), except: marker));
    await step('Reminders', _cancelNotifications);
    await step('Widgets', () => widgets.update('{}'));
    await step('Temporary files', () async => _empty(await _cacheDir()));
    // Removed whatever else happened. A marker that stayed would erase, at
    // the next start, records written after this one.
    await step('Erase marker', () => io.delete(marker));
    return failed;
  }

  /// Deletes what is in [directory], going on past anything that refuses.
  static Future<void> _empty(Directory directory, {String? except}) async {
    if (!directory.existsSync()) return;
    Object? error;
    for (final entity in directory.listSync(followLinks: false)) {
      if (entity.path == except) continue;
      try {
        await entity.delete(recursive: true);
      } catch (e) {
        error = e;
      }
    }
    if (error != null) throw error;
  }
}

/// The same for the web version, where everything is in the browser's storage.
class WebEraseService extends EraseService {
  WebEraseService(this.records);

  final WebRecords records;

  @override
  Future<EraseReport> eraseEverything() async {
    if (records.lookingAround) {
      records.host.reload();
      return const EraseReport();
    }
    final notReached = await EraseHooks.runAll();
    // The app starts again after this and opens a new, empty store.
    final left = await records.erase();
    return EraseReport(notReached: notReached, leftOnPhone: left);
  }

  /// [WebRecords.start] does this.
  @override
  Future<void> finishInterrupted() async {}
}

final eraseServiceProvider = Provider<EraseService>((_) {
  final web = WebRecords.instance;
  return web == null ? EraseService() : WebEraseService(web);
});
