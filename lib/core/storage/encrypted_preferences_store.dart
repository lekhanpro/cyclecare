import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
// Part of shared_preferences itself, and always resolved with it.
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/types.dart';

import 'store_cipher.dart';
import 'store_io.dart';
import 'store_key_vault.dart';
import 'unsaved_changes.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Encrypted store beneath SharedPreferences
//
// Every preference is one AES-256-GCM file, so saving a day rewrites that list
// and nothing else. The rest of the app keeps using SharedPreferences.
//
// Files, inside one private directory:
//   <hash>.ccs    the current value
//   <hash>.prev   the value before it, used only when the current one is
//                 missing (the app died while replacing it) or unreadable
//   <hash>.<n>.tmp  a write that has not finished; never read
//   store.meta    written last by the move from plain text. While it is absent
//                 the plain text is the truth; once it exists, the files are.
//
// The rule behind all of it: whatever fails, the last good copy is still on
// the disk. A store that cannot be read is never written to; the app shows a
// recovery screen instead (StorageRecoveryScreen).
// ─────────────────────────────────────────────────────────────────────────────

/// Why the records cannot be opened right now.
enum StoreProblem {
  /// The phone's keystore did not answer. Often passes after a restart.
  keyUnavailable,

  /// The keystore answered, but this store's key is not in it.
  keyMissing,

  /// Some files failed their integrity check and have no earlier copy.
  damaged,

  /// The files could not be read from the disk.
  unreadable,

  /// Web only: this browser kept records before and has none now.
  gone,
}

sealed class StoreOpening {
  const StoreOpening();
}

final class StoreOpened extends StoreOpening {
  const StoreOpened(this.store, {this.healed = 0, this.brandNew = false});

  final EncryptedPreferencesStore store;

  /// How many values came back from the copy before their last change.
  final int healed;

  /// No earlier data of any kind was found.
  final bool brandNew;
}

/// Encryption could not be set up, so the plain store stays in use. Nothing
/// was moved or deleted. The next start tries again.
final class StoreUnprotected extends StoreOpening {
  const StoreUnprotected();
}

/// Encrypted records exist and cannot be opened. Nothing was changed.
final class StoreBlocked extends StoreOpening {
  const StoreBlocked(this.problem, {this.damaged = 0, this.readable = 0});

  final StoreProblem problem;

  /// How many values failed, and how many can still be read.
  final int damaged;
  final int readable;
}

class EncryptedPreferencesStore extends SharedPreferencesStorePlatform {
  EncryptedPreferencesStore._(
    this._io,
    this._dir,
    this._cipher,
    this._values,
  );

  static const String _metaName = 'store.meta';
  static const String quarantineDir = 'damaged';
  static const String _current = '.ccs';
  static const String _previous = '.prev';
  static const String _temporary = '.tmp';
  static const String _defaultPrefix = 'flutter.';

  final StoreIo _io;
  final String _dir;
  final StoreCipher _cipher;
  final Map<String, Object> _values;

  Future<void> _queue = Future<void>.value();
  bool _servedFromOpen = false;
  bool _closed = false;
  int _writes = 0;

  /// Opens the store in [dir], moving [plain] into it on the first run.
  ///
  /// Never throws. With [migrate] false (a background isolate) an unfinished
  /// or not yet started move is left to the main app.
  static Future<StoreOpening> open({
    required String dir,
    required StoreKeyVault vault,
    required SharedPreferencesStorePlatform plain,
    StoreIo io = const StoreIo(),
    bool migrate = true,
  }) async {
    final List<String> names;
    try {
      await io.createDir(dir);
      names = await io.list(dir);
    } catch (_) {
      return const StoreBlocked(StoreProblem.unreadable);
    }
    final hasFiles = names.any(_isDataFile);
    if (names.contains(_metaName)) {
      return _openExisting(dir, vault, plain, io, names, migrate);
    }

    final Map<String, Object> old;
    try {
      old = await plain.getAll();
    } catch (_) {
      // The plain store is unreadable too. SharedPreferences will report it.
      return const StoreUnprotected();
    }
    if (hasFiles && old.isEmpty) {
      // The move had finished, or no plain text would be gone. Only the
      // marker is missing, so the files are the only copy: open them.
      return _openExisting(dir, vault, plain, io, names, migrate);
    }
    if (!migrate) return const StoreUnprotected();
    return _migrate(dir, vault, plain, io, names, old);
  }

  static bool _isDataFile(String name) =>
      name.endsWith(_current) || name.endsWith(_previous);

