import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

// Part of Flutter's own web plugins, and always resolved with them.
// ignore: depend_on_referenced_packages
import 'package:web/web.dart' as web;

import '../../platform/web_place.dart';
import '../store_cipher.dart';
import 'web_host.dart';
import 'web_table.dart';
import 'web_vault.dart';

WebHost? openWebHost() => BrowserHost();

class BrowserHost implements WebHost {
  BrowserHost({String database = 'cyclecare'}) : table = IdbTable(database);

  static const String _keptKey = 'cyclecare-kept';
  static const String _lockName = 'cyclecare-writer';

  @override
  final IdbTable table;

  @override
  final DeviceKeys deviceKeys = const _BrowserKeys();

  @override
  final Passkeys passkeys = const _BrowserPasskeys();

  @override
  late final WebPlace place = _readPlace();

  static WebPlace _readPlace() {
    final navigator = web.window.navigator;
    final installed =
        (navigator as JSObject)['standalone'].dartify() == true ||
        web.window.matchMedia('(display-mode: standalone)').matches;
    return WebPlace.read(
      userAgent: navigator.userAgent,
      touchPoints: navigator.maxTouchPoints,
      installed: installed,
      canKeep:
          web.window.isSecureContext &&
          (web.window.crypto as JSObject)['subtle'] != null &&
          globalContext['indexedDB'] != null,
    );
  }

  // ── One writing tab ───────────────────────────────────────────────────────

  Future<void> Function()? _onAsked;
  void Function()? _onLost;
  Completer<void>? _holding;
  web.BroadcastChannel? _channel;

  @override
  set onAsked(Future<void> Function() handler) => _onAsked = handler;

  @override
  set onLost(void Function() handler) {
    _onLost = handler;
    table.onFenced = _lose;
  }

  void _lose() {
    final holding = _holding;
    if (holding == null) return;
    _holding = null;
    if (!holding.isCompleted) holding.complete();
    table.giveUp();
    _onLost?.call();
  }

  @override
  Future<bool> claim({bool takeOver = false}) async {
    if (_holding != null) return true;
    if ((web.window.navigator as JSObject)['locks'] != null) {
      final bool got;
      if (!takeOver) {
        got = await _request(JSObject()..['ifAvailable'] = true.toJS);
      } else {
        // The other tab finishes what it is saving. One that does not answer,
        // because the browser put it to sleep, is overruled.
        _talk().postMessage('release'.toJS);
        final patience = web.AbortController();
        final timer = Timer(const Duration(seconds: 3), () => patience.abort());
        final asked = await _request(
          JSObject()..['signal'] = patience.signal as JSObject,
        );
        timer.cancel();
        got = asked || await _request(JSObject()..['steal'] = true.toJS);
      }
      if (!got) return false;
    } else {
      // An older browser. The row in the table still stops the other tab.
      _holding = Completer<void>();
    }
    _talk();
    await table.takeOver();
    return true;
  }

  Future<bool> _request(JSObject options) {
    final answer = Completer<bool>();
    final holding = Completer<void>();
    final request = web.window.navigator.locks.request(
      _lockName,
      options,
      ((JSAny? lock) {
        if (lock == null) {
          answer.complete(false);
          return Future<void>.value().toJS;
        }
        _holding = holding;
        answer.complete(true);
        return holding.future.toJS;
      }).toJS,
    );
    // Ends when it is let go, given up on, or taken by another tab.
    request.toDart.then((_) {}, onError: (Object _) {
      if (!answer.isCompleted) {
        answer.complete(false);
      } else if (identical(_holding, holding)) {
        _lose();
      }
    });
    return answer.future;
  }

  web.BroadcastChannel _talk() => _channel ??=
      web.BroadcastChannel(_lockName)
        ..onmessage = ((web.MessageEvent event) {
          if (_holding != null && event.data.dartify() == 'release') {
            unawaited(
              Future.sync(() => _onAsked?.call()).whenComplete(_lose),
            );
          }
        }).toJS;

