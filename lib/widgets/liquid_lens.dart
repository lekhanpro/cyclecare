import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';

import '../core/services/haptics.dart';
import '../core/theme/app_motion.dart';
import 'glass.dart';
import 'refractive_pane.dart';

// ─────────────────────────────────────────────────────────────────────────────
// The liquid lens
//
// The selection of a tab bar or a segmented control, the way iOS 26 does it.
// At rest it is a quiet pill lying in the control. Touched, it lifts out as a
// clear drop a little taller than the control, loses its colour, and shows the
// page, the bar's edge and the icons bending through it. It follows the finger
// a moment behind, squashes with speed, swells when it stops, and lands back as
// a pill.
//
//   LiquidTrack    slots, pill, lens, tapping and dragging
//   LensMotion     the movement, as numbers. No widgets, tested on its own
//   shaders/liquid_lens.frag   the optics
//
// Nothing here rebuilds while it moves. The lens reads the page only while it is
// lifted, so a control at rest costs what a painted pill costs. Where shaders
// cannot read the page (the frosted, painted and solid tiers) the same drop is
// painted instead.
//
// The movement is adapted from react-native-liquid-tabs, MIT, (c) 2026 Pranav,
// which fitted it to recordings of iOS 26. See THIRD_PARTY_NOTICES.md.
// ─────────────────────────────────────────────────────────────────────────────

/// A spring stepped by hand. Every number of the lens advances on one clock in
/// small equal steps, so it moves the same at 60 and at 120 frames a second and
/// carries on correctly through a dropped frame.
class _Spring {
  double value = 0;
  double speed = 0;
  double target = 0;

  void step(double seconds, double stiffness, double damping) {
    speed += (stiffness * (target - value) - damping * speed) * seconds;
    value += speed * seconds;
  }

  void jump(double to) {
    value = target = to;
    speed = 0;
  }

  bool get still => (value - target).abs() < 0.001 && speed.abs() < 0.01;
}

/// Where the lens is and what shape it has. Lengths are logical pixels in the
/// track's coordinates.
@immutable
class LensPose {
  const LensPose({
    required this.rect,
    required this.lift,
    required this.flat,
    required this.motion,
    required this.press,
  });

  final Rect rect;

  /// 0 lying in the control, 1 lifted out of it.
  final double lift;

  /// 0..1, squashed by speed.
  final double flat;

  /// 0..1, how fast it is going.
  final double motion;

  /// 0..1 while the control is held.
  final double press;
}

/// Says where a lens is, frame by frame. [LensMotion] does for a row of slots; a
/// knob does from its own springs (knob_lens.dart).
abstract interface class LensSource implements Listenable {
  LensPose get pose;
}

/// The movement of one lens.
class LensMotion extends ChangeNotifier implements LensSource {
  LensMotion(TickerProvider vsync) {
    _ticker = vsync.createTicker(_tick);
  }

  late final Ticker _ticker;
  Duration? _last;

  // Geometry, set by the track.
  List<double> _starts = const [];
  List<double> _widths = const [];
  double _pillHeight = 0;
  double _barHeight = 0;
  double _total = 0;

  // The middle of the lens, in logical pixels and seconds.
  double _x = 0;
  double _speed = 0;
  double _goal = 0;

  final _Spring _width = _Spring();
  final _Spring _lift = _Spring();
  final _Spring _widen = _Spring();
  final _Spring _press = _Spring();
  final _Spring _flat = _Spring();
  final _Spring _swell = _Spring();

  bool _held = false;
  bool _dragging = false;
  bool _landing = false;

  /// Seconds since the finger came down, and until the drop may narrow again.
  double _sincePress = 0;
  double _sinceLanding = 0;

  /// The slot the pill or the drop is over. The selected colour goes with it.
  final ValueNotifier<int> under = ValueNotifier(-1);

  /// Whether the drop has lifted out of the pill. A drop that refracts then
  /// colours the icons itself.
  final ValueNotifier<bool> lifted = ValueNotifier(false);

