import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'launch_routes.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Launch route bridge
//
// A process-level mailbox for routes that arrive from outside the Flutter UI:
//
//  * the intent that launched the activity (widget or launcher shortcut tap),
//  * later intents delivered to the running activity (`openRoute`),
//  * notification taps and the notification that launched the app,
//  * push messages carrying a `route`.
//
// The bridge only *holds* the latest allow-listed route. It never navigates:
// LaunchRouteListener sits beneath the app lock and takes the route once the
// app is unlocked, loaded and onboarded. Keeping the mailbox outside the widget
// tree is what lets a route survive the lock screen unmounting the app.
//
// Every platform call is safe off Android, in tests and when the native side
// is missing: failures are swallowed and simply mean "no route".
// ─────────────────────────────────────────────────────────────────────────────

class LaunchRouteBridge extends ChangeNotifier {
  LaunchRouteBridge({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel(channelName);

  /// The one bridge the app uses. Tests construct their own.
  static final LaunchRouteBridge instance = LaunchRouteBridge();

  static const String channelName = 'com.lekhanpro.cyclecare/launch';

  final MethodChannel _channel;
  Future<void>? _started;
  String? _pending;

  /// The route waiting to be opened, if any. Already allow-listed.
  String? get pending => _pending;

  /// Removes and returns the waiting route.
  String? take() {
    final route = _pending;
    _pending = null;
    return route;
  }

  /// Queues an allow-listed app route (one of [kLaunchRoutes]' values).
  /// The newest route wins: a person who tapped twice wants the last one.
  void offerRoute(String appRoute) {
    if (!kLaunchRoutes.containsValue(appRoute)) return;
    _pending = appRoute;
    notifyListeners();
  }

  /// Queues a launch URI string from an untrusted source. Ignores anything the
  /// allow-list rejects. Returns whether a route was queued.
  bool offerUri(String? raw) {
    final route = parseLaunchRouteString(raw);
    if (route == null) return false;
    offerRoute(route);
    return true;
  }

  /// Registers the `openRoute` handler and asks for the launch intent's route,
  /// once per process. Later calls return the same future.
  Future<void> start() => _started ??= _start();

  Future<void> _start() async {
    try {
      _channel.setMethodCallHandler(_handle);
    } catch (_) {
      // No binding yet (pure unit tests) — nothing can arrive anyway.
      return;
    }
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final initial = await _channel.invokeMethod<String>('getInitialRoute');
      offerUri(initial);
    } on MissingPluginException {
      // Not running inside MainActivity (tests, other embedders).
    } on PlatformException {
      // The native side refused; there is simply no launch route.
    }
  }

  Future<Object?> _handle(MethodCall call) async {
    if (call.method == 'openRoute') {
      final args = call.arguments;
      return offerUri(args is String ? args : null);
    }
    throw MissingPluginException('Unknown launch method ${call.method}');
  }

  @visibleForTesting
  void resetForTest() {
    _pending = null;
    _started = null;
  }
}
