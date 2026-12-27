import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../../../core/theme/glass_quality.dart' show GlassTier;
import '../../../widgets/glass.dart' show GlassPreferences;
import '../../../core/theme/app_motion.dart';
import 'room_physics.dart';

/// The one clock of a room. Flames and steam listen to [frame] from painters, so
/// a tick rebuilds nothing.
class RoomClock {
  final ValueNotifier<int> frame = ValueNotifier(0);
  final RoomWake wake = RoomWake();
  final List<void Function(double dt, double t)> _bodies = [];
  void Function()? _start;

  bool _ticking = false;

  /// Whether somebody was here a moment ago. False once the room begins to doze.
  /// What lives in the room and has a clock of its own rests with it. Runs on a
  /// timer, so that it also ends where nothing in the room moves.
  ValueListenable<bool> get awake => _awake;
  final ValueNotifier<bool> _awake = ValueNotifier(true);
  Timer? _doze;
  DateTime? _until;

  void _stir(double seconds) {
    final now = DateTime.now();
    final until = now.add(Duration(milliseconds: (seconds * 1000).round()));
    if (_doze != null && (_until?.isAfter(until) ?? false)) return;
    _until = until;
    _doze?.cancel();
    _doze = Timer(until.difference(now), () => _awake.value = false);
    _awake.value = true;
  }

  /// Whether a ticker runs. False at rest, whatever is on the page.
  bool get ticking => _ticking;

  double get time => wake.t;

  void add(void Function(double dt, double t) body) => _bodies.add(body);
  void remove(void Function(double dt, double t) body) => _bodies.remove(body);

  /// Somebody touched the room, or it has just opened.
  void poke([double seconds = RoomWake.afterTouch]) {
    _stir(seconds);
    wake.poke(seconds);
    _start?.call();
  }

  void _step(double dt) {
    var left = math.min(dt, 0.05);
    while (left > 0) {
      final step = math.min(left, roomStep);
      wake.step(step);
      for (final body in _bodies) {
        body(step * wake.rate, wake.t);
      }
      left -= step;
    }
    frame.value++;
  }
}

/// Runs a [RoomClock] while the room is in sight and awake: a few seconds after it
/// opens and after a touch, then not at all. Never under reduced motion, with a
/// screen reader, on a phone that measured too slow for glass, behind another
/// page, in the background or scrolled away.
class RoomLife extends StatefulWidget {
  const RoomLife({super.key, required this.child, this.inSight});

  final Widget child;

  /// False once the room is scrolled away. Null is always.
  final ValueNotifier<bool>? inSight;

  static RoomClock of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_LifeScope>()!.clock;

  static RoomClock? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_LifeScope>()?.clock;

  /// Whether the room holds still here, for good.
  static bool still(BuildContext context) =>
      Motion.of(context).reduced ||
      MediaQuery.accessibleNavigationOf(context) ||
      GlassPreferences.tierOf(context).index <= GlassTier.painted.index;

  @override
  State<RoomLife> createState() => _RoomLifeState();
}

class _RoomLifeState extends State<RoomLife>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  final RoomClock _clock = RoomClock();
  late final Ticker _ticker = createTicker(_tick);
  Duration _last = Duration.zero;
  bool _still = true;
  bool _covered = false;
  bool _front = true;
  bool _opened = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _clock._start = _follow;
    widget.inSight?.addListener(_follow);
  }

  @override
  void didUpdateWidget(RoomLife old) {
    super.didUpdateWidget(old);
    if (old.inSight == widget.inSight) return;
    old.inSight?.removeListener(_follow);
    widget.inSight?.addListener(_follow);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = RoomLife.still(context);
    _covered = !(ModalRoute.isCurrentOf(context) ?? true);
    if (!_opened) {
      _opened = true;
      _clock
        .._stir(RoomWake.afterOpen)
        ..wake.poke(RoomWake.afterOpen);
    }
    _follow();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _front = state == AppLifecycleState.resumed;
    _follow();
  }

  /// Starts or stops the ticker to fit.
  void _follow() {
    if (!mounted) return;
    final run =
        !_still &&
        !_covered &&
        _front &&
        (widget.inSight?.value ?? true) &&
        !_clock.wake.asleep;
    if (run == _ticker.isActive) return;
    if (run) {
      _last = Duration.zero;
      _ticker.start();
    } else {
      _ticker.stop();
    }
    _clock._ticking = run;
  }

  void _tick(Duration at) {
    final dt = (at - _last).inMicroseconds / 1e6;
    _last = at;
    _clock._step(dt);
    if (_clock.wake.asleep) _follow();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.inSight?.removeListener(_follow);
    _clock._start = null;
    _ticker.dispose();
    _clock._doze?.cancel();
    _clock._awake.dispose();
    _clock.frame.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _LifeScope(
    clock: _clock,
    child: Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) {
        _still ? _clock._stir(RoomWake.afterTouch) : _clock.poke();
      },
      child: widget.child,
    ),
  );
}

class _LifeScope extends InheritedWidget {
  const _LifeScope({required this.clock, required super.child});
  final RoomClock clock;

  @override
  bool updateShouldNotify(_LifeScope old) => clock != old.clock;
}
