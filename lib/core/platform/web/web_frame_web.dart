import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:web/web.dart' as web;

import 'web_history.dart';

const _hostsKey = 'cc-web-hosts';
const _lookKey = 'cc-web-look';

bool Function() _canGoBack = () => false;

set webCanGoBack(bool Function() value) => _canGoBack = value;

bool get webVibrates =>
    web.window.navigator.has('vibrate') && !webIsApple;

bool get webIsApple =>
    web.window.navigator.vendor.startsWith('Apple');

String get webUserAgent => web.window.navigator.userAgent;

/// Opened from the home screen, without the bars of a browser.
bool get webIsStandalone =>
    web.window.matchMedia('(display-mode: standalone)').matches ||
    (web.window.navigator['standalone'].dartify() == true);

/// What flutter_bootstrap.js read when it set the policy of this page.
String _hostsAtStart = '';

String _savedHosts() {
  try {
    return web.window.localStorage.getItem(_hostsKey) ?? '';
  } catch (_) {
    return '';
  }
}

bool webMayReach(String host) => _hostsAtStart.split(' ').contains(host);

void startWebFrame() {
  _hostsAtStart = _savedHosts();
  setUrlStrategy(QuietHistory());
  _drawAgainWhenLost();
  // The app has its own swipe back, with both pages under the finger. Safari's
  // would run at the same time and show a picture of the page as it was.
  web.window.addEventListener(
    'touchstart',
    ((web.TouchEvent event) {
      final touch = event.touches.item(0);
      if (touch == null || event.touches.length > 1 || !event.cancelable) {
        return;
      }
      final edge =
          touch.clientX < 28 || touch.clientX > web.window.innerWidth - 28;
      if (edge && (webIsStandalone || _canGoBack())) event.preventDefault();
    }).toJS,
    web.AddEventListenerOptions(passive: false, capture: true),
  );
}

/// Draws the page again when the browser took its picture away: at once, and
/// a little later, because the new surface may need a moment. Coming back from
/// another app counts too, which is when a phone has usually done it.
void _drawAgainWhenLost() {
  final again = ((web.Event _) {
    if (web.document.hidden) return;
    for (final wait in const [0, 150, 600, 1500]) {
      Timer(
        Duration(milliseconds: wait),
        () => WidgetsBinding.instance.scheduleForcedFrame(),
      );
    }
  }).toJS;
  web.window.addEventListener('cc-surface-lost', again);
  web.document.addEventListener('visibilitychange', again);
}

void rememberWebLook(String mode) {
  final root = web.document.documentElement as web.HTMLElement;
  try {
    if (mode == 'light' || mode == 'dark') {
      web.window.localStorage.setItem(_lookKey, mode);
      root.dataset['look'] = mode;
    } else {
      web.window.localStorage.removeItem(_lookKey);
      root.removeAttribute('data-look');
    }
  } catch (_) {
    // Storage is off: the start picture follows the phone.
  }
}

void paintWebBar(Color color) {
  final bar = web.document.getElementById('bar') as web.HTMLMetaElement?;
  final hex = (color.toARGB32() & 0xffffff).toRadixString(16).padLeft(6, '0');
  if (bar != null && bar.content != '#$hex') bar.content = '#$hex';
}

bool allowWebHosts(Iterable<String> hosts) {
  final next = ({...hosts}.toList()..sort()).join(' ');
  try {
    if (next.isEmpty) {
      web.window.localStorage.removeItem(_hostsKey);
    } else {
      web.window.localStorage.setItem(_hostsKey, next);
    }
    return !hosts.every(webMayReach);
  } catch (_) {
    return false;
  }
}

void restartWebPage() => web.window.location.reload();

/// Not a download on an iPhone: there the share sheet is the one way that
/// works from the home screen, and it offers the calendar for an .ics file.
Future<bool> openWebFile(String name, String type, String text) async {
  final file = web.File(
    [text.toJS].toJS,
    name,
    web.FilePropertyBag(type: type),
  );
  final data = web.ShareData(files: [file].toJS);
  final navigator = web.window.navigator;
  if (webIsApple &&
      navigator.maxTouchPoints > 0 &&
      navigator.has('canShare') &&
      navigator.canShare(data)) {
    try {
      await navigator.share(data).toDart;
      return true;
    } catch (error) {
      // AbortError: closed without choosing. Not a failure to work around.
      if ('$error'.contains('Abort')) return false;
    }
  }
  final url = web.URL.createObjectURL(file);
  final link = web.HTMLAnchorElement()
    ..href = url
    ..download = name;
  web.document.body!.append(link);
  link.click();
  link.remove();
  Timer(const Duration(minutes: 1), () => web.URL.revokeObjectURL(url));
  return true;
}

/// Tells Flutter what only the page knows: the edges a phone keeps for itself,
/// and whether the person asked for less motion or more contrast.
class WebFrame extends StatefulWidget {
  const WebFrame({super.key, required this.child});

  final Widget child;

  @override
  State<WebFrame> createState() => _WebFrameState();
}

class _WebFrameState extends State<WebFrame> with WidgetsBindingObserver {
  static final web.HTMLElement _ruler = () {
    final ruler = web.HTMLDivElement();
    ruler.style
      ..position = 'fixed'
      ..top = '0'
      ..visibility = 'hidden'
      ..pointerEvents = 'none'
      ..paddingTop = 'env(safe-area-inset-top)'
      ..paddingRight = 'env(safe-area-inset-right)'
      ..paddingBottom = 'env(safe-area-inset-bottom)'
      ..paddingLeft = 'env(safe-area-inset-left)';
    web.document.body!.append(ruler);
    return ruler;
  }();

  final _calm = web.window.matchMedia('(prefers-reduced-motion: reduce)');
  final _contrast = web.window.matchMedia('(prefers-contrast: more)');
  late final JSFunction _changed = ((web.Event _) => _read()).toJS;

  EdgeInsets _edges = EdgeInsets.zero;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _calm.addEventListener('change', _changed);
    _contrast.addEventListener('change', _changed);
    _edges = _measure();
    // Flutter rewrites the viewport line while it starts; the edges are known
    // once Safari has laid the page out again.
    WidgetsBinding.instance.addPostFrameCallback((_) => _read());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _calm.removeEventListener('change', _changed);
    _contrast.removeEventListener('change', _changed);
    super.dispose();
  }

  @override
  void didChangeMetrics() => _read();

  static EdgeInsets _measure() {
    final style = web.window.getComputedStyle(_ruler);
    double side(String name) =>
        double.tryParse(
          style.getPropertyValue('padding-$name').replaceAll('px', ''),
        ) ??
        0;
    return EdgeInsets.fromLTRB(
      side('left'),
      side('top'),
      side('right'),
      side('bottom'),
    );
  }

  void _read() {
    if (!mounted) return;
    setState(() => _edges = _measure());
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    // As on a phone: the keyboard covers the home bar, so what is under it
    // no longer counts as an edge.
    double left(double edge, double keyboard) => math.max(0, edge - keyboard);
    return MediaQuery(
      data: media.copyWith(
        viewPadding: _edges,
        padding: EdgeInsets.fromLTRB(
          _edges.left,
          _edges.top,
          _edges.right,
          left(_edges.bottom, media.viewInsets.bottom),
        ),
        disableAnimations: media.disableAnimations || _calm.matches,
        highContrast: media.highContrast || _contrast.matches,
      ),
      child: widget.child,
    );
  }
}
