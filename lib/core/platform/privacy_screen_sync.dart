import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/settings/application/app_lock_controller.dart';
import '../providers/app_settings_provider.dart';
import 'privacy_screen_bridge.dart';

/// The bridge [PrivacyScreenSync] applies through. Overridden in tests.
final privacyScreenBridgeProvider =
    Provider<PrivacyScreenBridge>((_) => const PrivacyScreenBridge());

/// Keeps CycleCare out of screenshots and the recent-apps preview while
/// "Hide in recent apps" or the app lock is on.
///
/// On Android that sets or clears FLAG_SECURE. A lock without it would still
/// leave the last screen readable in the recent-apps list. An app lock that
/// cannot be read counts as on. Nothing is sent while the saved choices are
/// still loading. Renders [child] unchanged.
class PrivacyScreenSync extends ConsumerStatefulWidget {
  const PrivacyScreenSync({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<PrivacyScreenSync> createState() => _PrivacyScreenSyncState();
}

class _PrivacyScreenSyncState extends ConsumerState<PrivacyScreenSync> {
  /// What was last sent. Null until the first loaded value, which is always
  /// sent so the window matches the saved choice even after a hot restart.
  bool? _applied;

  @override
  void initState() {
    super.initState();
    ref.listenManual(appSettingsProvider, (_, __) => _apply());
    ref.listenManual(lockStatusProvider, (_, __) => _apply());
    _apply();
  }

  void _apply() {
    final settings = ref.read(appSettingsProvider).valueOrNull;
    final lock = ref.read(lockStatusProvider);
    final locked = lock.valueOrNull?.enabled ?? (lock.hasError ? true : null);
    final bool secure;
    if (settings?.privacyMode == true || locked == true) {
      secure = true;
    } else if (settings == null || locked == null) {
      return;
    } else {
      secure = false;
    }
    if (secure == _applied) return;
    _applied = secure;
    ref.read(privacyScreenBridgeProvider).setSecure(secure);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