  // ── First run ─────────────────────────────────────────────────────────────

  static Future<StoreOpening> _migrate(
    String dir,
    StoreKeyVault vault,
    SharedPreferencesStorePlatform plain,
    StoreIo io,
    List<String> names,
    Map<String, Object> old,
  ) async {
    final EncryptedPreferencesStore store;
    try {
      // Left behind by a move that did not finish. The plain text is still
      // complete, so these are only copies.
      for (final name in names) {
        await io.delete('$dir/$name');
      }

      var key = _decodeKey(await vault.read());
      if (key == null) {
        key = StoreCipher.generateKey();
        final encoded = base64.encode(key);
        await vault.write(encoded);
        if (await vault.read() != encoded) return const StoreUnprotected();
      }
      final cipher = StoreCipher(key);

      for (final MapEntry(key: name, :value) in old.entries) {
        final type = typeNameOf(value);
        if (type == null) return const StoreUnprotected();
        final file = cipher.fileName(name);
        await io.write(
          '$dir/$file$_current',
          await cipher.seal((key: name, type: type, value: value)),
        );
      }

      // Read back from the disk, not from memory, and compare every value.
      final loaded = await _load(io, dir, cipher, await io.list(dir));
      if (loaded.damaged.isNotEmpty ||
          !_sameValues(loaded.values, old)) {
        return const StoreUnprotected();
      }
      await _writeMeta(io, dir, cipher, plainGone: false);
      store = EncryptedPreferencesStore._(io, dir, cipher, loaded.values);
    } catch (_) {
      return const StoreUnprotected();
    }
    await _clearPlain(io, dir, store._cipher, plain);
    return StoreOpened(store, brandNew: old.isEmpty);
  }

  static bool _sameValues(Map<String, Object> a, Map<String, Object> b) {
    if (a.length != b.length) return false;
    for (final MapEntry(:key, value: first) in a.entries) {
      final second = b[key];
      final same = first is List && second is List
          ? listEquals(first, second)
          : first == second && first.runtimeType == second.runtimeType;
      if (!same) return false;
    }
    return true;
  }

  /// Deletes the plain text after the encrypted copy is in charge. If this is
  /// interrupted, the marker still says so and the next start finishes it.
  static Future<void> _clearPlain(
    StoreIo io,
    String dir,
    StoreCipher cipher,
    SharedPreferencesStorePlatform plain,
  ) async {
    try {
      await plain.clear();
      if ((await plain.getAll()).isEmpty) {
        await _writeMeta(io, dir, cipher, plainGone: true);
      }
    } catch (_) {
      // Tried again on the next start.
    }
  }

  static Uint8List? _decodeKey(String? stored) {
    if (stored == null) return null;
    try {
      final key = base64.decode(stored);
      return key.length == StoreCipher.keyLength ? key : null;
    } on FormatException {
      return null;
    }
  }

  static Future<void> _writeMeta(
    StoreIo io,
    String dir,
    StoreCipher cipher, {
    required bool plainGone,
  }) async {
    final bytes = _meta(cipher, plainGone: plainGone);
    const temporary = '$_metaName$_temporary';
    await io.write('$dir/$temporary', bytes);
    await io.rename('$dir/$temporary', '$dir/$_metaName');
  }

  static Uint8List _meta(StoreCipher cipher, {required bool plainGone}) =>
      utf8.encode(
        jsonEncode({
          'version': 1,
          'key': cipher.fingerprint,
          'plainGone': plainGone,
        }),
      );

  /// Every value sealed with another [storeKey], as file name to bytes, with
  /// the marker. For changing the key; the caller swaps them in one step.
  Future<Map<String, Uint8List>> sealedWith(String storeKey) async {
    final cipher = StoreCipher(_decodeKey(storeKey)!);
    return {
      for (final MapEntry(:key, :value) in _values.entries)
        '${cipher.fileName(key)}$_current': await cipher.seal((
          key: key,
          type: typeNameOf(value)!,
          value: value,
        )),
      _metaName: _meta(cipher, plainGone: true),
    };
  }

  // ── Every later run ───────────────────────────────────────────────────────

