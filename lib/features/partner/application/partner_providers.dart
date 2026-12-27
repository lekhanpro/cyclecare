import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/partner_config.dart';
import '../data/partner_inbox_repository.dart';
import '../data/partner_storage.dart';

/// The server this build talks to. Overridden in tests.
final partnerConfigProvider = Provider<PartnerServerConfig>(
  (_) => PartnerServerConfig.bundled,
);

final partnerStorageProvider = Provider<PartnerStorage>(
  (_) => const DevicePartnerStorage(),
);

/// Whether a snapshot somebody sent is kept on this phone. Read again each time a
/// page asks, since opening and deleting one happens elsewhere.
final partnerHasSnapshotProvider = FutureProvider.autoDispose<bool>((_) async {
  try {
    return (await PartnerInboxRepository().load()).isNotEmpty;
  } catch (_) {
    return false;
  }
});
