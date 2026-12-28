import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;

import '../../services/secret_hasher.dart';
import '../apart.dart';
import '../store_cipher.dart';
import 'web_table.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Secrets in a browser
//
// What the Android Keystore does on a phone. One random root key encrypts
// every secret: the key to the records, the PIN hash, the assistant key and
// the partner secrets. The root key itself is never stored, only wrapped:
//
//   device   by an AES key the browser made and does not let scripts read out.
//            The app opens by itself. Someone who copies the browser's files
//            gets that key too, so this does not stop them.
//   phrase   by a key from the person's passphrase (Argon2id).
//   passkey  by a key only their Face ID, Touch ID or security key can give
//            (WebAuthn PRF).
//
// Either the device wrap exists, or the phrase one does, with a passkey beside
// it if wanted. A passkey alone is never enough: it can get lost.
//
// Rows, all under vault/ and all written twice, because one unreadable row
// must not cost somebody their records:
//   device.1, device.1.key   phrase.1   passkey.1   secret/<hash>.1   ... .2
// ─────────────────────────────────────────────────────────────────────────────

/// Keys the browser makes and keeps. Scripts can use them, not read them.
abstract interface class DeviceKeys {
  Future<Object> create();

  /// The nonce is part of the result.
  Future<Uint8List> wrap(Object key, Uint8List clear);
  Future<Uint8List> unwrap(Object key, Uint8List wrapped);
}

enum PasskeyProblem {
  /// Closed, timed out, or not recognised.
  cancelled,

  /// It works for signing in, but cannot unlock anything (no PRF).
  noSecret,

  /// This browser or device has none.
  unavailable,
}

class PasskeyFailure implements Exception {
  const PasskeyFailure(this.problem);

  final PasskeyProblem problem;

  @override
  String toString() => 'PasskeyFailure.${problem.name}';
}

/// Passkeys that give a secret (WebAuthn with the PRF extension).
abstract interface class Passkeys {
  /// Whether it is worth offering. Only making one tells for sure.
  Future<bool> get available;

  /// Makes a passkey. Some browsers already give the secret for [salt] now,
  /// others only when asked again.
  Future<({Uint8List id, Uint8List? secret})> create(Uint8List salt);

  /// The 32 bytes this passkey gives for [salt]. Asks for the face or finger.
  Future<Uint8List> secret(Uint8List id, Uint8List salt);

  /// Tells the password manager that this one is not used any more.
  Future<void> forget(Uint8List id);
}

enum VaultState {
  /// Nothing here yet. The first secret creates the keys.
  empty,
  open,

  /// The passphrase or the passkey is needed.
  locked,

  /// There are secrets or records, and no key that opens them.
  lost,
}

/// A passkey's answer, held for the change it was asked for.
class PasskeyGrant {
  const PasskeyGrant._(this.id, this.salt, this._key);

  final Uint8List id;
  final Uint8List salt;
  final Uint8List _key;
}

class WebVault {
  WebVault(
    this.table,
    this.deviceKeys, {
    required this.passkeys,
    this.phraseCost = standardPhraseCost,
  });

  static const String root = 'vault/';
  static const String _secrets = '${root}secret/';
  static const String _device = '${root}device';
  static const String _phrase = '${root}phrase';
  static const String _passkey = '${root}passkey';
  static const _copies = ['.1', '.2'];
  static const int minPhraseLength = 10;

  /// The passphrase is all that stands between copied files and the records,
  /// so it costs more than the PIN: 64 MiB, 2 passes.
  static const Argon2Cost standardPhraseCost = Argon2Cost(
    memory: 64 * 1024,
    iterations: 2,
  );

  final WebTable table;
  final DeviceKeys deviceKeys;
  final Passkeys passkeys;
  final Argon2Cost phraseCost;

  VaultState _state = VaultState.empty;
  Uint8List? _rootKey;
  StoreCipher? _cipher;
  bool _hasPhrase = false;
  bool _hasPasskey = false;
  Future<void> _queue = Future<void>.value();

  VaultState get state => _state;

  /// The records only open with the passphrase or the passkey.
  bool get protected => _hasPhrase;
  bool get hasPasskey => _hasPasskey;

  // ── Opening ───────────────────────────────────────────────────────────────

