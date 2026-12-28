import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/platform/hand_out.dart';
import '../../system/domain/app_look.dart';
import 'full_backup.dart';

/// Moves backup files in and out of the app. Overridden in tests.
class BackupTransport {
  const BackupTransport();

  static const _mime = 'application/octet-stream';

  /// Opens the system "save as" dialog. False when it was closed.
  Future<bool> save(Uint8List bytes, String name) async => kIsWeb
      ? HandOut.file(bytes, name: name, mime: _mime)
      : await FilePicker.saveFile(fileName: name, bytes: bytes) != null;

  /// Opens the share sheet. False when the person closed it.
  Future<bool> share(Uint8List bytes, String name, {Rect? origin}) async {
    if (kIsWeb) return HandOut.file(bytes, name: name, mime: _mime);
    await deleteLeftovers();
    final directory = await _shareDir();
    await directory.create(recursive: true);
    final file = File('${directory.path}/$name');
    await file.writeAsBytes(bytes, flush: true);
    final result = await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile(file.path, mimeType: _mime, name: name),
        ],
        fileNameOverrides: [name],
        subject: '${CurrentLook.value.appName} backup',
        sharePositionOrigin: origin,
      ),
    );
    return result.status != ShareResultStatus.dismissed;
  }

  /// Lets the person choose a file. Null when they closed the dialog.
  Future<Uint8List?> pick() async {
    // A browser hands over the contents, never a place on the phone.
    if (kIsWeb) return (await FilePicker.pickFile())?.readAsBytes();
    final path = (await FilePicker.pickFile())?.path;
    if (path == null) return null;
    final file = File(path);
    try {
      // One byte over the limit is enough for the reader to refuse it.
      final bytes = BytesBuilder(copy: false);
      await for (final part in file.openRead(0, FullBackup.maxBytes + 1)) {
        bytes.add(part);
      }
      return bytes.takeBytes();
    } finally {
      // The picker works on a copy in our cache. It holds health records.
      try {
        await FilePicker.clearTemporaryFiles();
      } catch (_) {
        // Removed with the cache at the latest.
      }
    }
  }

  static Future<Directory> _shareDir() async =>
      Directory('${(await getTemporaryDirectory()).path}/cyclecare_backup');

  /// Deletes files handed to the share sheet earlier. They cannot go right
  /// after sharing: the receiving app may still be reading them.
  static Future<void> deleteLeftovers() async {
    if (kIsWeb) return;
    try {
      final directory = await _shareDir();
      if (directory.existsSync()) await directory.delete(recursive: true);
    } catch (_) {
      // Best effort; the next start tries again.
    }
  }
}

final backupTransportProvider =
    Provider<BackupTransport>((_) => const BackupTransport());