  // It trails a finger by about 50 ms, catches up when the finger stops and
  // swings a little way past the ends of the bar after a fast flick.
  static const double _follow = 27;

  // A tap is not a finger to keep up with: the drop is seen to travel.
  static const double _travel = 18;
  static const double _travelDamping = 0.82;
  static const double _followDamping = 0.7;
  static const double _endFollow = 80;
  static const double _endDamping = 0.5;
  static const double _endGive = 5;

  // How much bigger than the pill it is when lifted.
  static const double _growWidth = 22;
  static const double _growHeight = 0.145;

  // A touch lights the pill before the drop rises, and a tap stays up long
  // enough to be seen travelling.
  static const double _liftDelay = 0.04;
  static const double _leastUp = 0.22;
  static const double _landNear = 6;

  static const double _step = 0.004;
  static const double fastest = 2200;

  bool get isMoving => _ticker.isActive;
  double get speed => _speed;

  /// Tells the lens where the slots are. Moves it at once when it is at rest.
  void layout({
    required List<double> starts,
    required List<double> widths,
    required double pillHeight,
    required double barHeight,
    required int selected,
  }) {
    _starts = starts;
    _widths = widths;
    _pillHeight = pillHeight;
    _barHeight = barHeight;
    _total = widths.fold(0, (a, b) => a + b);
    if (_held || selected < 0 || selected >= widths.length) return;
    if (_ticker.isActive && _goalSlot == selected) {
      // On its way there already: only the destination moved.
      _aim(selected);
      return;
    }
    _place(selected);
  }

  int? _goalSlot;

  double _middle(int slot) => _starts[slot] + _widths[slot] / 2;

  void _aim(int slot) {
    _goalSlot = slot;
    _goal = _middle(slot);
    _width.target = _widths[slot];
  }

  void _place(int slot) {
    _aim(slot);
    _x = _goal;
    _speed = 0;
    _width.jump(_widths[slot]);
    for (final spring in [_lift, _widen, _press, _flat, _swell]) {
      spring.jump(0);
    }
    _landing = false;
    _finish();
  }

  /// Moves to [slot] without animating.
  void jumpTo(int slot) => _place(slot);

  /// A finger came down over [slot].
  void press(int slot) {
    _held = true;
    _dragging = false;
    _landing = false;
    _sincePress = _lift.value > 0.35 ? _liftDelay : 0;
    _press.target = 1;
    _aim(slot);
    _start();
  }

  /// The finger is at [x] and the lens is to be centred there.
  void drag(double x, int slot) {
    _held = true;
    _dragging = true;
    _goalSlot = slot;
    _width.target = _widths[slot];
    _goal = x.clamp(
      _middle(0) < _middle(_widths.length - 1)
          ? _middle(0)
          : _middle(_widths.length - 1),
      math.max(_middle(0), _middle(_widths.length - 1)),
    );
    _start();
  }

  /// Let go: travel to [slot] and lie down there.
  void release(int slot) {
    _held = false;
    _dragging = false;
    _landing = true;
    _sinceLanding = 0;
    _press.target = 0;
    _aim(slot);
    _start();
  }

  /// The selection changed without a finger: a link, a screen reader, a key.
  /// The pill slides there and stays in the bar.
  void settle(int slot) {
    if (_goalSlot == slot && (_held || _landing || !_ticker.isActive)) return;
    _aim(slot);
    _start();
  }

  void _start() {
    if (_ticker.isActive) return;
    _last = null;
    _ticker.start();
  }

  void _finish() {
    if (_ticker.isActive) _ticker.stop();
    _last = null;
    _tell();
    notifyListeners();
  }

  void _tick(Duration now) {
    final last = _last;
    _last = now;
    // The first tick has no time behind it. After a long frame the lens goes on
    // from where it was rather than leaping.
    final elapsed = last == null
        ? 0.008
        : ((now - last).inMicroseconds / 1e6).clamp(0.0, 0.048);
    advance(elapsed);
    if (_atRest) {
      _x = _goal;
      _speed = 0;
      _finish();
      return;
    }
    notifyListeners();
  }