  Future<VaultState> start() async {
    _forgetKeys();
    final rows = (await table.keys(root)).toSet();
    bool has(String base) =>
        _copies.any((copy) => rows.contains('$base$copy'));
    _hasPhrase = has(_phrase);
    _hasPasskey = has(_passkey);

    for (final copy in _copies) {
      final key = await _tryDevice(copy);
      if (key == null) continue;
      _use(key);
      _hasPhrase = _hasPasskey = false;
      if (await _tryDevice(copy == '.1' ? '.2' : '.1') == null) {
        await table.commit(put: await _deviceRows(key));
      }
      return _state;
    }
    if (_hasPhrase || _hasPasskey) return _state = VaultState.locked;
    final used = rows.any(
      (row) => row.startsWith(_secrets) || row.startsWith(_device),
    );
    return _state = used ? VaultState.lost : VaultState.empty;
  }

  void _use(Uint8List key) {
    _rootKey = key;
    _cipher = StoreCipher(key);
    _state = VaultState.open;
  }

  void _forgetKeys() {
    _rootKey = null;
    _cipher = null;
  }

  Future<Uint8List?> _tryDevice(String copy) async {
    try {
      final wrapped = await table.get('$_device$copy');
      final key = await table.get('$_device$copy.key');
      if (wrapped is! Uint8List || key == null || key is Uint8List) return null;
      final clear = await deviceKeys.unwrap(key, wrapped);
      return clear.length == StoreCipher.keyLength ? clear : null;
    } catch (_) {
      return null;
    }
  }

  /// False when it is not the passphrase.
  Future<bool> openWithPhrase(String phrase) async {
    for (final copy in _copies) {
      final key = await _tryPhrase(copy, phrase);
      if (key == null) continue;
      _use(key);
      return true;
    }
    return false;
  }

  Future<Uint8List?> _tryPhrase(String copy, String phrase) async {
    try {
      final slot = _decode(await table.get('$_phrase$copy'));
      final cost = Argon2Cost(
        memory: slot['memory']! as int,
        iterations: slot['iterations']! as int,
        parallelism: slot['parallelism']! as int,
      );
      if (!cost.acceptable) return null;
      return await _unwrap(
        await deriveArgon2id(phrase, _bytes(slot['salt']), cost: cost),
        slot,
        _phrase,
      );
    } catch (_) {
      return null;
    }
  }

  /// Asks for the passkey and opens with it. Throws [PasskeyFailure].
  Future<void> openWithPasskey() async => _use((await _askPasskey()).root);

  /// Whether the person holding the device is the one with the passkey. For
  /// the quick door while the app is already open.
  Future<bool> confirmWithPasskey() async {
    try {
      final asked = await _askPasskey();
      return _same(asked.root, _rootKey);
    } on PasskeyFailure {
      return false;
    }
  }

  /// Whether [phrase] is the passphrase, while the app is already open.
  Future<bool> confirmWithPhrase(String phrase) async {
    for (final copy in _copies) {
      final key = await _tryPhrase(copy, phrase);
      if (key != null) return _same(key, _rootKey);
    }
    return false;
  }

  Future<({Uint8List root, PasskeyGrant grant})> _askPasskey() async {
    for (final copy in _copies) {
      final Map<String, Object?> slot;
      final Uint8List id, salt;
      try {
        slot = _decode(await table.get('$_passkey$copy'));
        id = _bytes(slot['id']);
        salt = _bytes(slot['salt']);
      } catch (_) {
        continue;
      }
      final key = _passkeyKey(await passkeys.secret(id, salt));
      try {
        return (
          root: await _unwrap(key, slot, _passkey),
          grant: PasskeyGrant._(id, salt, key),
        );
      } catch (_) {
        continue;
      }
    }
    throw const PasskeyFailure(PasskeyProblem.unavailable);
  }

  // ── Secrets ───────────────────────────────────────────────────────────────

  Future<T> _serial<T>(Future<T> Function() work) {
    final result = _queue.then((_) => work());
    _queue = result.then((_) {}, onError: (Object _) {});
    return result;
  }

  StoreCipher get _opened =>
      _cipher ?? (throw StateError('The secrets are ${_state.name}'));

  Future<String?> read(String name) => _serial(() async {
    if (_cipher == null &&
        (_state == VaultState.empty || _state == VaultState.lost)) {
      return null;
    }
    return _readRow(_opened.fileName(name), name);
  });

  Future<String?> _readRow(String file, String? name) async {
    for (final copy in _copies) {
      final row = await table.get('$_secrets$file$copy');
      if (row is! Uint8List) continue;
      try {
        final entry = await _opened.open(file, row);
        if (name == null || entry.key == name) return entry.value as String;
      } on StoreDamaged {
        continue;
      }
    }
    return null;
  }

