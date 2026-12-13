import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/app_settings_provider.dart';
import 'privacy_screen_bridge.dart';

/// The bridge [PrivacyScreenSync] applies through. Overridden in tests.
final privacyScreenBridgeProvider =
    Provider<PrivacyScreenBridge>((_) => const PrivacyScreenBridge());

/// Applies the Settings "Privacy mode" switch to the app window.
///
/// On Android that sets or clears FLAG_SECURE, which blanks CycleCare's card
/// in the recent-apps switcher and blocks screenshots. The flag is applied as
/// soon as the saved setting is read and every time it changes; nothing is
/// sent while the setting is still loading. Renders [child] unchanged.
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
    ref.listenManual<AsyncValue<AppSettings>>(
      appSettingsProvider,
      (_, next) => _apply(next.valueOrNull?.privacyMode),
      fireImmediately: true,
    );
  }

  void _apply(bool? secure) {
    if (secure == null || secure == _applied) return;
    _applied = secure;
    ref.read(privacyScreenBridgeProvider).setSecure(secure);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