  bool get _atRest =>
      !_held &&
      !_landing &&
      (_x - _goal).abs() < 0.05 &&
      _speed.abs() < 2 &&
      _lift.still &&
      _widen.still &&
      _press.still &&
      _flat.still &&
      _swell.still &&
      _width.still;

  /// Moves everything on by [seconds].
  @visibleForTesting
  void advance(double seconds) {
    if (_widths.isEmpty || seconds <= 0) return;
    final steps = math.max(1, (seconds / _step).ceil());
    final h = seconds / steps;
    final low = math.min(_middle(0), _middle(_widths.length - 1));
    final high = math.max(_middle(0), _middle(_widths.length - 1));
    for (var i = 0; i < steps; i++) {
      _sincePress += h;
      _sinceLanding += h;
      if ((_held || _landing) && _sincePress >= _liftDelay) {
        _lift.target = 1;
        _widen.target = 1;
      }

      final past = _x < low || _x > high;
      final omega = past
          ? _endFollow
          : _dragging
          ? _follow
          : _travel;
      final damping = past
          ? _endDamping
          : _dragging
          ? _followDamping
          : _travelDamping;
      final before = _goal - _x;
      final wasSpeed = _speed.abs();
      _speed += (omega * omega * before - 2 * damping * omega * _speed) * h;
      _x += _speed * h;
      if (!_held && before * (_goal - _x) < 0) {
        // It lands on its tab. The rebound is in its shape, not its place, so
        // the last tab never pushes it out of the bar.
        _x = _goal;
        _speed = 0;
      } else if (_x < low - _endGive || _x > high + _endGive) {
        _x = _x.clamp(low - _endGive, high + _endGive);
        _speed = 0;
      }

      final nowSpeed = _speed.abs();
      if (nowSpeed < wasSpeed && _lift.value > 0.2) {
        // Slowing down throws the liquid upward for a moment.
        _swell.speed += (wasSpeed - nowSpeed) * (_dragging ? 0.0042 : 0.0016);
      }
      _flat.target = _dragging ? _smooth(60, 420, nowSpeed) : 0;

      _width.step(h, 420, 38);
      _lift.step(h, _lift.target > 0 ? 900 : 1600, _lift.target > 0 ? 54 : 80);
      // It pops up tall at once and widens after; landing, it stays wide a
      // moment longer, so it spreads into the pill instead of shrinking to it.
      if (_widen.target > 0) {
        _widen.step(h, 260, 26);
      } else if (_sinceLanding > 0.06) {
        _widen.step(h, 520, 32);
      }
      _press.step(h, _press.target > 0 ? 1000 : 520, _press.target > 0 ? 58 : 30);
      _flat.step(h, 2500, 100);
      _swell.step(h, 110, 11);

      if (_landing &&
          _sincePress >= _leastUp &&
          (_goal - _x).abs() < _landNear) {
        _landing = false;
        _sinceLanding = 0;
        _lift.target = 0;
        _widen.target = 0;
      }
    }
    _tell();
  }

  void _tell() {
    lifted.value = _lift.value > 0.35;
    var nearest = -1;
    var least = double.infinity;
    for (var i = 0; i < _widths.length; i++) {
      final away = (_x - _middle(i)).abs();
      if (away < least) {
        least = away;
        nearest = i;
      }
    }
    under.value = nearest;
  }

  static double _smooth(double from, double to, double value) {
    final t = ((value - from) / (to - from)).clamp(0.0, 1.0);
    return t * t * (3 - 2 * t);
  }

