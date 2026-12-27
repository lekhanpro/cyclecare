import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// Holds a tab's page back until it is opened, or until the app has a quiet
/// moment to build it out of sight.
///
/// A tab's first frame shapes all its text and lays the whole page out. On a
/// slow phone that is several frames of work right under the finger. Built
/// ahead, the first tap on a tab is as quick as the second.
///
/// The tab's route has to exist for this to work before it is opened, so its
/// branch is marked `preload: TabGate.buildsAhead`. An empty gate costs nothing.
class TabGate extends StatefulWidget {
  const TabGate({super.key, required this.child});

  final Widget child;

  /// Tests build only the tabs they open.
  static bool get buildsAhead =>
      WidgetsBinding.instance is WidgetsFlutterBinding;

  @override
  State<TabGate> createState() => _TabGateState();
}

class _TabGateState extends State<TabGate> {
  bool _open = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The shell turns tickers off in every tab but the one in view.
    if (TickerMode.of(context)) {
      _open = true;
    } else if (!_open) {
      _QuietMoments.add(this);
    }
  }

  void _build() {
    if (mounted && !_open) setState(() => _open = true);
  }

  @override
  void dispose() {
    _QuietMoments.remove(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _open ? widget.child : const SizedBox.shrink();
}

/// Opens waiting gates one at a time, once the app has settled and nobody has
/// touched the screen for a moment.
abstract final class _QuietMoments {
  static const Duration _settle = Duration(seconds: 2);
  static const Duration _quiet = Duration(milliseconds: 900);

  static final List<_TabGateState> _waiting = [];
  static final Stopwatch _sinceTouch = Stopwatch();
  static Timer? _next;

  static void add(_TabGateState gate) {
    if (!TabGate.buildsAhead || _waiting.contains(gate)) return;
    if (_waiting.isEmpty) {
      GestureBinding.instance.pointerRouter.addGlobalRoute(_touched);
      _sinceTouch
        ..reset()
        ..start();
      _next = Timer(_settle, _openOne);
    }
    _waiting.add(gate);
  }

  static void remove(_TabGateState gate) {
    if (_waiting.remove(gate) && _waiting.isEmpty) _stop();
  }

  static void _touched(PointerEvent _) => _sinceTouch.reset();

  static void _openOne() {
    if (_waiting.isEmpty) return;
    if (_sinceTouch.elapsed < _quiet) {
      _next = Timer(_quiet, _openOne);
      return;
    }
    SchedulerBinding.instance.scheduleTask(() {
      if (_waiting.isEmpty) return;
      _waiting.removeAt(0)._build();
      if (_waiting.isEmpty) {
        _stop();
      } else {
        _next = Timer(_quiet, _openOne);
      }
    }, Priority.idle);
  }

  static void _stop() {
    _next?.cancel();
    _next = null;
    _sinceTouch.stop();
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_touched);
  }
}
