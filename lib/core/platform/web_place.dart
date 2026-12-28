/// Where the web version is running. Always null-free and safe to read in
/// tests; the browser fills it in at the start (web_host.dart).
enum WebDevice { iphone, ipad, mac, android, computer }

class WebPlace {
  const WebPlace({
    required this.device,
    this.installed = false,
    this.safari = false,
    this.canKeep = true,
  });

  final WebDevice device;

  /// Opened from the home screen or the Dock, not in a browser tab.
  final bool installed;

  /// Safari itself, or another browser that has to use its engine and rules.
  final bool safari;

  /// It has what the encrypted store needs.
  final bool canKeep;

  /// Reads a browser's own description. iPads call themselves Macs, but no
  /// Mac has a touch screen.
  factory WebPlace.read({
    required String userAgent,
    required int touchPoints,
    bool installed = false,
    bool canKeep = true,
  }) {
    final agent = userAgent.toLowerCase();
    final device = agent.contains('iphone') || agent.contains('ipod')
        ? WebDevice.iphone
        : agent.contains('ipad') ||
              agent.contains('macintosh') && touchPoints > 1
        ? WebDevice.ipad
        : agent.contains('android')
        ? WebDevice.android
        : agent.contains('macintosh')
        ? WebDevice.mac
        : WebDevice.computer;
    final apple =
        device == WebDevice.iphone ||
        device == WebDevice.ipad ||
        device == WebDevice.mac;
    final other = [
      'chrome',
      'chromium',
      'firefox',
      'edg/',
    ].any(agent.contains);
    return WebPlace(
      device: device,
      installed: installed,
      safari:
          device == WebDevice.iphone ||
          device == WebDevice.ipad ||
          apple && agent.contains('safari') && !other,
      canKeep: canKeep,
    );
  }

  /// Safari deletes what a page keeps after seven days without a visit,
  /// unless the page is on the home screen or in the Dock.
  bool get forgets => safari && !installed;
}

/// What is asked before records are kept here.
enum WebGateKind {
  /// Nothing can be started here: it goes on the home screen first.
  homeScreen,

  /// Safari on a Mac: the Dock or another browser is better, but they may.
  dock,

  /// There is a real app for this phone.
  androidApp,
}

WebGateKind? webGateFor(WebPlace place, {required bool hasRecords}) =>
    switch (place.device) {
      WebDevice.iphone || WebDevice.ipad when !place.installed =>
        WebGateKind.homeScreen,
      WebDevice.mac when place.forgets && !hasRecords => WebGateKind.dock,
      WebDevice.android when !place.installed && !hasRecords =>
        WebGateKind.androidApp,
      _ => null,
    };