  // ── Staying alive ─────────────────────────────────────────────────────────

  static Future<bool?> _storage(String question) async {
    try {
      final storage =
          (web.window.navigator as JSObject)['storage'] as JSObject?;
      if (storage == null || !storage.has(question)) return null;
      final answer = await storage
          .callMethod<JSPromise<JSAny?>>(question.toJS)
          .toDart;
      return answer.dartify() == true;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<bool?> promised() => _storage('persisted');

  @override
  Future<bool?> askPromise() => _storage('persist');

  @override
  bool get promiseNeedsTap =>
      web.window.navigator.userAgent.toLowerCase().contains('firefox');

  @override
  bool get keptBefore {
    try {
      return web.window.localStorage.getItem(_keptKey) != null;
    } catch (_) {
      return false;
    }
  }

  @override
  set keptBefore(bool value) {
    try {
      if (value) {
        web.window.localStorage.setItem(_keptKey, '1');
      } else {
        web.window.localStorage.removeItem(_keptKey);
      }
    } catch (_) {
      // Only a hint.
    }
  }

  // ── Erasing ───────────────────────────────────────────────────────────────

  @override
  Future<List<String>> wipe() async {
    final left = <String>[];
    Future<void> step(String name, Future<bool> Function() cleared) async {
      try {
        if (!await cleared()) left.add(name);
      } catch (_) {
        left.add(name);
      }
    }

    await step('Page storage', () async {
      web.window.localStorage.clear();
      web.window.sessionStorage.clear();
      return web.window.localStorage.length == 0 &&
          web.window.sessionStorage.length == 0;
    });
    if (globalContext['caches'] != null) {
      await step('Saved pages', () async {
        final caches = web.window.caches;
        Future<List<String>> names() async => [
          for (final name in (await caches.keys().toDart).toDart)
            if (!name.toDart.startsWith(programCachePrefix)) name.toDart,
        ];
        for (final name in await names()) {
          await caches.delete(name).toDart;
        }
        return (await names()).isEmpty;
      });
    }
    await step('Other databases', () async {
      for (final name in await _databases()) {
        if (name != table.name) await _deleteDatabase(name);
      }
      return (await _databases()).every((name) => name == table.name);
    });
    // Ours last. Where another tab still holds it open the browser waits with
    // this; it was emptied before, and is emptied again after.
    table.close();
    await _deleteDatabase(table.name);
    return left;
  }

  static Future<List<String>> _databases() async {
    final factory = web.window.indexedDB as JSObject;
    if (!factory.has('databases')) return const [];
    return [
      for (final info in (await web.window.indexedDB.databases().toDart).toDart)
        info.name,
    ];
  }

  static Future<void> _deleteDatabase(String name) {
    final done = Completer<void>();
    void finish() {
      if (!done.isCompleted) done.complete();
    }

    web.window.indexedDB.deleteDatabase(name)
      ..onsuccess = ((web.Event _) => finish()).toJS
      ..onerror = ((web.Event _) => finish()).toJS
      ..onblocked = ((web.Event _) => finish()).toJS;
    return done.future.timeout(const Duration(seconds: 5), onTimeout: () {});
  }

  @override
  void reload() => web.window.location.reload();
}

// ─────────────────────────────────────────────────────────────────────────────
// IndexedDB
// ─────────────────────────────────────────────────────────────────────────────

class IdbTable implements WebTable {
  IdbTable(this.name);

  final String name;

  static const String _rows = 'rows';
  static const String _writer = 'writer';
  static const Duration _patience = Duration(seconds: 15);

  /// Who may write. Checked inside every change, so a tab that was asleep
  /// while another took over cannot undo what that one saved.
  final String _me = base64Url.encode(StoreCipher.randomBytes(12));
  void Function()? onFenced;

  Future<web.IDBDatabase>? _database;

  Future<web.IDBDatabase> _open() => _database ??= () async {
    final done = Completer<web.IDBDatabase>();
    final request = web.window.indexedDB.open(name, 1);
    request
      ..onupgradeneeded = ((web.Event _) {
        (request.result as web.IDBDatabase).createObjectStore(_rows);
      }).toJS
      ..onerror = ((web.Event _) {
        if (!done.isCompleted) done.completeError(_failure(request.error));
      }).toJS
      ..onsuccess = ((web.Event _) {
        final database = request.result as web.IDBDatabase;
        if (done.isCompleted) return database.close();
        // Another tab wants to delete it, or the browser closed it.
        database.onversionchange = ((web.Event _) => close()).toJS;
        database.onclose = ((web.Event _) => _database = null).toJS;
        done.complete(database);
      }).toJS;
    try {
      return await done.future.timeout(_patience);
    } catch (_) {
      if (!done.isCompleted) done.completeError(StateError('Given up'));
      _database = null;
      rethrow;
    }
  }();

  void close() {
    _database?.then((database) => database.close(), onError: (Object _) {});
    _database = null;
  }

  static Object _failure(web.DOMException? error) =>
      StateError(error?.name ?? 'IndexedDB');

  /// Safari loses its connection now and then when the app was away. Each
  /// piece of [work] is one step that can be repeated, so once more is safe.
  Future<T> _tried<T>(Future<T> Function(web.IDBDatabase database) work) async {
    try {
      return await work(await _open()).timeout(_patience);
    } on NotTheWriter {
      rethrow;
    } catch (_) {
      close();
      return work(await _open()).timeout(_patience);
    }
  }

  Future<T> _read<T>(
    web.IDBRequest Function(web.IDBObjectStore rows) ask,
    T Function(JSAny? result) convert,
  ) => _tried((database) {
    final done = Completer<T>();
    final request = ask(
      database.transaction(_rows.toJS, 'readonly').objectStore(_rows),
    );
    request
      ..onsuccess = ((web.Event _) {
        try {
          done.complete(convert(request.result));
        } catch (error) {
          done.completeError(error);
        }
      }).toJS
      ..onerror = ((web.Event _) {
        done.completeError(_failure(request.error));
      }).toJS;
    return done.future;
  });

  static web.IDBKeyRange _range(String prefix) =>
      web.IDBKeyRange.bound(prefix.toJS, '$prefix￿'.toJS);

  @override
  Future<List<String>> keys(String prefix) => _read(
    (rows) => rows.getAllKeys(_range(prefix)),
    (result) => [
      for (final key in (result! as JSArray<JSString>).toDart) key.toDart,
    ],
  );

  @override
  Future<Object?> get(String key) => _read(
    (rows) => rows.get(key.toJS),
    (result) => result.isA<JSUint8Array>()
        ? Uint8List.fromList((result! as JSUint8Array).toDart)
        : result,
  );

  @override
  Future<void> commit({
    Map<String, Object> put = const {},
    List<String> delete = const [],
    List<String> deletePrefixes = const [],
  }) => _change((rows) {
    for (final prefix in deletePrefixes) {
      rows.delete(_range(prefix));
    }
    for (final key in delete) {
      rows.delete(key.toJS);
    }
    for (final MapEntry(:key, :value) in put.entries) {
      rows.put(
        // A copy, or the whole buffer behind a view would be stored too.
        value is Uint8List
            ? Uint8List.fromList(value).toJS
            : value as JSObject,
        key.toJS,
      );
    }
    rows.put(_me.toJS, _writer.toJS);
  });

  /// From here on only this tab can write.
  ///
  /// On a full disk even this small note may not fit. The records must open
  /// all the same, so the first change that does fit brings it along.
  Future<void> takeOver() async {
    _mine = true;
    _noted = false;
    try {
      await _change((rows) => rows.put(_me.toJS, _writer.toJS));
    } catch (_) {
      await keys(_writer);
    }
  }

  bool _mine = true;
  bool _noted = false;

  /// This tab has lost its place. Nothing is written until [takeOver].
  void giveUp() {
    _mine = false;
    close();
  }

  Future<void> _change(void Function(web.IDBObjectStore rows) work) async {
    if (!_mine) throw const NotTheWriter();
    try {
      await _tried((database) {
        final done = Completer<void>();
        Object? reason;
        final change = database.transaction(
          _rows.toJS,
          'readwrite',
          // Done means on the disk, not only on its way there.
          web.IDBTransactionOptions(durability: 'strict'),
        );
        change
          ..oncomplete = ((web.Event _) => done.complete()).toJS
          ..onabort = ((web.Event _) {
            done.completeError(reason ?? _failure(change.error));
          }).toJS;
        final rows = change.objectStore(_rows);
        void act() {
          try {
            work(rows);
          } catch (error) {
            reason = error;
            change.abort();
          }
        }

        if (!_noted) {
          act();
        } else {
          final writer = rows.get(_writer.toJS);
          writer.onsuccess = ((web.Event _) {
            final value = writer.result.dartify();
            // Missing after the database was deleted for an erase.
            if (value == null || value == _me) return act();
            reason = const NotTheWriter();
            change.abort();
          }).toJS;
        }
        return done.future;
      });
      _noted = true;
    } on NotTheWriter {
      onFenced?.call();
      rethrow;
    }
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Keys
// ─────────────────────────────────────────────────────────────────────────────

class _BrowserKeys implements DeviceKeys {
  const _BrowserKeys();

  static JSObject _algorithm(Uint8List nonce) => JSObject()
    ..['name'] = 'AES-GCM'.toJS
    ..['iv'] = Uint8List.fromList(nonce).toJS;

  @override
  Future<Object> create() async => (await web.window.crypto.subtle
      .generateKey(
        JSObject()
          ..['name'] = 'AES-GCM'.toJS
          ..['length'] = 256.toJS,
        false,
        ['encrypt'.toJS, 'decrypt'.toJS].toJS,
      )
      .toDart)!;

  @override
  Future<Uint8List> wrap(Object key, Uint8List clear) async {
    final nonce = StoreCipher.randomBytes(12);
    final sealed = await web.window.crypto.subtle
        .encrypt(
          _algorithm(nonce),
          key as web.CryptoKey,
          Uint8List.fromList(clear).toJS,
        )
        .toDart;
    return Uint8List.fromList([
      ...nonce,
      ...(sealed! as JSArrayBuffer).toDart.asUint8List(),
    ]);
  }

  @override
  Future<Uint8List> unwrap(Object key, Uint8List wrapped) async {
    final clear = await web.window.crypto.subtle
        .decrypt(
          _algorithm(wrapped.sublist(0, 12)),
          key as web.CryptoKey,
          wrapped.sublist(12).toJS,
        )
        .toDart;
    return (clear! as JSArrayBuffer).toDart.asUint8List();
  }
}

class _BrowserPasskeys implements Passkeys {
  const _BrowserPasskeys();

  static JSObject? get _type =>
      globalContext['PublicKeyCredential'] as JSObject?;

  static JSUint8Array _js(List<int> bytes) => Uint8List.fromList(bytes).toJS;

  @override
  Future<bool> get available async {
    final type = _type;
    const question = 'isUserVerifyingPlatformAuthenticatorAvailable';
    if (type == null || !type.has(question)) return false;
    try {
      final there = await type
          .callMethod<JSPromise<JSAny?>>(question.toJS)
          .toDart;
      if (there.dartify() != true) return false;
      if (type.has('getClientCapabilities')) {
        final can = await type
            .callMethod<JSPromise<JSObject>>('getClientCapabilities'.toJS)
            .toDart;
        // Only a clear no counts. Browsers that do not say are tried.
        if (can['extension:prf'].dartify() == false) return false;
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  static JSObject _prf(Uint8List salt) => JSObject()
    ..['prf'] = (JSObject()
      ..['eval'] = (JSObject()..['first'] = _js(salt)));

  static Uint8List? _secretOf(JSObject credential) {
    final results = credential.callMethod<JSObject>(
      'getClientExtensionResults'.toJS,
    );
    final prf = results['prf'] as JSObject?;
    final first = (prf?['results'] as JSObject?)?['first'];
    if (first == null) return null;
    final bytes = first.isA<JSArrayBuffer>()
        ? (first as JSArrayBuffer).toDart.asUint8List()
        : (first as JSUint8Array).toDart;
    return bytes.length == 32 ? Uint8List.fromList(bytes) : null;
  }

  static Future<JSObject> _ask(String method, JSObject options) async {
    final credentials =
        (web.window.navigator as JSObject)['credentials'] as JSObject?;
    if (credentials == null) {
      throw const PasskeyFailure(PasskeyProblem.unavailable);
    }
    try {
      final credential = await credentials
          .callMethod<JSPromise<JSObject?>>(
            method.toJS,
            JSObject()..['publicKey'] = options,
          )
          .toDart;
      if (credential != null) return credential;
    } catch (error) {
      final name = ((error as JSAny?) as JSObject?)?['name'].dartify();
      throw PasskeyFailure(
        name == 'NotAllowedError' || name == 'AbortError'
            ? PasskeyProblem.cancelled
            : PasskeyProblem.unavailable,
      );
    }
    throw const PasskeyFailure(PasskeyProblem.cancelled);
  }

  @override
  Future<({Uint8List id, Uint8List? secret})> create(Uint8List salt) async {
    JSObject kind(int algorithm) => JSObject()
      ..['type'] = 'public-key'.toJS
      ..['alg'] = algorithm.toJS;
    final credential = await _ask(
      'create',
      JSObject()
        ..['challenge'] = _js(StoreCipher.randomBytes(32))
        ..['rp'] = (JSObject()..['name'] = 'CycleCare'.toJS)
        ..['user'] = (JSObject()
          ..['id'] = _js(StoreCipher.randomBytes(16))
          ..['name'] = 'CycleCare'.toJS
          ..['displayName'] = 'CycleCare'.toJS)
        ..['pubKeyCredParams'] = [kind(-7), kind(-257)].toJS
        ..['authenticatorSelection'] = (JSObject()
          ..['authenticatorAttachment'] = 'platform'.toJS
          ..['residentKey'] = 'preferred'.toJS
          ..['userVerification'] = 'required'.toJS)
        ..['timeout'] = 60000.toJS
        ..['extensions'] = _prf(salt),
    );
    return (
      id: Uint8List.fromList(
        (credential['rawId']! as JSArrayBuffer).toDart.asUint8List(),
      ),
      secret: _secretOf(credential),
    );
  }

  @override
  Future<Uint8List> secret(Uint8List id, Uint8List salt) async {
    final credential = await _ask(
      'get',
      JSObject()
        ..['challenge'] = _js(StoreCipher.randomBytes(32))
        ..['allowCredentials'] = [
          JSObject()
            ..['type'] = 'public-key'.toJS
            ..['id'] = _js(id),
        ].toJS
        ..['userVerification'] = 'required'.toJS
        ..['timeout'] = 60000.toJS
        ..['extensions'] = _prf(salt),
    );
    return _secretOf(credential) ??
        (throw const PasskeyFailure(PasskeyProblem.noSecret));
  }

  @override
  Future<void> forget(Uint8List id) async {
    final type = _type;
    const signal = 'signalUnknownCredential';
    if (type == null || !type.has(signal)) return;
    try {
      await type
          .callMethod<JSPromise<JSAny?>>(
            signal.toJS,
            JSObject()
              ..['rpId'] = web.window.location.hostname.toJS
              ..['credentialId'] = base64Url
                  .encode(id)
                  .replaceAll('=', '')
                  .toJS,
          )
          .toDart;
    } catch (_) {
      // It stays in the password manager and opens nothing any more.
    }
  }
}
