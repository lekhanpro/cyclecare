import 'dart:async';
import 'dart:typed_data';

// Part of flutter_secure_storage, and always resolved with it.
// ignore: depend_on_referenced_packages
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/types.dart';

import '../../platform/web_place.dart';
import '../device_secrets.dart';
import '../encrypted_preferences_store.dart';
import '../secure_preferences.dart';
import '../storage_registry.dart';
import '../store_key_vault.dart';
import 'web_host.dart';
import 'web_table.dart';
import 'web_vault.dart';

/// What the web version shows when it starts.
sealed class WebOpening {
  const WebOpening();
}

/// The records are open.
final class WebReady extends WebOpening {
  const WebReady({this.brandNew = false});

  final bool brandNew;
}

/// This browser cannot keep records encrypted. Nothing is stored.
final class WebCannot extends WebOpening {
  const WebCannot();
}

/// Another tab has the records open.
final class WebElsewhere extends WebOpening {
  const WebElsewhere();
}

final class WebAtGate extends WebOpening {
  const WebAtGate(this.gate, {required this.hasRecords});

  final WebGateKind gate;
  final bool hasRecords;
}

/// The passphrase or passkey is needed.
final class WebLocked extends WebOpening {
  const WebLocked();
}

final class WebBlocked extends WebOpening {
  const WebBlocked(this.problem);

  final StoreBlocked problem;
}

/// The records in a browser: who may open them, who may write, and how they
/// are locked. Null on phones and in tests that do not ask for it.
class WebRecords {
  WebRecords(
    this.host, {
    SharedPreferencesStorePlatform? plain,
    FlutterSecureStoragePlatform? oldSecrets,
    WebVault? vault,
  }) : _plain = _OldPlainStore(plain ?? SharedPreferencesStorePlatform.instance),
       _oldSecrets = oldSecrets ?? FlutterSecureStoragePlatform.instance,
       vault =
           vault ??
           WebVault(host.table, host.deviceKeys, passkeys: host.passkeys) {
    store = SecurePreferences(
      supportDir: _root,
      io: WebStoreIo(host.table),
      vault: const SecureStoreKeyVault(),
      plain: _plain,
      reloads: true,
    );
    host
      ..onAsked = store.close
      ..onLost = () {
        unawaited(store.close());
        _lost.add(null);
      };
  }

  static WebRecords? instance;

  static const String _root = 'records';
  static const String _erasing = 'erasing';

  final WebHost host;
  final WebVault vault;
  final SharedPreferencesStorePlatform _plain;
  final FlutterSecureStoragePlatform _oldSecrets;
  late final SecurePreferences store;

  final _lost = StreamController<void>.broadcast();

  /// Another tab took over. This one may no longer write.
  Stream<void> get lost => _lost.stream;

  bool _lookingAround = false;

  /// The app runs on made-up records that are never stored.
  bool get lookingAround => _lookingAround;

  bool _justUnlocked = false;

  /// True once, right after the passphrase or passkey opened the records: the
  /// PIN straight after it would only ask the same question twice.
  bool takeJustUnlocked() {
    final value = _justUnlocked;
    _justUnlocked = false;
    return value;
  }

  /// Puts the browser's vault and store in place of the plugins', which keep
  /// everything, or the key to it, in readable localStorage. From here on
  /// nothing can be written there.
  void install() {
    instance = this;
    SecurePreferences.forWeb = store;
    FlutterSecureStoragePlatform.instance = _VaultSecrets(vault);
    SharedPreferencesStorePlatform.instance = _plain;
  }

  /// Opens the records, or says what has to happen first. Changes nothing
  /// until the answer is [WebReady] or [WebBlocked].
  Future<WebOpening> start({bool pastGate = false, bool takeOver = false}) async {
    if (_lookingAround || store.active) return const WebReady();
    if (!host.place.canKeep) return const WebCannot();
    try {
      final hasRecords = await _hasRecords();
      final gate = webGateFor(host.place, hasRecords: hasRecords);
      if (!pastGate && gate != null) {
        return WebAtGate(gate, hasRecords: hasRecords);
      }
      if (!await host.claim(takeOver: takeOver)) return const WebElsewhere();
      if (await host.table.get(_erasing) != null) {
        await vault.start();
        await _eraseLocal(await _survivors());
      }
      if (await vault.start() == VaultState.locked) return const WebLocked();
      return await _open();
    } on NotTheWriter {
      return const WebElsewhere();
    } catch (_) {
      return const WebBlocked(StoreBlocked(StoreProblem.unreadable));
    }
  }

