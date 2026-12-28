import 'package:flutter/foundation.dart';

import 'web/web_releases_stub.dart'
    if (dart.library.js_interop) 'web/web_releases_web.dart'
    as impl;

/// A version of the web app that lies ready on the device, checked and whole.
@immutable
class WebRelease {
  const WebRelease({
    required this.build,
    required this.version,
    this.changes = const [],
  });

  final String build;
  final String version;

  /// What is different, in words for people.
  final List<String> changes;
}

@immutable
class WebReleaseState {
  const WebReleaseState({
    this.kept = false,
    this.ready,
    this.agreed = false,
    this.refused = false,
  });

  /// The whole app is on this device, so it starts without a connection.
  final bool kept;

  /// Another version, waiting. Nothing uses it until the person agrees.
  final WebRelease? ready;
  final bool agreed;

  /// The person kept the old one. Settings still offers [ready].
  final bool refused;
}

/// The service worker (web/sw.js), which keeps the files of the web app and
/// never changes them by itself. Does nothing on a phone with the real app.
abstract class WebReleases {
  static final WebReleases instance = impl.createWebReleases();

  ValueListenable<WebReleaseState> get state;

  /// After the first picture: keeps this version, then looks for another one.
  Future<void> start();

  /// Looks again. False when the website could not be reached.
  Future<bool> look();

  /// Uses the waiting version from the next start on, or right [now].
  Future<void> agree({bool now = false});

  /// Keeps the version in use.
  Future<void> refuse();
}

class NoWebReleases implements WebReleases {
  const NoWebReleases();

  @override
  ValueListenable<WebReleaseState> get state =>
      const _Nothing();

  @override
  Future<void> start() async {}

  @override
  Future<bool> look() async => false;

  @override
  Future<void> agree({bool now = false}) async {}

  @override
  Future<void> refuse() async {}
}

class _Nothing implements ValueListenable<WebReleaseState> {
  const _Nothing();

  @override
  WebReleaseState get value => const WebReleaseState();

  @override
  void addListener(VoidCallback listener) {}

  @override
  void removeListener(VoidCallback listener) {}
}