  @override
  LensPose get pose {
    final lift = _lift.value.clamp(0.0, 1.15);
    final widen = math.max(0.0, _widen.value);
    final flat = _flat.value.clamp(0.0, 1.0);
    final swell = _swell.value.clamp(-0.25, 1.2) * lift;
    // Stretched along the way it is going, more so without a finger on it.
    final going = (_speed.abs() / fastest).clamp(0.0, 1.0);
    final tall = _barHeight * (1 + _growHeight);
    var height = _pillHeight + (tall - _pillHeight) * lift;
    height *= 1 + 0.13 * swell;
    // At speed it is no taller than the bar it runs along.
    height += (math.min(height, _barHeight) - height) * flat;
    height *= 1 - 0.10 * going;
    var width = _width.value + _growWidth * widen;
    width *= 1 + 0.09 * flat + 0.16 * going - 0.08 * swell;
    final give = _growWidth / 2 * widen + 1;
    final left = math.max(_x - width / 2, -give);
    final right = math.min(_x + width / 2, _total + give);
    return LensPose(
      rect: Rect.fromLTRB(
        left,
        (_pillHeight - height) / 2,
        math.max(right, left + height * 0.8),
        (_pillHeight + height) / 2,
      ),
      lift: lift,
      flat: flat,
      motion: going,
      press: _press.value.clamp(0.0, 1.2),
    );
  }

  @override
  void dispose() {
    _ticker.dispose();
    lifted.dispose();
    under.dispose();
    super.dispose();
  }
}

/// How one lens looks.
@immutable
class LensLook {
  const LensLook({
    required this.pill,
    required this.ink,
    this.inkStrength = 1,
    this.shadows = const [],
  });

  /// The pill at rest, drawn under the icons and fading as the drop lifts.
  final GlassDecoration pill;

  /// What the icons turn into under the lifted lens.
  final Color ink;
  final double inkStrength;

  /// Shadow of the drop where it is painted rather than refracted.
  final List<BoxShadow> shadows;
}

/// Builds one slot. [highlighted] is true for the slot that should show the
/// selected colour itself, which is none of them while the lens is lifted and
/// colours what it passes over.
typedef LiquidSlotBuilder =
    Widget Function(BuildContext context, int index, bool highlighted);

/// A row of slots with a liquid selection. See the file header.
///
/// Slots handle their own taps, so each keeps its own semantics and focus.
class LiquidTrack extends StatefulWidget {
  const LiquidTrack({
    super.key,
    required this.widths,
    required this.height,
    required this.selected,
    required this.onSelected,
    required this.look,
    required this.slotBuilder,
    this.surface,
    this.padding = EdgeInsets.zero,
    this.swell = 0,
    this.onScrub,
  });

  /// Slot widths in reading order.
  final List<double> widths;
  final double height;

  /// Outside the range of [widths] hides the pill.
  final int selected;

  /// Called when a drag ends on another slot. Null disables dragging.
  final ValueChanged<int>? onSelected;

  final LensLook look;
  final LiquidSlotBuilder slotBuilder;

  /// The control the slots lie in, [padding] away from its edge. The lens is
  /// drawn over it and stands a little proud of it.
  final Widget Function(Widget track)? surface;
  final EdgeInsets padding;

  /// How much the whole control grows while it is held.
  final double swell;

  /// The slot under a finger, and null when it lets go.
  final ValueChanged<int?>? onScrub;

  @override
  State<LiquidTrack> createState() => _LiquidTrackState();
}