  Future<bool> _hasRecords() async =>
      (await host.table.keys('$_root/')).isNotEmpty ||
      (await _plain.getAll()).isNotEmpty;

  Future<WebOpening> _open() async {
    if (vault.state == VaultState.empty &&
        host.keptBefore &&
        !await _hasRecords()) {
      return const WebBlocked(StoreBlocked(StoreProblem.gone));
    }
    await _moveOldSecrets();
    SecurePreferences.instance = store;
    return switch (await store.open()) {
      StoreOpened(:final brandNew) => _ready(brandNew),
      final StoreBlocked problem => WebBlocked(problem),
      // On a phone the plain store would stay in use. Here it is readable by
      // anyone with the browser's files, so the app does not start on it.
      StoreUnprotected() => const WebCannot(),
    };
  }

  WebReady _ready(bool brandNew) {
    host.keptBefore = true;
    return WebReady(brandNew: brandNew);
  }

  /// After the recovery screen, or when a lost store starts again empty.
  Future<StoreOpening> startFresh() async {
    final opening = await store.startFresh();
    if (opening is StoreOpened) _ready(opening.brandNew);
    return opening;
  }

  /// Earlier web builds kept secrets in localStorage with their key beside
  /// them. They are deleted only after they were read back from the vault.
  Future<void> _moveOldSecrets() async {
    final options = _oldOptions;
    final old = await _oldSecrets.readAll(options: options);
    for (final MapEntry(key: name, :value) in old.entries) {
      // Something newer is already here: the move was cut short before.
      if (await vault.read(name) != null) continue;
      await vault.write(name, value);
      if (await vault.read(name) != value) {
        throw StateError('The vault did not keep a secret');
      }
    }
    await _oldSecrets.deleteAll(options: options);
  }

  static Map<String, String> get _oldOptions => deviceSecrets.webOptions.toMap();

  // ── Lock ──────────────────────────────────────────────────────────────────

  /// Null when it was not the passphrase.
  Future<WebOpening?> openWithPhrase(String phrase) async {
    if (!await vault.openWithPhrase(phrase)) return null;
    _justUnlocked = true;
    return _open();
  }

  /// Throws [PasskeyFailure].
  Future<WebOpening> openWithPasskey() async {
    await vault.openWithPasskey();
    _justUnlocked = true;
    return _open();
  }

  /// Locks the records with [phrase]: new keys for everything, in one step.
  Future<void> protect(String phrase, {PasskeyGrant? passkey}) =>
      store.changeKey(
        (rows) => vault.protect(
          phrase,
          passkey: passkey,
          storeKeyName: SecureStoreKeyVault.storageKey,
          others: rows,
          replaces: ['${store.storeDir}/'],
        ),
      );

  // ── Looking around ────────────────────────────────────────────────────────

  /// Runs the app on [records] that only live in memory. The way back is a
  /// new start of the page.
  Future<void> lookAround(Map<String, Object> records) async {
    _lookingAround = true;
    FlutterSecureStoragePlatform.instance = _MemorySecrets();
    SharedPreferencesStorePlatform.instance =
        InMemorySharedPreferencesStore.withData({
          for (final MapEntry(:key, :value) in records.entries)
            'flutter.$key': value,
        });
    await (await SharedPreferences.getInstance()).reload();
  }

  // ── Erasing ───────────────────────────────────────────────────────────────

  /// Deletes everything this site keeps and looks whether it is gone.
  /// Returns what is still there. The app has to open the store again after.
  Future<List<String>> erase() async {
    Uint8List? passkey;
    try {
      passkey = await vault.passkeyId();
    } catch (_) {
      // Only its name in the password manager stays.
    }
    if (!await host.claim(takeOver: true)) return const ['Records'];
    final left = await _eraseLocal(await _survivors());
    if (passkey != null) await host.passkeys.forget(passkey);
    return left;
  }

