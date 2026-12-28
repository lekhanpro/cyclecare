import 'dart:async';
import 'dart:js_interop';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:web/web.dart' as web;

// ─────────────────────────────────────────────────────────────────────────────
// Back, and an address bar that tells nothing
//
// Flutter would write every page into the address: `/app/#/birth-control`, and
// with it into the history of the browser, which anyone holding the phone can
// read. Here the address never changes and the title is always the same.
//
// Going back works as it does on Android: it closes what is on top, a sheet, a
// dialog or a page. For that a few entries lie in the history that all show
// the same address. Each back uses one up, and the next touch puts it back;
// browsers skip entries that were made without a touch.
// ─────────────────────────────────────────────────────────────────────────────

class QuietHistory extends UrlStrategy {
  QuietHistory() {
    final saved = _depthOf(web.window.history.state);
    _depth = saved ?? 0;
    web.window.history.replaceState(_entry(_depth), '', _address);
    web.window.addEventListener('popstate', _onPop.toJS);
    for (final touch in ['pointerup', 'keydown']) {
      web.window.addEventListener(
        touch,
        ((web.Event _) => _refill()).toJS,
        web.AddEventListenerOptions(capture: true, passive: true),
      );
    }
  }

  static const _spare = 3;

  /// The page itself, without whatever stood behind it.
  static final String _address = Uri.parse(web.document.baseURI).path;

  int _depth = 0;
  bool _leaving = false;

  /// What Flutter believes the entry holds. Kept here, not in the browser.
  Object? _state;

  static JSAny _entry(int depth) => {'cyclecare': depth}.jsify()!;

  static int? _depthOf(JSAny? state) {
    final value = state?.dartify();
    if (value is! Map) return null;
    final depth = value['cyclecare'];
    return depth is num ? depth.toInt() : null;
  }

  void _refill() {
    if (_leaving) return;
    while (_depth < _spare) {
      _depth++;
      web.window.history.pushState(_entry(_depth), '', _address);
    }
  }

  void _onPop(web.PopStateEvent event) {
    final depth = _depthOf(event.state);
    if (depth == null) {
      // Someone typed after the `#`. There is nothing to open there.
      web.window.history.replaceState(_entry(_depth), '', _address);
      return;
    }
    final back = depth < _depth;
    _depth = depth;
    if (!back || _leaving) return;
    // The same message Android's back button sends.
    const codec = JSONMethodCodec();
    ui.channelBuffers.push(
      'flutter/navigation',
      codec.encodeMethodCall(const MethodCall('popRoute')),
      (answer) {
        if (answer != null && codec.decodeEnvelope(answer) == false) _leave();
      },
    );
  }

  /// Nothing was left to close, so back means the page before this one.
  Future<void> _leave() async {
    _leaving = true;
    web.window.history.go(-_depth - 1);
    // On a home screen there is no page before, so we are still here.
    await Future<void>.delayed(const Duration(milliseconds: 400));
    _leaving = false;
  }

  @override
  String getPath() => '/';

  @override
  Object? getState() => _state;

  @override
  String prepareExternalUrl(String internalUrl) => _address;

  @override
  void pushState(Object? state, String title, String url) => _state = state;

  @override
  void replaceState(Object? state, String title, String url) => _state = state;

  @override
  ui.VoidCallback addPopStateListener(void Function(Object? state) fn) => () {};

  /// Flutter takes back its own entries this way, for example when the start
  /// gives way to the app. It has none.
  @override
  Future<void> go(int count) async {}
}
