import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/partner_config.dart';
import '../data/partner_storage.dart';

/// The server this build talks to. Overridden in tests.
final partnerConfigProvider = Provider<PartnerServerConfig>(
  (_) => PartnerServerConfig.bundled,
);

final partnerStorageProvider = Provider<PartnerStorage>(
  (_) => const DevicePartnerStorage(),
);