  /// Secrets that outlive an erase because they are needed to finish it.
  Future<Map<String, String>> _survivors() async {
    final kept = <String, String>{};
    for (final entry in storageRegistry.where((e) => e.survivesErase)) {
      try {
        if (await vault.read(entry.key) case final value?) {
          kept[entry.key] = value;
        }
      } catch (_) {
        // Locked. Whoever forgot the passphrase cannot keep this either.
      }
    }
    return kept;
  }

  Future<List<String>> _eraseLocal(Map<String, String> kept) async {
    final left = <String>{};
    Future<void> step(String name, Future<void> Function() work) async {
      try {
        await work();
      } catch (_) {
        left.add(name);
      }
    }

    await store.close();
    // Records and keys in one step. The marker makes the next start finish
    // the rest if this one is cut short.
    await step(
      'Records and keys',
      () async => host.table.commit(
        deletePrefixes: [''],
        put: {
          _erasing: Uint8List(1),
          if (kept.isNotEmpty) ...await vault.freshRows(kept),
        },
      ),
    );
    await step('Records and keys', store.destroy);
    await step(
      'Older secrets',
      () => _oldSecrets.deleteAll(options: _oldOptions),
    );
    await step('Browser storage', () async => left.addAll(await host.wipe()));
    // The database was deleted as a whole just now. Rows can only be left
    // where the browser refused that.
    await step('Records and keys', () async {
      await host.table.commit(
        deletePrefixes: [''],
        put: kept.isEmpty ? const {} : await vault.freshRows(kept),
      );
      if ((await host.table.keys('$_root/')).isNotEmpty) {
        throw StateError('Rows remain');
      }
    });
    await step('Records and keys', vault.start);
    return left.toList();
  }
}

/// What an earlier web build left in localStorage. It can be read and
/// deleted. Nothing is written there again.
class _OldPlainStore extends SharedPreferencesStorePlatform {
  _OldPlainStore(this._old);

  final SharedPreferencesStorePlatform _old;

  @override
  Future<Map<String, Object>> getAll() => _old.getAll();

  @override
  Future<Map<String, Object>> getAllWithParameters(
    GetAllParameters parameters,
  ) => _old.getAllWithParameters(parameters);

  @override
  Future<bool> clear() => _old.clear();

  @override
  Future<bool> clearWithParameters(ClearParameters parameters) =>
      _old.clearWithParameters(parameters);

  @override
  Future<bool> remove(String key) => _old.remove(key);

  @override
  Future<bool> setValue(String valueType, String key, Object value) async =>
      false;
}

/// Everything that goes through [deviceSecrets], kept by the [WebVault].
class _VaultSecrets extends FlutterSecureStoragePlatform {
  _VaultSecrets(this._vault);

  final WebVault _vault;

  @override
  Future<bool> containsKey({
    required String key,
    required Map<String, String> options,
  }) async => await _vault.read(key) != null;

  @override
  Future<void> delete({
    required String key,
    required Map<String, String> options,
  }) => _vault.delete(key);

  @override
  Future<void> deleteAll({required Map<String, String> options}) =>
      _vault.deleteAll();

  @override
  Future<String?> read({
    required String key,
    required Map<String, String> options,
  }) => _vault.read(key);

  @override
  Future<Map<String, String>> readAll({
    required Map<String, String> options,
  }) => _vault.readAll();

  @override
  Future<void> write({
    required String key,
    required String value,
    required Map<String, String> options,
  }) => _vault.write(key, value);
}

class _MemorySecrets extends FlutterSecureStoragePlatform {
  final Map<String, String> _values = {};

  @override
  Future<bool> containsKey({
    required String key,
    required Map<String, String> options,
  }) async => _values.containsKey(key);

  @override
  Future<void> delete({
    required String key,
    required Map<String, String> options,
  }) async => _values.remove(key);

  @override
  Future<void> deleteAll({required Map<String, String> options}) async =>
      _values.clear();

  @override
  Future<String?> read({
    required String key,
    required Map<String, String> options,
  }) async => _values[key];

  @override
  Future<Map<String, String>> readAll({
    required Map<String, String> options,
  }) async => {..._values};

  @override
  Future<void> write({
    required String key,
    required String value,
    required Map<String, String> options,
  }) async => _values[key] = value;
}
