import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Privacy screen bridge
//
// Applies Android's FLAG_SECURE to the app window. While it is set the system
// shows a blank card in the recent-apps switcher and blocks screenshots and
// screen recording of CycleCare. This is what the "Privacy mode" switch in
// Settings promises.
//
// A no-op elsewhere: iOS has no equivalent window flag, and tests have no
// native side. Returns whether the platform confirmed the change.
// ─────────────────────────────────────────────────────────────────────────────

class PrivacyScreenBridge {
  const PrivacyScreenBridge({
    MethodChannel channel = const MethodChannel(channelName),
  }) : _channel = channel;

  static const String channelName = 'com.lekhanpro.cyclecare/privacy';

  final MethodChannel _channel;

  Future<bool> setSecure(bool secure) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      return await _channel.invokeMethod<bool>('setSecure', secure) ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}
