import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/partner_api.dart';
import '../data/partner_repository.dart';
import '../data/partner_storage.dart';
import 'partner_reminder.dart';

final _erasing = ValueNotifier<Future<void>?>(null);

/// Completes once no erase is running. Providers wait for it before reading
/// storage, so they cannot load what is about to be removed.
Future<void> partnerEraseSettled() => _erasing.value ?? Future.value();

/// Makes a provider start again from empty storage when an erase begins.
void rebuildAfterErase(Ref ref) {
  void rebuild() {
    if (_erasing.value != null) ref.invalidateSelf();
  }

  _erasing.addListener(rebuild);
  ref.onDispose(() => _erasing.removeListener(rebuild));
}

/// Removes everything partner sharing holds, here and on the server.
///
/// The server is asked first, for at most ten seconds, because only this phone
/// can prove the data is its own. If that fails the phone is wiped anyway, and
/// just the anonymous identity is kept to delete the rest at the next chance
/// (see [finishPartnerErase]). Never throws for a server problem.
Future<void> erasePartnerData({
  @visibleForTesting PartnerRepository? repository,
  @visibleForTesting PartnerStorage storage = const DevicePartnerStorage(),
}) async {
  final done = Completer<void>();
  // Closes the live repository: from here on nothing it does is saved.
  _erasing.value = done.future;
  try {
    final unfinished = await _deleteOnServer(
      repository ?? PartnerRepository(storage: storage),
    );
    for (final key in PartnerKeys.preferences) {
      await storage.delete(key);
    }
    try {
      for (final key in PartnerKeys.secure) {
        await storage.deleteSecret(key);
      }
      if (unfinished != null) {
        await storage.writeSecret(
          PartnerKeys.eraseLater,
          jsonEncode(unfinished),
        );
      }
    } on Exception {
      // A phone without a working keystore never had anything in it.
    }
    await PartnerReminders().cancel();
  } finally {
    done.complete();
    _erasing.value = null;
  }
}

/// The identity still to be deleted, or null when there is none left.
Future<Map<String, dynamic>?> _deleteOnServer(PartnerRepository server) async {
  if (!server.available) return null;
  try {
    await server.api.load();
    if (!server.api.signedIn) return null;
    await server.deleteIdentity().timeout(const Duration(seconds: 10));
    return null;
  } on PartnerSyncException catch (e) {
    return e.identityLost ? null : server.api.session;
  } on TimeoutException {
    return server.api.session;
  } on Exception {
    // Unreadable secure storage: nothing here can prove ownership any more.
    return null;
  } finally {
    server.close();
  }
}

/// Deletes server data left behind by an erase that happened offline. Called
/// when the app starts and when it comes back to the front.
Future<void> finishPartnerErase({
  @visibleForTesting PartnerRepository? repository,
  PartnerStorage storage = const DevicePartnerStorage(),
}) async {
  // Its own slot, so a new identity made since the erase is never touched.
  final server =
      repository ??
      PartnerRepository(storage: storage, sessionKey: PartnerKeys.eraseLater);
  try {
    if (!server.available) return;
    await server.api.load();
    if (!server.api.signedIn) return;
    try {
      await server.deleteIdentity();
    } on PartnerSyncException catch (e) {
      if (!e.identityLost) return;
    }
    await storage.deleteSecret(PartnerKeys.eraseLater);
  } catch (_) {
    // Tried again next time.
  } finally {
    server.close();
  }
}
