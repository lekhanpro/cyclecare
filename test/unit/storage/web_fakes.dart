import 'dart:typed_data';

import 'package:cyclecare/core/platform/web_place.dart';
import 'package:cyclecare/core/storage/apart.dart';
import 'package:cyclecare/core/storage/store_cipher.dart';
import 'package:cyclecare/core/storage/web/web_host.dart';
import 'package:cyclecare/core/storage/web/web_table.dart';
import 'package:cyclecare/core/storage/web/web_vault.dart';
// ignore: depend_on_referenced_packages
import 'package:flutter_secure_storage_platform_interface/flutter_secure_storage_platform_interface.dart';

import 'fakes.dart';

/// IndexedDB in memory: a change is there completely or not at all, and the
/// page can die before any step.
class FakeTable implements WebTable {
  FakeTable([KillSwitch? kill]) : kill = kill ?? KillSwitch();

  final Map<String, Object> rows = {};
  KillSwitch kill;
  bool full = false;

  @override
  Future<List<String>> keys(String prefix) async {
    kill.check();
    return [
      for (final key in rows.keys)
        if (key.startsWith(prefix)) key,
    ];
  }

  @override
  Future<Object?> get(String key) async {
    kill.check();
    final value = rows[key];
    return value is Uint8List ? Uint8List.fromList(value) : value;
  }

  @override
  Future<void> commit({
    Map<String, Object> put = const {},
    List<String> delete = const [],
    List<String> deletePrefixes = const [],
  }) async {
    kill.check();
    if (full && put.isNotEmpty) throw StateError('QuotaExceededError');
    rows
      ..removeWhere((key, _) => deletePrefixes.any(key.startsWith))
      ..removeWhere((key, _) => delete.contains(key))
      ..addAll(put);
  }

  /// Everything a copy of the browser's files would hold.
  String get readable => [
    for (final MapEntry(:key, :value) in rows.entries)
      '$key ${value is Uint8List ? String.fromCharCodes(value) : value}',
  ].join('\n');

  void flip(String key) {
    final bytes = Uint8List.fromList(rows[key]! as Uint8List);
    bytes[bytes.length ~/ 2] ^= 1;
    rows[key] = bytes;
  }
}

class FakeKeys implements DeviceKeys {
  @override
  Future<Object> create() async => _FakeKey(StoreCipher.generateKey());

  @override
  Future<Uint8List> wrap(Object key, Uint8List clear) async {
    final nonce = StoreCipher.randomBytes(12);
    return Uint8List.fromList([
      ...nonce,
      ...await aesSeal((key as _FakeKey).bytes, nonce, clear, const []),
    ]);
  }

  @override
  Future<Uint8List> unwrap(Object key, Uint8List wrapped) async =>
      Uint8List.fromList(
        await aesOpen(
          (key as _FakeKey).bytes,
          wrapped.sublist(0, 12),
          wrapped.sublist(12),
          const [],
        ),
      );
}

class _FakeKey {
  _FakeKey(this.bytes);

  final Uint8List bytes;
}

class FakePasskeys implements Passkeys {
  bool lost = false;
  bool cancels = false;
  bool withoutSecret = false;
  int made = 0;
  int forgotten = 0;

  @override
  Future<bool> get available async => true;

  @override
  Future<({Uint8List id, Uint8List? secret})> create(Uint8List salt) async {
    made++;
    return (id: Uint8List.fromList([made]), secret: null);
  }

  @override
  Future<Uint8List> secret(Uint8List id, Uint8List salt) async {
    if (lost || cancels) throw const PasskeyFailure(PasskeyProblem.cancelled);
    if (withoutSecret) throw const PasskeyFailure(PasskeyProblem.noSecret);
    return Uint8List.fromList([
      for (var i = 0; i < 32; i++) salt[i] ^ id.single,
    ]);
  }

  @override
  Future<void> forget(Uint8List id) async => forgotten++;
}

class FakeHost implements WebHost {
  FakeHost({
    FakeTable? table,
    this.place = const WebPlace(device: WebDevice.computer),
  }) : table = table ?? FakeTable();

  @override
  WebPlace place;

  @override
  final FakeTable table;

  @override
  final DeviceKeys deviceKeys = FakeKeys();

  @override
  final FakePasskeys passkeys = FakePasskeys();

  bool taken = false;
  bool? promise = false;
  int reloads = 0;
  List<String> stuck = const [];

  @override
  late Future<void> Function() onAsked;

  @override
  late void Function() onLost;

  @override
  Future<bool> claim({bool takeOver = false}) async => !taken || takeOver;

  @override
  Future<bool?> promised() async => promise;

  @override
  Future<bool?> askPromise() async => promise;

  @override
  bool promiseNeedsTap = false;

  @override
  bool keptBefore = false;

  @override
  Future<List<String>> wipe() async {
    table.kill.check();
    table.rows.clear();
    keptBefore = false;
    return stuck;
  }

  @override
  void reload() => reloads++;
}

/// What flutter_secure_storage left in localStorage.
class OldSecrets extends FlutterSecureStoragePlatform {
  OldSecrets([Map<String, String>? values]) : values = values ?? {};

  final Map<String, String> values;

  @override
  Future<bool> containsKey({
    required String key,
    required Map<String, String> options,
  }) async => values.containsKey(key);

  @override
  Future<void> delete({
    required String key,
    required Map<String, String> options,
  }) async => values.remove(key);

  @override
  Future<void> deleteAll({required Map<String, String> options}) async =>
      values.clear();

  @override
  Future<String?> read({
    required String key,
    required Map<String, String> options,
  }) async => values[key];

  @override
  Future<Map<String, String>> readAll({
    required Map<String, String> options,
  }) async => {...values};

  @override
  Future<void> write({
    required String key,
    required String value,
    required Map<String, String> options,
  }) async => values[key] = value;
}