  static Future<StoreOpening> _openExisting(
    String dir,
    StoreKeyVault vault,
    SharedPreferencesStorePlatform plain,
    StoreIo io,
    List<String> names,
    bool mayRepair,
  ) async {
    final String? stored;
    try {
      stored = await vault.read();
    } catch (_) {
      return const StoreBlocked(StoreProblem.keyUnavailable);
    }
    final key = _decodeKey(stored);
    if (key == null) return const StoreBlocked(StoreProblem.keyMissing);
    final cipher = StoreCipher(key);

    try {
      Map<String, Object?>? meta;
      if (names.contains(_metaName)) {
        try {
          meta = jsonDecode(utf8.decode(await io.read('$dir/$_metaName')))
              as Map<String, Object?>;
        } on FormatException {
          // A damaged marker still marks the move as done.
        }
      }
      final expected = meta?['key'];
      if (expected != null && expected != cipher.fingerprint) {
        final tried = await _load(io, dir, cipher, names);
        if (tried.values.isEmpty) {
          return const StoreBlocked(StoreProblem.keyMissing);
        }
        // The key opens the records, so it is the marker that is damaged.
        meta = null;
      }

      final loaded = await _load(io, dir, cipher, names, repair: mayRepair);
      if (loaded.damaged.isNotEmpty) {
        return StoreBlocked(
          StoreProblem.damaged,
          damaged: loaded.damaged.length,
          readable: loaded.values.length,
        );
      }
      if (mayRepair) {
        for (final name in names.where((n) => n.endsWith(_temporary))) {
          await io.delete('$dir/$name');
        }
        if (meta == null) {
          await _writeMeta(io, dir, cipher, plainGone: false);
        }
        if (meta?['plainGone'] != true) {
          await _clearPlain(io, dir, cipher, plain);
        }
      }
      return StoreOpened(
        EncryptedPreferencesStore._(io, dir, cipher, loaded.values),
        healed: loaded.healed,
      );
    } catch (_) {
      return const StoreBlocked(StoreProblem.unreadable);
    }
  }

  static Future<_Loaded> _load(
    StoreIo io,
    String dir,
    StoreCipher cipher,
    List<String> names, {
    bool repair = false,
  }) async {
    final present = names.toSet();
    final bases = {
      for (final name in names)
        if (_isDataFile(name)) name.substring(0, name.lastIndexOf('.')),
    };
    final values = <String, Object>{};
    final damaged = <String>[];
    var healed = 0;

    Future<StoreEntry?> tryOpen(String base, String suffix) async {
      if (!present.contains('$base$suffix')) return null;
      final bytes = await io.read('$dir/$base$suffix');
      try {
        return await cipher.open(base, bytes);
      } on StoreDamaged {
        return null;
      }
    }

    for (final base in bases) {
      var entry = await tryOpen(base, _current);
      if (entry == null) {
        entry = await tryOpen(base, _previous);
        if (entry == null) {
          damaged.add(base);
          continue;
        }
        final currentDamaged = present.contains('$base$_current');
        if (currentDamaged) healed++;
        if (repair) {
          // Keep the damaged file for a possible rescue and promote the good
          // copy, or the next save would replace the good one with it.
          if (currentDamaged) await _quarantine(io, dir, '$base$_current');
          await io.rename('$dir/$base$_previous', '$dir/$base$_current');
        }
      }
      values[entry.key] = entry.value;
    }
    return (values: values, damaged: damaged, healed: healed);
  }

  static Future<void> _quarantine(StoreIo io, String dir, String name) async {
    await io.createDir('$dir/$quarantineDir');
    await io.rename('$dir/$name', '$dir/$quarantineDir/$name');
  }

  /// Sets files aside that failed their check, so the rest can be opened.
  /// Called only after the person chose to continue without them.
  static Future<void> setDamagedAside({
    required String dir,
    required StoreKeyVault vault,
    StoreIo io = const StoreIo(),
  }) async {
    final key = _decodeKey(await vault.read());
    if (key == null) throw StateError('The key is missing');
    final names = await io.list(dir);
    final loaded = await _load(io, dir, StoreCipher(key), names);
    for (final base in loaded.damaged) {
      for (final suffix in const [_current, _previous]) {
        if (names.contains('$base$suffix')) {
          await _quarantine(io, dir, '$base$suffix');
        }
      }
    }
  }

  // ── SharedPreferences interface ───────────────────────────────────────────

  Future<bool> _serial(Future<void> Function() change) {
    final result = _queue.then((_) async {
      if (_closed) return false;
      try {
        await change();
        return true;
      } catch (_) {
        // SharedPreferences reports a failed save as false.
        return false;
      }
    });
    _queue = result;
    return result;
  }

  /// The last thing asked of each key that did not reach the disk. A null
  /// value is a removal.
  final Map<String, _Change> _refused = {};
  bool _retrying = false;

