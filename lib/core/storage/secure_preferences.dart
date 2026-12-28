import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
// Part of shared_preferences itself, and always resolved with it.
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

import 'encrypted_preferences_store.dart';
import 'store_io.dart';
import 'store_key_vault.dart';

/// Puts the encrypted store underneath SharedPreferences for the whole app.
///
/// Call [install] before the first `SharedPreferences.getInstance()`. A
/// background isolate that reads or writes preferences must do the same with
/// `migrate: false`, or it would read and write the old plain store. Tests and
/// other platforms never call it and keep the store they have.
class SecurePreferences {
  SecurePreferences({
    required this.supportDir,
    StoreKeyVault? vault,
    SharedPreferencesStorePlatform? plain,
    this.io = const StoreIo(),
    this.timeout = const Duration(seconds: 15),
    bool reloads = false,
  })  : _openedBefore = reloads, _vault = vault ?? const SecureStoreKeyVault(),
        _plain = plain ?? SharedPreferencesStorePlatform.instance;

  /// The app-private directory that holds the store.
  final String supportDir;
  final StoreIo io;

  /// A keystore call can hang on a few phones. A recovery screen with "Try
  /// again" is better than an app that never opens.
  final Duration timeout;

  final StoreKeyVault _vault;
  final SharedPreferencesStorePlatform _plain;
  EncryptedPreferencesStore? _store;
  int _healed = 0;
  bool _unprotected = false;

  /// The shared instance may hold what an earlier store had. Always so in a
  /// browser, where something can ask for it before the records are open.
  bool _openedBefore;

  /// The store in use, or null on platforms that keep the plain one.
  static SecurePreferences? instance;

  static const String _storeName = 'cc_store';
  static const String _asidePrefix = 'cc_store_aside_';

  String get storeDir => '$supportDir/$_storeName';

  /// Values that came back from the copy before their last change.
  int get healed => _healed;

  /// Encryption could not be set up on this phone yet.
  bool get unprotected => _unprotected;

  /// Whether records are encrypted on the disk right now.
  bool get active => _store != null;

  /// The browser's store, set before anything is opened there.
  static SecurePreferences? forWeb;

  static bool get supported =>
      forWeb != null ||
      !kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.android ||
              defaultTargetPlatform == TargetPlatform.iOS);

  /// Installs the store on Android and iOS, and in browsers that can keep it.
  /// Returns null elsewhere.
  static Future<StoreOpening?> install({bool migrate = true}) async {
    final current = await prepare();
    if (current == null || current.active) return null;
    return current.open(migrate: migrate);
  }

  /// Creates [instance] without opening or changing anything.
  static Future<SecurePreferences?> prepare() async {
    if (!supported) return null;
    return instance ??= forWeb ?? SecurePreferences(
      supportDir: (await getApplicationSupportDirectory()).path,
    );
  }

  Future<StoreOpening> open({bool migrate = true}) async {
    final opening = await EncryptedPreferencesStore.open(
      dir: storeDir,
      vault: _TimedVault(_vault, timeout),
      plain: _plain,
      io: io,
      migrate: migrate,
    );
    _unprotected = opening is StoreUnprotected;
    if (opening is StoreOpened) {
      _store = opening.store;
      _healed = opening.healed;
      SharedPreferencesStorePlatform.instance = opening.store;
      final preferences = await SharedPreferences.getInstance();
      // Reopened after erasing: the shared instance still has its old cache.
      if (_openedBefore) await preferences.reload();
      _openedBefore = true;
    }
    return opening;
  }

  /// Opens everything that is still readable. The damaged files are kept
  /// aside, not deleted.
  Future<StoreOpening> openWithoutDamaged() async {
    await EncryptedPreferencesStore.setDamagedAside(
      dir: storeDir,
      vault: _vault,
      io: io,
    );
    return open();
  }

  /// Starts with an empty store and moves the unreadable one aside.
  Future<StoreOpening> startFresh() async {
    if (await io.dirExists(storeDir)) {
      await io.renameDir(
        storeDir,
        '$supportDir/$_asidePrefix${DateTime.now().millisecondsSinceEpoch}',
      );
    }
    return open();
  }

  /// Deletes every record file, and any plain text a stopped move left.
  Future<void> destroy() async {
    await _store?.close();
    _store = null;
    SharedPreferencesStorePlatform.instance = _plain;
    await io.deleteDir(storeDir);
    for (final name in await _asideDirs()) {
      await io.deleteDir('$supportDir/$name');
    }
    await _plain.clear();
  }

  Future<void> deleteKey() => _vault.delete();

  /// Finishes what is being saved and refuses everything after it.
  Future<void> close() async {
    await _store?.close();
    _store = null;
  }

  /// Seals every record with a new key. [swap] gets the rows under that key
  /// and must put them in place of the old ones in one step; if it throws,
  /// the store opens as it was and the error is passed on.
  Future<void> changeKey(
    Future<void> Function(
      Future<Map<String, Object>> Function(String storeKey) rows,
    ) swap,
  ) async {
    final store = _store;
    if (store == null) throw StateError('The store is not open');
    await close();
    Object? failed;
    try {
      await swap(
        (storeKey) async => {
          for (final MapEntry(key: name, value: bytes)
              in (await store.sealedWith(storeKey)).entries)
            '$storeDir/$name': bytes,
        },
      );
    } catch (error) {
      failed = error;
    }
    if (await open() is! StoreOpened) {
      throw StateError('The store did not open again');
    }
    if (failed != null) throw failed;
  }

  Future<List<String>> _asideDirs() async => [
        for (final name in await io.listDirs(supportDir))
          if (name.startsWith(_asidePrefix)) name,
      ];
}

class _TimedVault implements StoreKeyVault {
  const _TimedVault(this._vault, this._timeout);

  final StoreKeyVault _vault;
  final Duration _timeout;

  @override
  Future<String?> read() => _vault.read().timeout(_timeout);

  @override
  Future<void> write(String value) => _vault.write(value).timeout(_timeout);

  @override
  Future<void> delete() => _vault.delete().timeout(_timeout);
}
