import 'package:flutter/services.dart';

import 'platform_parts.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Privacy screen bridge
//
// Applies Android's FLAG_SECURE to the app window. While it is set the system
// shows a blank card in the recent-apps switcher and blocks screenshots and
// screen recording of CycleCare. It is on with the app lock, and with "Hide in
// recent apps" in Settings.
//
// On an iPhone it covers the app in the app switcher (AppDelegate.swift). iOS
// has no way to block screenshots, and the settings page says so.
//
// A no-op elsewhere, and in tests, which have no native side. Returns whether the platform confirmed the change.
// ─────────────────────────────────────────────────────────────────────────────

class PrivacyScreenBridge {
  const PrivacyScreenBridge({
    MethodChannel channel = const MethodChannel(channelName),
  }) : _channel = channel;

  static const String channelName = 'com.lekhanpro.cyclecare/privacy';

  final MethodChannel _channel;

  Future<bool> setSecure(bool secure) => _call('setSecure', secure, on: hasAndroidParts || isIphone);

  /// Passes the chosen appearance (`light`, `dark` or `system`) to Android 12
  /// and later, so the launch screen matches it.
  Future<bool> setNightMode(String mode) => _call('setNightMode', mode, on: hasAndroidParts);

  Future<bool> _call(
    String method,
    Object argument, {
    required bool on,
  }) async {
    if (!on) return false;
    try {
      return await _channel.invokeMethod<bool>(method, argument) ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }
}