  Future<void> write(String name, String value) => _serial(() async {
    final first = _cipher == null;
    if (first && _state == VaultState.locked) throw StateError('Locked');
    final Uint8List? made = first ? StoreCipher.generateKey() : null;
    final cipher = made == null ? _opened : StoreCipher(made);
    await table.commit(
      // Secrets no key opens any more would only be in the way.
      deletePrefixes: [if (first) root],
      put: {
        if (made != null) ...await _deviceRows(made),
        ...await _secretRows(cipher, {name: value}),
      },
    );
    if (made != null) _use(made);
  });

  /// The rows of a new vault that holds [secrets] and opens by itself.
  Future<Map<String, Object>> freshRows(Map<String, String> secrets) async {
    final key = StoreCipher.generateKey();
    return {
      ...await _deviceRows(key),
      ...await _secretRows(StoreCipher(key), secrets),
    };
  }

  static Future<Map<String, Uint8List>> _secretRows(
    StoreCipher cipher,
    Map<String, String> secrets,
  ) async => {
    for (final MapEntry(key: name, :value) in secrets.entries)
      for (final copy in _copies)
        '$_secrets${cipher.fileName(name)}$copy': await cipher.seal((
          key: name,
          type: 'String',
          value: value,
        )),
  };

  Future<void> delete(String name) => _serial(() async {
    if (_cipher == null) return;
    final file = _opened.fileName(name);
    await table.commit(
      delete: [for (final copy in _copies) '$_secrets$file$copy'],
    );
  });

  Future<Map<String, String>> readAll() => _serial(_readAll);

  Future<Map<String, String>> _readAll() async {
    final cipher = _cipher;
    if (cipher == null) return const {};
    final all = <String, String>{};
    for (final row in await table.keys(_secrets)) {
      final value = await table.get(row);
      if (value is! Uint8List) continue;
      final file = row.substring(_secrets.length, row.lastIndexOf('.'));
      try {
        final entry = await cipher.open(file, value);
        all[entry.key] ??= entry.value as String;
      } on StoreDamaged {
        // Its other copy counts.
      }
    }
    return all;
  }

  Future<void> deleteAll() =>
      _serial(() => table.commit(deletePrefixes: [_secrets]));

  // ── Protection ────────────────────────────────────────────────────────────
  //
  // Browsers write to logs and tidy up later, so a deleted key can stay in
  // their files for a while. Turning protection on therefore never reuses a
  // key that once lay there: everything gets new ones, in one step.

  /// Makes a passkey and asks it for its secret. Call [protect] with the
  /// answer. Throws [PasskeyFailure].
  ///
  /// Safari may want a second tap between making and asking. Calling this
  /// again then goes on with the passkey that was already made.
  Future<PasskeyGrant> newPasskey() async {
    var (id, salt) = _halfMade ?? (null, StoreCipher.randomBytes(32));
    Uint8List? secret;
    if (id == null) (:id, :secret) = await passkeys.create(salt);
    try {
      secret ??= await passkeys.secret(id, salt);
    } on PasskeyFailure catch (failure) {
      if (failure.problem == PasskeyProblem.cancelled) {
        _halfMade = (id, salt);
      } else {
        _halfMade = null;
        await passkeys.forget(id);
      }
      rethrow;
    }
    _halfMade = null;
    return PasskeyGrant._(id, salt, _passkeyKey(secret));
  }

  (Uint8List?, Uint8List)? _halfMade;

  /// Asks the passkey in use, so it keeps working under a new passphrase.
  Future<PasskeyGrant> currentPasskey() async => (await _askPasskey()).grant;

