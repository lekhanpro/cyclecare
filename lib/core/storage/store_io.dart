import 'dart:io';
import 'dart:typed_data';

/// The disk operations the encrypted store is allowed to use.
///
/// Kept behind one small class so tests can stop the app after any single
/// operation and prove that nothing is lost.
class StoreIo {
  const StoreIo();

  Future<void> createDir(String path) async {
    await Directory(path).create(recursive: true);
  }

  Future<bool> dirExists(String path) async => Directory(path).existsSync();

  Future<bool> exists(String path) async => File(path).existsSync();

  /// Names of the files directly inside [dir]. Empty when it does not exist.
  Future<List<String>> list(String dir) async {
    final directory = Directory(dir);
    if (!directory.existsSync()) return const [];
    return [
      await for (final entity in directory.list(followLinks: false))
        if (entity is File) entity.uri.pathSegments.last,
    ];
  }

  /// Names of the directories directly inside [dir].
  Future<List<String>> listDirs(String dir) async {
    final directory = Directory(dir);
    if (!directory.existsSync()) return const [];
    return [
      await for (final entity in directory.list(followLinks: false))
        if (entity is Directory)
          entity.path.split(Platform.pathSeparator).last,
    ];
  }

  Future<Uint8List> read(String path) => File(path).readAsBytes();

  /// Writes and waits until the bytes are on the disk, not only in a buffer.
  Future<void> write(String path, Uint8List bytes) async {
    final file = await File(path).open(mode: FileMode.writeOnly);
    try {
      await file.writeFrom(bytes);
      await file.flush();
    } finally {
      await file.close();
    }
  }

  /// Replaces [to] in one step when it exists.
  Future<void> rename(String from, String to) async {
    await File(from).rename(to);
  }

  /// Puts [bytes] in [target] and keeps what was there as [previous], so that
  /// one of the two is complete at every moment. [temporary] is a free name
  /// in the same directory.
  Future<void> replace({
    required String target,
    required String previous,
    required String temporary,
    required Uint8List bytes,
  }) async {
    try {
      await write(temporary, bytes);
      if (await exists(target)) await rename(target, previous);
      await rename(temporary, target);
    } catch (_) {
      try {
        await delete(temporary);
      } catch (_) {
        // Swept up on the next start.
      }
      rethrow;
    }
  }

  Future<void> renameDir(String from, String to) async {
    await Directory(from).rename(to);
  }

  /// Deletes a file. Missing files are fine.
  Future<void> delete(String path) async {
    try {
      await File(path).delete();
    } on PathNotFoundException {
      // Already gone, which is what was asked for.
    }
  }

  Future<void> deleteDir(String path) async {
    final directory = Directory(path);
    if (directory.existsSync()) await directory.delete(recursive: true);
  }
}
