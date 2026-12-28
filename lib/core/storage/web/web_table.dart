import 'dart:typed_data';

import '../store_io.dart';

/// Another tab has taken over writing. Nothing was changed.
class NotTheWriter implements Exception {
  const NotTheWriter();

  @override
  String toString() => 'NotTheWriter';
}

/// The one table a browser keeps for CycleCare (IndexedDB). Tests use one in
/// memory that can die at any step.
///
/// Values are bytes, or a browser key that scripts cannot read out.
abstract interface class WebTable {
  Future<List<String>> keys(String prefix);
  Future<Object?> get(String key);

  /// Everything or nothing: when this throws, the table is as it was.
  /// Deletes come first, so a key can be in both.
  Future<void> commit({
    Map<String, Object> put = const {},
    List<String> delete = const [],
    List<String> deletePrefixes = const [],
  });
}

/// The encrypted store's files, kept as rows of a [WebTable].
///
/// The names and rules are the same as on a phone's disk. One thing is
/// better: [replace] is a single step here, so there is no moment with only
/// the earlier copy in place.
class WebStoreIo extends StoreIo {
  const WebStoreIo(this.table);

  final WebTable table;

  static String _under(String dir) => dir.endsWith('/') ? dir : '$dir/';

  /// Directories exist as soon as something is in them.
  @override
  Future<void> createDir(String path) async {}

  @override
  Future<bool> dirExists(String path) async =>
      (await table.keys(_under(path))).isNotEmpty;

  @override
  Future<bool> exists(String path) async => await table.get(path) != null;

  @override
  Future<List<String>> list(String dir) async {
    final start = _under(dir).length;
    return [
      for (final key in await table.keys(_under(dir)))
        if (!key.substring(start).contains('/')) key.substring(start),
    ];
  }

  @override
  Future<List<String>> listDirs(String dir) async {
    final start = _under(dir).length;
    return {
      for (final key in await table.keys(_under(dir)))
        if (key.substring(start).contains('/'))
          key.substring(start, key.indexOf('/', start)),
    }.toList();
  }

  @override
  Future<Uint8List> read(String path) async {
    final value = await table.get(path);
    if (value == null) throw StateError('Nothing at $path');
    // Something else in its place is damage, and the cipher says so.
    return value is Uint8List ? value : Uint8List(0);
  }

  @override
  Future<void> write(String path, Uint8List bytes) =>
      table.commit(put: {path: bytes});

  @override
  Future<void> rename(String from, String to) async =>
      table.commit(put: {to: await read(from)}, delete: [from]);

  @override
  Future<void> replace({
    required String target,
    required String previous,
    required String temporary,
    required Uint8List bytes,
  }) async {
    final before = await table.get(target);
    await table.commit(put: {previous: ?before, target: bytes});
  }

  @override
  Future<void> renameDir(String from, String to) async {
    final start = _under(from);
    await table.commit(
      put: {
        for (final key in await table.keys(start))
          '${_under(to)}${key.substring(start.length)}': await read(key),
      },
      deletePrefixes: [start],
    );
  }

  @override
  Future<void> delete(String path) => table.commit(delete: [path]);

  @override
  Future<void> deleteDir(String path) =>
      table.commit(deletePrefixes: [_under(path)]);
}
