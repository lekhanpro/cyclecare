import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:flutter/foundation.dart';
import 'package:web/web.dart' as web;

import '../web_releases.dart';
import 'web_frame_web.dart';

WebReleases createWebReleases() => _ServiceWorker();

class _ServiceWorker implements WebReleases {
  final _state = ValueNotifier(const WebReleaseState());
  web.ServiceWorkerRegistration? _registration;
  DateTime? _looked;
  bool _started = false;

  static const _between = Duration(hours: 6);

  @override
  ValueListenable<WebReleaseState> get state => _state;

  /// Written into index.html by tool/web/build.py. Empty in a plain
  /// `flutter build web` or `flutter run`, which have no list of files.
  static String get _build =>
      (web.document.querySelector('meta[name=cyclecare-build]')
              as web.HTMLMetaElement?)
          ?.content ??
      '';

  /// In a tab of an iPhone the app only shows how to add it. What the home
  /// screen keeps is kept apart from the tab, so loading it here would load
  /// it twice.
  static bool get _tabOnPhone =>
      webIsApple &&
      web.window.navigator.maxTouchPoints > 0 &&
      !webIsStandalone;

  @override
  Future<void> start() async {
    if (_started ||
        _build.isEmpty ||
        _tabOnPhone ||
        !web.window.navigator.has('serviceWorker')) {
      return;
    }
    _started = true;
    try {
      final workers = web.window.navigator.serviceWorker;
      _registration = await workers
          .register(
            'sw.js'.toJS,
            web.RegistrationOptions(scope: './', updateViaCache: 'none'),
          )
          .toDart;
      await workers.ready.toDart;
      await _ask({'order': 'started', 'build': _build});
      web.document.addEventListener(
        'visibilitychange',
        ((web.Event _) {
          final looked = _looked;
          if (!web.document.hidden &&
              (looked == null ||
                  DateTime.now().difference(looked) > _between)) {
            unawaited(look());
          }
        }).toJS,
      );
      if (await look()) {
        // Now that it is kept, this page may use it too.
        await _ask({'order': 'started', 'build': _build});
      }
    } catch (_) {
      // Private windows refuse service workers. The app works, but only
      // with a connection.
    }
  }

  @override
  Future<bool> look() async {
    if (_registration == null) return false;
    try {
      await _ask({'order': 'look'});
      _looked = DateTime.now();
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<void> agree({bool now = false}) async {
    final ready = _state.value.ready;
    if (ready == null) return;
    await _ask({'order': 'agree', 'build': ready.build, 'leaving': now});
    if (now) restartWebPage();
  }

  @override
  Future<void> refuse() async {
    final ready = _state.value.ready;
    if (ready == null) return;
    await _ask({'order': 'refuse', 'build': ready.build});
  }

  Future<void> _ask(Map<String, Object?> order) async {
    final worker = _registration?.active;
    if (worker == null) throw StateError('No service worker');
    final channel = web.MessageChannel();
    final answer = Completer<Map<Object?, Object?>>();
    channel.port1.onmessage = ((web.MessageEvent event) {
      final data = event.data.dartify();
      if (answer.isCompleted) return;
      if (data is Map && data['answer'] is Map) {
        answer.complete(data['answer'] as Map<Object?, Object?>);
      } else {
        answer.completeError(StateError('${data is Map ? data['error'] : ''}'));
      }
    }).toJS;
    worker.postMessage(order.jsify(), [channel.port2].toJS);
    try {
      // Loading a whole version on a slow line takes a while.
      _show(await answer.future.timeout(const Duration(minutes: 10)));
    } finally {
      channel.port1.close();
    }
  }

  void _show(Map<Object?, Object?> report) {
    final ready = report['ready'];
    _state.value = WebReleaseState(
      kept: report['now'] != null,
      agreed: report['agreed'] == true,
      refused: report['refused'] == true,
      ready: ready is! Map
          ? null
          : WebRelease(
              build: '${ready['build']}',
              version: '${ready['version']}',
              changes: [
                for (final line in ready['changes'] as List? ?? const [])
                  '$line',
              ],
            ),
    );
  }
}