  /// Locks everything with [phrase], and [passkey] if there is one.
  ///
  /// [others] makes the rows that change with it: the records, under the new
  /// store key it is given. All of it is one step.
  Future<void> protect(
    String phrase, {
    PasskeyGrant? passkey,
    required String storeKeyName,
    required Future<Map<String, Object>> Function(String storeKey) others,
    required List<String> replaces,
  }) => _serial(() async {
    final secrets = {...await _readAll()};
    final storeKey = base64.encode(StoreCipher.generateKey());
    secrets[storeKeyName] = storeKey;
    final key = StoreCipher.generateKey();
    final cipher = StoreCipher(key);

    final salt = StoreCipher.randomBytes(16);
    final fromPhrase = await deriveArgon2id(phrase, salt, cost: phraseCost);
    final slot = {
      'memory': phraseCost.memory,
      'iterations': phraseCost.iterations,
      'parallelism': phraseCost.parallelism,
      'salt': base64.encode(salt),
      ...await _wrap(fromPhrase, key, _phrase),
    };
    final passkeySlot = passkey == null
        ? null
        : {
            'id': base64.encode(passkey.id),
            'salt': base64.encode(passkey.salt),
            ...await _wrap(passkey._key, key, _passkey),
          };
    // What is about to be the only way in has to work.
    if (!_same(await _unwrap(fromPhrase, slot, _phrase), key) ||
        passkeySlot != null &&
            !_same(await _unwrap(passkey!._key, passkeySlot, _passkey), key)) {
      throw StateError('The new lock does not open');
    }

    await table.commit(
      deletePrefixes: [root, ...replaces],
      put: {
        for (final copy in _copies) ...{
          '$_phrase$copy': _encode(slot),
          if (passkeySlot != null) '$_passkey$copy': _encode(passkeySlot),
        },
        ...await _secretRows(cipher, secrets),
        ...await others(storeKey),
      },
    );
    _hasPhrase = true;
    _hasPasskey = passkey != null;
    _use(key);
  });

  /// Adds a passkey beside the passphrase that is already there.
  Future<void> addPasskey(PasskeyGrant passkey) => _serial(() async {
    if (!_hasPhrase) throw StateError('A passphrase comes first');
    final slot = _encode({
      'id': base64.encode(passkey.id),
      'salt': base64.encode(passkey.salt),
      ...await _wrap(passkey._key, _rootKey!, _passkey),
    });
    await table.commit(
      put: {for (final copy in _copies) '$_passkey$copy': slot},
    );
    _hasPasskey = true;
  });

  Future<void> removePasskey() async {
    final id = await passkeyId();
    await _serial(() => table.commit(deletePrefixes: [_passkey]));
    _hasPasskey = false;
    if (id != null) await passkeys.forget(id);
  }

  Future<Uint8List?> passkeyId() async {
    for (final copy in _copies) {
      try {
        return _bytes(_decode(await table.get('$_passkey$copy'))['id']);
      } catch (_) {
        continue;
      }
    }
    return null;
  }

  /// Back to opening by itself.
  Future<void> unprotect() async {
    final id = await passkeyId();
    await _serial(() async {
      await table.commit(
        deletePrefixes: [_phrase, _passkey],
        put: await _deviceRows(_rootKey!),
      );
      _hasPhrase = _hasPasskey = false;
    });
    if (id != null) await passkeys.forget(id);
  }

  // ── Wrapping ──────────────────────────────────────────────────────────────

  Future<Map<String, Object>> _deviceRows(Uint8List root) async {
    final rows = <String, Object>{};
    for (final copy in _copies) {
      final key = await deviceKeys.create();
      rows['$_device$copy.key'] = key;
      rows['$_device$copy'] = await deviceKeys.wrap(key, root);
    }
    return rows;
  }

  /// A key of our own from the passkey's secret, so the secret itself is
  /// never used for encryption directly.
  static Uint8List _passkeyKey(Uint8List secret) => Uint8List.fromList(
    crypto.Hmac(crypto.sha256, secret)
        .convert(utf8.encode('cyclecare passkey wrap v1'))
        .bytes,
  );

  static Future<Map<String, String>> _wrap(
    List<int> key,
    Uint8List clear,
    String purpose,
  ) async {
    final nonce = StoreCipher.randomBytes(12);
    return {
      'nonce': base64.encode(nonce),
      'data': base64.encode(
        await aesSeal(key, nonce, clear, utf8.encode(purpose)),
      ),
    };
  }

  static Future<Uint8List> _unwrap(
    List<int> key,
    Map<String, Object?> slot,
    String purpose,
  ) async => Uint8List.fromList(
    await aesOpen(
      key,
      _bytes(slot['nonce']),
      _bytes(slot['data']),
      utf8.encode(purpose),
    ),
  );

  static Uint8List _encode(Map<String, Object?> slot) =>
      utf8.encode(jsonEncode(slot));

  static Map<String, Object?> _decode(Object? row) =>
      jsonDecode(utf8.decode(row! as Uint8List)) as Map<String, Object?>;

  static Uint8List _bytes(Object? text) => base64.decode(text! as String);

  static bool _same(List<int> a, List<int>? b) {
    if (b == null || a.length != b.length) return false;
    var difference = 0;
    for (var i = 0; i < a.length; i++) {
      difference |= a[i] ^ b[i];
    }
    return difference == 0;
  }
}
