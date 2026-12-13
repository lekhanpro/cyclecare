import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Home screen widget bridge
//
// Hands the pre-rendered widget snapshot (see HomeWidgetSnapshot) to the
// Android widget providers, and asks the launcher to pin a widget.
//
// The native side only stores the JSON and draws the entry for the local date;
// every word on the widget is decided in Dart, so discreet mode never leaves
// cycle text in native storage.
//
// All calls are no-ops off Android and report "not done" when the native side
// is missing (tests, other embedders) instead of throwing.
// ─────────────────────────────────────────────────────────────────────────────

/// Which widget to pin from inside the app.
enum HomeWidgetKind {
  /// 2x2 countdown.
  small,

  /// 4x2 overview with a "Log today" button.
  medium,
}

class HomeWidgetBridge {
  const HomeWidgetBridge({
    MethodChannel channel = const MethodChannel(channelName),
  }) : _channel = channel;

  static const String channelName = 'com.lekhanpro.cyclecare/home_widget';

  final MethodChannel _channel;

  bool get _android => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Stores [snapshotJson] natively and redraws every placed widget.
  /// Returns false when nothing was handed over.
  Future<bool> update(String snapshotJson) =>
      _call<bool>('update', snapshotJson).then((value) => value ?? false);

  /// Whether this device can host CycleCare widgets at all.
  Future<bool> isSupported() =>
      _call<bool>('isSupported').then((value) => value ?? false);

  /// Asks the launcher to pin [kind]. True means the launcher accepted the
  /// *request* and is showing its own confirmation; it does not mean the
  /// widget was placed. False on Android 7 and launchers without pinning.
  Future<bool> requestPin(HomeWidgetKind kind) =>
      _call<bool>('requestPin', kind.name).then((value) => value ?? false);

  Future<T?> _call<T>(String method, [Object? arguments]) async {
    if (!_android) return null;
    try {
      return await _channel.invokeMethod<T>(method, arguments);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }
}