  /// Writes [change], and remembers it when that fails. Nothing entered is
  /// given up while the app runs: it goes in with the next save that works.
  Future<bool> _keep(String key, _Change change) async {
    final kept = await _serial(() => _write(key, change));
    if (_closed) return kept;
    if (!kept) {
      _refused[key] = change;
      _tell();
    } else if (_refused.isNotEmpty) {
      _refused.remove(key);
      _tell();
      if (!_retrying) unawaited(_tryAgain());
    }
    return kept;
  }

  Future<bool> _tryAgain() async {
    if (_retrying) return false;
    _retrying = true;
    try {
      for (final MapEntry(:key, value: change) in _refused.entries.toList()) {
        // Something newer may have been asked for this key by now.
        final kept = await _serial(() async {
          if (identical(_refused[key], change)) await _write(key, change);
        });
        if (!kept) return false;
        if (identical(_refused[key], change)) _refused.remove(key);
      }
      return _refused.isEmpty;
    } finally {
      _retrying = false;
      if (!_closed) _tell();
    }
  }

  void _tell() => UnsavedChanges.now.value = _refused.isEmpty
      ? null
      : UnsavedChanges(keys: {..._refused.keys}, tryAgain: _tryAgain);

  Future<void> _write(String key, _Change change) =>
      change.value == null ? _delete(key) : _put(key, change.type, change.value!);

  @override
  Future<bool> setValue(String valueType, String key, Object value) => _keep(
    key,
    // Copied now: the caller may change its list while this waits its turn.
    _Change(
      valueType,
      value is List ? List<String>.of(value.cast<String>()) : value,
    ),
  );

  Future<void> _put(String key, String valueType, Object kept) async {
      final base = _cipher.fileName(key);
      final bytes = await _cipher.seal((key: key, type: valueType, value: kept));
      await _io.replace(
        target: '$_dir/$base$_current',
        previous: '$_dir/$base$_previous',
        temporary:
            '$_dir/$base.${DateTime.now().microsecondsSinceEpoch}-${_writes++}'
            '$_temporary',
        bytes: bytes,
      );
      _values[key] = kept;
  }

  @override
  Future<bool> remove(String key) => _keep(key, const _Change('', null));

  /// The earlier copy goes first: the other way round, an interruption would
  /// bring the older value back.
  Future<void> _delete(String key) async {
    final base = _cipher.fileName(key);
    await _io.delete('$_dir/$base$_previous');
    await _io.delete('$_dir/$base$_current');
    _values.remove(key);
  }

  @override
  Future<bool> clear() => clearWithParameters(
        ClearParameters(filter: PreferencesFilter(prefix: _defaultPrefix)),
      );

  @override
  Future<bool> clearWithParameters(ClearParameters parameters) =>
      _serial(() async {
        for (final key in _values.keys.toList()) {
          if (_matches(key, parameters.filter)) await _delete(key);
        }
      });

  @override
  Future<Map<String, Object>> getAll() => getAllWithParameters(
        GetAllParameters(filter: PreferencesFilter(prefix: _defaultPrefix)),
      );

  /// The first call returns what opening the store already read. Later calls
  /// come from `reload()`, whose point is to see another isolate's changes, so
  /// they read the disk again.
  @override
  Future<Map<String, Object>> getAllWithParameters(
    GetAllParameters parameters,
  ) async {
    if (_servedFromOpen) {
      await _serial(() async {
        final loaded = await _load(_io, _dir, _cipher, await _io.list(_dir));
        if (loaded.damaged.isNotEmpty) return;
        _values
          ..clear()
          ..addAll(loaded.values);
      });
    }
    _servedFromOpen = true;
    return {
      for (final MapEntry(:key, :value) in _values.entries)
        if (_matches(key, parameters.filter))
          key: value is List ? List<String>.of(value.cast<String>()) : value,
    };
  }

  static bool _matches(String key, PreferencesFilter filter) =>
      key.startsWith(filter.prefix) &&
      (filter.allowList?.contains(key) ?? true);

  /// Refuses every later write. Erasing uses it so a save that was already on
  /// its way cannot put a record back.
  Future<void> close() async {
    _closed = true;
    _refused.clear();
    UnsavedChanges.now.value = null;
    await _queue;
  }
}

class _Change {
  const _Change(this.type, this.value);

  final String type;
  final Object? value;
}

typedef _Loaded = ({
  Map<String, Object> values,
  List<String> damaged,
  int healed,
});