class _LiquidTrackState extends State<LiquidTrack>
    with SingleTickerProviderStateMixin {
  late final LensMotion _motion = LensMotion(this);

  /// The slot under a finger, while there is one.
  int? _scrub;

  int? _pointer;
  Offset _down = Offset.zero;
  bool _dragging = false;

  /// The touch turned out not to be a choice. Nothing it does later is one.
  bool _abandoned = false;

  /// From the finger to the middle of the lens when a drag began.
  double _grip = 0;
  double _finger = 0;

  bool get _reduced => Motion.of(context).reduced;
  bool get _hasSelection =>
      widget.selected >= 0 && widget.selected < widget.widths.length;
  bool get _live => widget.onSelected != null && _hasSelection;

  List<double> _starts(TextDirection direction) {
    final total = widget.widths.fold<double>(0, (a, b) => a + b);
    var before = 0.0;
    return [
      for (final width in widget.widths)
        () {
          final start = direction == TextDirection.ltr
              ? before
              : total - before - width;
          before += width;
          return start;
        }(),
    ];
  }

  List<double> _places = const [];

  void _layout() {
    _places = _starts(Directionality.of(context));
    _motion.layout(
      starts: _places,
      widths: widget.widths,
      pillHeight: widget.height,
      barHeight: widget.height + widget.padding.vertical,
      selected: widget.selected,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _layout();
  }

  @override
  void didUpdateWidget(LiquidTrack old) {
    super.didUpdateWidget(old);
    if (!listEquals(old.widths, widget.widths) ||
        old.height != widget.height ||
        old.padding != widget.padding) {
      _layout();
    } else if (old.selected != widget.selected && _hasSelection) {
      final hadSelection =
          old.selected >= 0 && old.selected < widget.widths.length;
      if (_pointer != null) return;
      if (_reduced || !hadSelection) {
        _motion.jumpTo(widget.selected);
      } else {
        _motion.settle(widget.selected);
      }
    }
  }

  int _slotAt(double x) {
    var best = 0;
    var nearest = double.infinity;
    for (var i = 0; i < _places.length; i++) {
      final away = (x - _places[i] - widget.widths[i] / 2).abs();
      if (away < nearest) {
        nearest = away;
        best = i;
      }
    }
    return best;
  }

  void _show(int? slot) {
    if (_scrub == slot) return;
    _scrub = slot;
    widget.onScrub?.call(slot);
  }

  // ── The finger ────────────────────────────────────────────────────────────

  void _pointerDown(PointerDownEvent event) {
    if (_pointer == null) _abandoned = false;
    if (!_live || _pointer != null || _reduced) return;
    if (event.kind == PointerDeviceKind.mouse &&
        event.buttons != kPrimaryButton) {
      return;
    }
    _pointer = event.pointer;
    _down = event.localPosition;
    _dragging = false;
    _motion.press(_slotAt(_down.dx));
  }

  // A touch that began here goes on arriving after the track has left the
  // tree (the tab bar goes when the keyboard opens). It is ignored then.

  void _pointerMove(PointerMoveEvent event) {
    if (!mounted || event.pointer != _pointer || _dragging) return;
    // Scrolling the page or pulling away, not choosing.
    if ((event.localPosition.dy - _down.dy).abs() > 24) _abandon();
  }

  void _pointerUp(PointerUpEvent event) {
    if (!mounted || event.pointer != _pointer || _dragging) return;
    _letGo(_slotAt(event.localPosition.dx));
  }

  void _pointerCancel(PointerCancelEvent event) {
    if (mounted && event.pointer == _pointer) _abandon();
  }

  void _abandon() {
    _abandoned = true;
    _dragging = false;
    _letGo(null);
  }

  /// The lens goes to [slot], or back to the selection. If the owner does not
  /// follow, it goes back after all.
  void _letGo(int? slot) {
    _pointer = null;
    if (!mounted) return;
    _show(null);
    _motion.release(slot ?? widget.selected);
    if (slot == null || slot == widget.selected) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted &&
          _pointer == null &&
          _hasSelection &&
          widget.selected != slot) {
        _motion.release(widget.selected);
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _dragStart(DragStartDetails details) {
    if (_abandoned) return;
    _dragging = true;
    _finger = details.localPosition.dx;
    if (_reduced) return;
    // Picked up where it is if the finger is on it, otherwise it comes to the
    // finger.
    final lens = _motion.pose.rect;
    _grip = lens.left <= _finger && _finger <= lens.right
        ? lens.center.dx - _finger
        : 0;
    _follow();
  }

  void _dragUpdate(DragUpdateDetails details) {
    if (!_dragging) return;
    _finger = details.localPosition.dx;
    _grip *= 0.9;
    _follow();
  }

  void _follow() {
    final x = _finger + _grip;
    final slot = _slotAt(x);
    if (_scrub != slot) {
      if (_scrub != null || slot != widget.selected) Haptics.scrub();
      _show(slot);
    }
    if (_reduced) {
      _motion.jumpTo(slot);
    } else {
      _motion.drag(x, slot);
    }
  }

  void _dragEnd(DragEndDetails details) {
    if (!_dragging) return;
    // Where the flick was heading, not only where it stopped.
    final speed = details.velocity.pixelsPerSecond.dx.clamp(-2400.0, 2400.0);
    final slot = _slotAt(_finger + _grip + speed * 0.05);
    _dragging = false;
    if (slot != widget.selected) widget.onSelected?.call(slot);
    if (_reduced) {
      _show(null);
      _pointer = null;
      _motion.jumpTo(slot);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _hasSelection) _motion.jumpTo(widget.selected);
      });
    } else {
      _letGo(slot);
    }
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final refracts =
        GlassPreferences.tierOf(context) == GlassTier.refractive &&
        LensProgram.drop.value != null &&
        !InsideGlass.of(context);
    Widget track = RawGestureDetector(
      excludeFromSemantics: true,
      gestures: <Type, GestureRecognizerFactory>{
        if (_live)
          HorizontalDragGestureRecognizer:
              GestureRecognizerFactoryWithHandlers<
                HorizontalDragGestureRecognizer
              >(
                HorizontalDragGestureRecognizer.new,
                (recognizer) => recognizer
                  ..onStart = _dragStart
                  ..onUpdate = _dragUpdate
                  ..onEnd = _dragEnd
                  ..onCancel = () {
                    if (_dragging) _abandon();
                  },
              ),
      },
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: _pointerDown,
        onPointerMove: _pointerMove,
        onPointerUp: _pointerUp,
        onPointerCancel: _pointerCancel,
        child: SizedBox(
          height: widget.height,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              if (_hasSelection)
                Positioned.fill(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: _PillPainter(_motion, widget.look),
                    ),
                  ),
                ),
              ListenableBuilder(
                listenable: Listenable.merge([_motion.under, _motion.lifted]),
                builder: (context, _) {
                  final shown =
                      !_hasSelection || (refracts && _motion.lifted.value)
                      ? -1
                      : _motion.under.value;
                  return Row(
                    children: [
                      for (var i = 0; i < widget.widths.length; i++)
                        SizedBox(
                          width: widget.widths[i],
                          child: widget.slotBuilder(context, i, i == shown),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );

    track = widget.surface?.call(track) ??
        Padding(padding: widget.padding, child: track);
    final held = Stack(
      clipBehavior: Clip.none,
      children: [
        track,
        if (_hasSelection)
          Positioned(
            left: widget.padding.left,
            top: widget.padding.top,
            right: widget.padding.right,
            bottom: widget.padding.bottom,
            child: IgnorePointer(
              child: LiquidLens(
                motion: _motion,
                look: widget.look,
                barHeight: widget.height + widget.padding.vertical,
                refracts: refracts,
              ),
            ),
          ),
      ],
    );
    if (widget.swell == 0) return held;
    return _Swell(motion: _motion, amount: widget.swell, child: held);
  }
}

/// Grows the control a little while it is held, without rebuilding it.
class _Swell extends SingleChildRenderObjectWidget {
  const _Swell({
    required this.motion,
    required this.amount,
    required super.child,
  });

  final LensMotion motion;
  final double amount;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSwell(motion, amount);

  @override
  void updateRenderObject(BuildContext context, _RenderSwell render) =>
      render.amount = amount;
}

class _RenderSwell extends RenderProxyBox {
  _RenderSwell(this._motion, this.amount);

  final LensMotion _motion;
  double amount;

  @override
  bool get isRepaintBoundary => true;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _motion.addListener(markNeedsCompositedLayerUpdate);
  }

  @override
  void detach() {
    _motion.removeListener(markNeedsCompositedLayerUpdate);
    super.detach();
  }

  Matrix4 get _matrix {
    final scale = 1 + amount * _motion.pose.press;
    if (scale == 1 || !hasSize) return Matrix4.identity();
    final c = size.center(Offset.zero);
    return Matrix4.identity()
      ..translateByDouble(c.dx, c.dy, 0, 1)
      ..scaleByDouble(scale, scale, 1, 1)
      ..translateByDouble(-c.dx, -c.dy, 0, 1);
  }

  @override
  OffsetLayer updateCompositedLayer({
    required covariant TransformLayer? oldLayer,
  }) => (oldLayer ?? TransformLayer())..transform = _matrix;

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) =>
      transform.multiply(_matrix);
}

/// The pill at rest. It gives up its colour as the drop lifts out of it.
class _PillPainter extends CustomPainter {
  _PillPainter(this.motion, this.look) : super(repaint: motion);

  final LensMotion motion;
  final LensLook look;

  @override
  void paint(Canvas canvas, Size size) {
    final pose = motion.pose;
    final left = (1 - pose.lift * 1.6).clamp(0.0, 1.0);
    if (left <= 0) return;
    final d = look.pill;
    Color fade(Color c) => c.withValues(alpha: c.a * left);
    final decoration = left == 1
        ? d
        : GlassDecoration(
            fill: fade(d.fill),
            borderRadius: d.borderRadius,
            rimTop: fade(d.rimTop),
            rimBottom: fade(d.rimBottom),
            rimWidth: d.rimWidth,
            stroke: d.stroke == null ? null : fade(d.stroke!),
            sheen: d.sheen * left,
            litTop: d.litTop == null ? null : fade(d.litTop!),
            glow: d.glow * left,
            shadows: [
              for (final s in d.shadows)
                BoxShadow(
                  color: fade(s.color),
                  offset: s.offset,
                  blurRadius: s.blurRadius,
                  spreadRadius: s.spreadRadius,
                ),
            ],
          );
    final box = decoration.createBoxPainter();
    box.paint(
      canvas,
      pose.rect.topLeft,
      ImageConfiguration(size: pose.rect.size),
    );
    box.dispose();
  }

  @override
  bool shouldRepaint(_PillPainter old) =>
      old.motion != motion || old.look != look;
}

/// The lifted drop, over the finished control.
class LiquidLens extends StatelessWidget {
  const LiquidLens({
    super.key,
    required this.motion,
    required this.look,
    required this.barHeight,
    required this.refracts,
  });

  final LensSource motion;
  final LensLook look;
  final double barHeight;
  final bool refracts;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<ui.FragmentProgram?>(
    valueListenable: LensProgram.drop,
    builder: (context, program, _) => _Drop(
      motion: motion,
      look: look,
      barHeight: barHeight,
      program: refracts ? program : null,
      dark: Theme.of(context).brightness == Brightness.dark,
      plain: GlassPreferences.reduceTransparencyOf(context),
      ratio: MediaQuery.devicePixelRatioOf(context),
      screen: View.of(context).physicalSize,
    ),
  );
}

class _Drop extends LeafRenderObjectWidget {
  const _Drop({
    required this.motion,
    required this.look,
    required this.barHeight,
    required this.program,
    required this.dark,
    required this.plain,
    required this.ratio,
    required this.screen,
  });

  final LensSource motion;
  final LensLook look;
  final double barHeight;
  final ui.FragmentProgram? program;
  final bool dark;
  final bool plain;
  final double ratio;
  final Size screen;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderDrop(this);

  @override
  void updateRenderObject(BuildContext context, _RenderDrop render) =>
      render.config = this;
}

class _RenderDrop extends RenderBox {
  _RenderDrop(this._config) : _shader = _config.program?.fragmentShader();

  _Drop _config;
  ui.FragmentShader? _shader;
  final LayerHandle<_DropLayer> _layer = LayerHandle();

  /// Room for the shadow, and for the rim to look past the lens.
  static const double _margin = 16;

  set config(_Drop value) {
    if (value.program != _config.program) {
      _shader?.dispose();
      _shader = value.program?.fragmentShader();
    }
    if (value.motion != _config.motion && attached) {
      _config.motion.removeListener(markNeedsPaint);
      value.motion.addListener(markNeedsPaint);
    }
    _config = value;
    markNeedsPaint();
  }

  @override
  bool get sizedByParent => true;

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  bool get isRepaintBoundary => true;

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _config.motion.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _config.motion.removeListener(markNeedsPaint);
    super.detach();
  }

  Rect get _area => _config.motion.pose.rect.inflate(_margin);

  @override
  void paint(PaintingContext context, Offset offset) {
    final pose = _config.motion.pose;
    if (pose.lift < 0.004) {
      _layer.layer = null;
      return;
    }
    if (_shader == null) {
      _paintDrop(context.canvas, pose, offset);
      return;
    }
    final area = _area.shift(offset);
    context.pushClipRect(true, Offset.zero, area, (context, _) {
      context.pushLayer(_layer.layer ??= _DropLayer(this), (_, __) {}, offset);
    });
  }

  /// The same drop without optics: a brighter glass, its rim and its shadow.
  void _paintDrop(Canvas canvas, LensPose pose, Offset offset) {
    final t = pose.lift.clamp(0.0, 1.0);
    final dark = _config.dark;
    final d = _config.look.pill;
    final painter = GlassDecoration(
      fill: _config.plain
          ? _config.look.ink.withValues(alpha: 0.14 * t)
          : Colors.white.withValues(alpha: (dark ? 0.12 : 0.34) * t),
      borderRadius: d.borderRadius,
      rimTop: Colors.white.withValues(alpha: (dark ? 0.55 : 1) * t),
      rimBottom: Colors.white.withValues(alpha: (dark ? 0.16 : 0.6) * t),
      stroke: _config.plain
          ? _config.look.ink.withValues(alpha: 0.6 * t)
          : null,
      shadows: [
        BoxShadow(
          color: Colors.black.withValues(alpha: (dark ? 0.34 : 0.14) * t),
          blurRadius: 9,
          offset: const Offset(0, 4),
        ),
      ],
    ).createBoxPainter();
    painter.paint(
      canvas,
      offset + pose.rect.topLeft,
      ImageConfiguration(size: pose.rect.size),
    );
    painter.dispose();
  }

  /// The filter for the lens where it is on screen now.
  ui.ImageFilter? _filter() {
    final shader = _shader;
    if (shader == null) return null;
    final pose = _config.motion.pose;
    final transform = getTransformTo(null);
    final r = _config.ratio;
    final area = MatrixUtils.transformRect(transform, _area);
    final lens = MatrixUtils.transformRect(transform, pose.rect);
    final bar = MatrixUtils.transformRect(
      transform,
      Rect.fromCenter(
        center: size.center(Offset.zero),
        width: 1,
        height: _config.barHeight,
      ),
    );
    final ink = _config.look.ink;
    final values = <double>[
      _config.screen.width,
      _config.screen.height,
      area.left * r,
      area.top * r,
      area.width * r,
      area.height * r,
      lens.width / 2 * r,
      lens.height / 2 * r,
      bar.height / 2 * r,
      (bar.center.dy - lens.center.dy) * r,
      r,
      pose.lift.clamp(0.0, 1.0),
      pose.flat,
      pose.motion,
      0.16, // magnification
      10 * r, // bend
      0.6 * r, // split
      ink.r,
      ink.g,
      ink.b,
      _config.look.inkStrength,
      _config.dark ? 1 : 0,
      _config.dark ? 0.42 : 0.20, // shadow
    ];
    // The first two floats are the input size, set by the engine.
    for (var i = 0; i < values.length; i++) {
      shader.setFloat(i + 2, values[i]);
    }
    return ui.ImageFilter.shader(shader);
  }

  @override
  void dispose() {
    _layer.layer = null;
    _shader?.dispose();
    super.dispose();
  }
}

/// Reads the finished control where the lens is as the scene is put together, so
/// it stays true while the bar itself moves or grows.
class _DropLayer extends ContainerLayer {
  _DropLayer(this._render);

  final _RenderDrop _render;

  @override
  bool get alwaysNeedsAddToScene => true;

  @override
  void addToScene(ui.SceneBuilder builder) {
    final filter = _render.attached && _render.hasSize
        ? _render._filter()
        : null;
    if (filter == null) return;
    engineLayer = builder.pushBackdropFilter(
      filter,
      oldLayer: engineLayer as ui.BackdropFilterEngineLayer?,
    );
    builder.pop();
  }
}
