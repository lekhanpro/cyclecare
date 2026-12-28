import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../core/services/haptics.dart';
import '../core/theme/app_accents.dart';
import '../core/theme/app_motion.dart';
import '../core/theme/app_springs.dart';
import '../core/theme/app_tokens.dart';
import 'spring_value.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Presses
//
// What a control does under a finger:
//
//   * It answers the touch itself, not the recognised tap, so there is no
//     100 ms wait inside a list. If the list takes the gesture, it lets go.
//   * It swells (glass) or sinks (cards and rows) by a few points, never by a
//     percentage, so a wide button does not balloon.
//   * Light gathers under the finger and follows it.
//   * Held and dragged, it stretches a little toward the finger, and still
//     taps if the finger comes back.
//   * All of it runs on springs, so a second touch in mid flight carries on
//     from the speed the control already has.
//
// The movement is applied to a compositing layer. A press rebuilds nothing,
// lays out nothing, and repaints only the control being held.
// ─────────────────────────────────────────────────────────────────────────────

/// How far outside a control a held finger may stray and still tap it.
const double _reach = 24;

/// A tap shorter than this still shows a full press.
const Duration _minimumHold = Duration(milliseconds: 90);

/// The moving half of a press, shared by [SpringPressable] and [PressEffect].
mixin _PressMotion<T extends StatefulWidget> on State<T>, TickerProvider {
  late final SpringValue press = SpringValue(vsync: this);
  late final SpringValue pullX = SpringValue(vsync: this, tolerance: 0.02);
  late final SpringValue pullY = SpringValue(vsync: this, tolerance: 0.02);
  final ValueNotifier<Offset> touch = ValueNotifier<Offset>(Offset.zero);

  // Pointer events reach the innermost control first. The first to answer a
  // pointer owns it, so a button inside a card does not press the card too.
  static int _claimedPointer = -1;

  int? _pointer;
  Offset _origin = Offset.zero;
  Duration _downAt = Duration.zero;
  Timer? _hold;

  bool get pressEnabled;
  double get pressStretch;

  /// True once nothing else can claim the touch, so the control may follow it.
  bool get mayFollow;

  /// Kept from the last time the surroundings changed: a press can be let go
  /// while the control is being taken out of the tree (its recognizer is
  /// rejected as it is disposed), when nothing above may be looked up.
  bool _reduced = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = Motion.of(context).reduced;
  }

  void pressDown(PointerDownEvent event) {
    if (_claimedPointer == event.pointer) return;
    if (!pressEnabled || _pointer != null || event.buttons != kPrimaryButton) {
      return;
    }
    _claimedPointer = event.pointer;
    _pointer = event.pointer;
    _origin = event.localPosition;
    touch.value = event.localPosition;
    _downAt = event.timeStamp;
    _press();
  }

  void _press() {
    _hold?.cancel();
    if (_reduced) {
      press.jumpTo(1);
    } else {
      press.animateTo(1, AppSprings.press);
    }
  }

  void pressMove(PointerMoveEvent event) {
    // The rest of a touch arrives even after this has left the tree.
    if (!mounted || event.pointer != _pointer) return;
    final delta = event.localPosition - _origin;
    if (!mayFollow) {
      // Still contested. Past the slop this is a scroll or a drag.
      if (delta.distance > kTouchSlop) pressRelease();
      return;
    }
    touch.value = event.localPosition;
    final size = context.size ?? Size.zero;
    final inside = (Offset.zero & size)
        .inflate(_reach)
        .contains(event.localPosition);
    if (!inside) {
      if (press.target != 0) _letGo();
      return;
    }
    if (press.target == 0) _press();
    if (pressStretch == 0 || _reduced) return;
    final distance = delta.distance;
    if (distance == 0) return;
    // A rubber band: it approaches 60 points and never gets there.
    final banded = delta / distance * (60 * distance / (distance + 60));
    pullX.animateTo(banded.dx * pressStretch, AppSprings.track);
    pullY.animateTo(banded.dy * pressStretch, AppSprings.track);
  }

  void pressUp(PointerUpEvent event) {
    if (!mounted || event.pointer != _pointer) return;
    final held = event.timeStamp - _downAt;
    if (held < _minimumHold && !_reduced) {
      _pointer = null;
      _hold = Timer(_minimumHold - held, _letGo);
    } else {
      pressRelease();
    }
  }

  void pressCancel(PointerCancelEvent event) {
    if (event.pointer == _pointer) pressRelease();
  }

  /// Lets go at once, whatever the finger is doing.
  void pressRelease() {
    _pointer = null;
    _letGo();
  }

  void _letGo() {
    _hold?.cancel();
    if (!mounted) return;
    if (_reduced) {
      press.jumpTo(0);
      pullX.jumpTo(0);
      pullY.jumpTo(0);
      return;
    }
    press.animateTo(0, AppSprings.release);
    pullX.animateTo(0, AppSprings.release);
    pullY.animateTo(0, AppSprings.release);
  }

  /// A press nobody's finger made: keyboard or switch access.
  void pressPulse() {
    final size = context.size ?? Size.zero;
    touch.value = size.center(Offset.zero);
    _press();
    _hold = Timer(_minimumHold, _letGo);
  }

  @override
  void dispose() {
    _hold?.cancel();
    press.dispose();
    pullX.dispose();
    pullY.dispose();
    touch.dispose();
    super.dispose();
  }
}

/// A tap that may wander once nothing else can claim it, and that says when it
/// wins or loses so the press can follow.
class _PressTapRecognizer extends TapGestureRecognizer {
  _PressTapRecognizer() : super(postAcceptSlopTolerance: null);

  VoidCallback? onWon;
  VoidCallback? onLost;

  @override
  void acceptGesture(int pointer) {
    super.acceptGesture(pointer);
    onWon?.call();
  }

  @override
  void rejectGesture(int pointer) {
    super.rejectGesture(pointer);
    onLost?.call();
  }
}

/// Makes any surface a control that presses on a spring.
///
/// It adds the touch, the keyboard, focus, the 48 point target and the
/// semantics, and leaves layout and decoration to [child]. The child may cast
/// a shadow: nothing here clips it.
class SpringPressable extends StatefulWidget {
  const SpringPressable({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.growth,
    this.pressedScale = 0.97,
    this.stretch = 0,
    this.haptic = true,
    this.borderRadius,
    this.behavior = HitTestBehavior.opaque,
    this.enabled,
    this.selected,
    this.semanticLabel,
    this.semanticValue,
    this.semanticHint,
    this.semanticButton = true,
    this.excludeChildSemantics = false,
    this.liveRegion = false,
    this.inMutuallyExclusiveGroup = false,
    this.focusNode,
    this.autofocus = false,
    this.mouseCursor,
    this.minimumSize = const Size.square(AppLayout.minTouchTarget),
    this.glowColor,
    this.glowInset = 0,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// Points the longest side grows while held; negative sinks. Buttons +8,
  /// round buttons +6, chips +4, cards and rows -4. Null derives it from
  /// [pressedScale].
  final double? growth;

  /// Resting-to-pressed scale, limited to between -4 and +8 points.
  final double pressedScale;

  /// Share of a drag the shape follows: 0.12 for a button, 0.2 for a round
  /// one, 0 for anything in a list.
  final double stretch;

  final bool haptic;
  final BorderRadius? borderRadius;
  final HitTestBehavior behavior;

  /// Optional explicit state keeps intentionally disabled controls exposed as
  /// disabled buttons instead of turning them into unlabelled decoration.
  final bool? enabled;
  final bool? selected;
  final String? semanticLabel;
  final String? semanticValue;
  final String? semanticHint;
  final bool semanticButton;
  final bool excludeChildSemantics;
  final bool liveRegion;
  final bool inMutuallyExclusiveGroup;
  final FocusNode? focusNode;
  final bool autofocus;
  final MouseCursor? mouseCursor;
  final Size minimumSize;

  /// The light under the finger. Defaults to white in the dark appearance and
  /// to a wash of the accent in the light one, where white would not show.
  /// Pass white for a control that is itself saturated.
  final Color? glowColor;

  /// Gap between this widget's edge and the visible shape, where the target is
  /// larger than what is drawn.
  final double glowInset;

  @override
  State<SpringPressable> createState() => _SpringPressableState();
}

class _SpringPressableState extends State<SpringPressable>
    with TickerProviderStateMixin, _PressMotion {
  bool _focused = false;
  bool _hovered = false;
  bool _won = false;

  bool get _hasAction => widget.onTap != null || widget.onLongPress != null;
  bool get _enabled => (widget.enabled ?? true) && _hasAction;
  bool get _isControl =>
      widget.enabled != null || _hasAction || widget.selected != null;

  @override
  bool get pressEnabled => _enabled;

  @override
  double get pressStretch => widget.stretch;

  @override
  bool get mayFollow => _won;

  void _handleTap() {
    if (!_enabled || widget.onTap == null) return;
    if (widget.haptic) Haptics.tap();
    widget.onTap!();
  }

  void _handleTapUp(TapUpDetails details) {
    final size = context.size ?? Size.zero;
    final inside = (Offset.zero & size)
        .inflate(_reach)
        .contains(details.localPosition);
    if (inside) _handleTap();
  }

  void _handleLongPress() {
    if (!_enabled || widget.onLongPress == null) return;
    if (widget.haptic) Haptics.longPress();
    widget.onLongPress!();
  }

  void _handleKey() {
    if (!_enabled || widget.onTap == null) return;
    pressPulse();
    _handleTap();
  }

  @override
  Widget build(BuildContext context) {
    final roles = AccentRoles.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final tappable = _enabled && widget.onTap != null;
    final holdable = _enabled && widget.onLongPress != null;

    final Widget surface = FocusableActionDetector(
      enabled: _enabled,
      focusNode: widget.focusNode,
      autofocus: widget.autofocus,
      mouseCursor:
          widget.mouseCursor ??
          (_enabled ? SystemMouseCursors.click : MouseCursor.defer),
      onShowFocusHighlight: (value) => setState(() => _focused = value),
      onShowHoverHighlight: (value) => setState(() => _hovered = value),
      actions: <Type, Action<Intent>>{
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) => _handleKey(),
        ),
        ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(
          onInvoke: (_) => _handleKey(),
        ),
      },
      child: Listener(
        onPointerDown: (event) {
          _won = false;
          pressDown(event);
        },
        onPointerMove: pressMove,
        onPointerUp: pressUp,
        onPointerCancel: pressCancel,
        child: RawGestureDetector(
          behavior: widget.behavior,
          excludeFromSemantics: true,
          gestures: <Type, GestureRecognizerFactory>{
            if (tappable)
              _PressTapRecognizer:
                  GestureRecognizerFactoryWithHandlers<_PressTapRecognizer>(
                    _PressTapRecognizer.new,
                    (recognizer) => recognizer
                      ..onTapUp = _handleTapUp
                      ..onWon = (() => _won = true)
                      ..onLost = pressRelease,
                  ),
            if (holdable)
              LongPressGestureRecognizer:
                  GestureRecognizerFactoryWithHandlers<
                    LongPressGestureRecognizer
                  >(
                    LongPressGestureRecognizer.new,
                    (recognizer) => recognizer.onLongPress = _handleLongPress,
                  ),
          },
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: widget.minimumSize.width,
              minHeight: widget.minimumSize.height,
            ),
            child: _PressLayer(
              press: press,
              pullX: pullX,
              pullY: pullY,
              touch: touch,
              growth: widget.growth,
              pressedScale: widget.pressedScale,
              moves: !Motion.of(context).reduced,
              radius:
                  widget.borderRadius ??
                  const BorderRadius.all(Radius.circular(AppRadii.field)),
              glow: widget.glowColor ?? _defaultGlow(roles, dark),
              glowInset: widget.glowInset,
              hover: _hovered && _enabled
                  ? roles.text.withValues(alpha: dark ? 0.10 : 0.05)
                  : null,
              ring: _focused ? roles.border : null,
              child: widget.child,
            ),
          ),
        ),
      ),
    );

    if (!_isControl &&
        widget.semanticLabel == null &&
        widget.semanticValue == null &&
        widget.semanticHint == null) {
      return surface;
    }

    return Semantics(
      // A stop of its own for a screen reader. Alone in a card it would melt
      // into one long sentence with everything around it.
      container: widget.semanticButton && _isControl,
      button: widget.semanticButton && _isControl,
      enabled: _isControl ? _enabled : null,
      selected: widget.selected,
      label: widget.semanticLabel,
      value: widget.semanticValue,
      hint: widget.semanticHint,
      liveRegion: widget.liveRegion,
      inMutuallyExclusiveGroup: widget.inMutuallyExclusiveGroup,
      excludeSemantics: widget.excludeChildSemantics,
      onTap: tappable ? _handleTap : null,
      onLongPress: holdable ? _handleLongPress : null,
      child: surface,
    );
  }
}

Color _defaultGlow(AccentRoles roles, bool dark) => dark
    ? Colors.white.withValues(alpha: 0.16)
    : roles.text.withValues(alpha: 0.13);

/// The app's original press wrapper, kept for its many callers.
///
/// [scale] is limited to a few points either way. [bloom] is for a control
/// that is glass itself: it stretches toward the finger as well.
class Pressable extends StatelessWidget {
  const Pressable({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.scale = 0.97,
    this.haptic = true,
    this.borderRadius,
    this.behavior = HitTestBehavior.opaque,
    this.enabled,
    this.selected,
    this.semanticLabel,
    this.semanticValue,
    this.semanticHint,
    this.semanticButton = true,
    this.excludeChildSemantics = false,
    this.liveRegion = false,
    this.inMutuallyExclusiveGroup = false,
    this.focusNode,
    this.autofocus = false,
    this.mouseCursor,
    this.minimumSize = const Size.square(AppLayout.minTouchTarget),
    this.bloom = false,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scale;
  final bool haptic;
  final BorderRadius? borderRadius;
  final HitTestBehavior behavior;
  final bool? enabled;
  final bool? selected;
  final String? semanticLabel;
  final String? semanticValue;
  final String? semanticHint;
  final bool semanticButton;
  final bool excludeChildSemantics;
  final bool liveRegion;
  final bool inMutuallyExclusiveGroup;
  final FocusNode? focusNode;
  final bool autofocus;
  final MouseCursor? mouseCursor;
  final Size minimumSize;
  final bool bloom;

  @override
  Widget build(BuildContext context) => SpringPressable(
    onTap: onTap,
    onLongPress: onLongPress,
    pressedScale: scale,
    stretch: bloom ? 0.12 : 0,
    haptic: haptic,
    borderRadius: borderRadius,
    behavior: behavior,
    enabled: enabled,
    selected: selected,
    semanticLabel: semanticLabel,
    semanticValue: semanticValue,
    semanticHint: semanticHint,
    semanticButton: semanticButton,
    excludeChildSemantics: excludeChildSemantics,
    liveRegion: liveRegion,
    inMutuallyExclusiveGroup: inMutuallyExclusiveGroup,
    focusNode: focusNode,
    autofocus: autofocus,
    mouseCursor: mouseCursor,
    minimumSize: minimumSize,
    child: child,
  );
}

/// The press alone, for a control that already handles its own taps.
///
/// The theme wraps the inside of every Material button in this, so a
/// `FilledButton` or `IconButton` moves like the app's own controls.
class PressEffect extends StatefulWidget {
  const PressEffect({
    super.key,
    required this.child,
    required this.enabled,
    this.growth = -3,
    this.borderRadius = const BorderRadius.all(Radius.circular(AppRadii.pill)),
    this.glowColor,
  });

  final Widget child;
  final bool enabled;
  final double growth;
  final BorderRadius borderRadius;
  final Color? glowColor;

  @override
  State<PressEffect> createState() => _PressEffectState();
}

class _PressEffectState extends State<PressEffect>
    with TickerProviderStateMixin, _PressMotion {
  @override
  bool get pressEnabled => widget.enabled;

  @override
  double get pressStretch => 0;

  @override
  bool get mayFollow => false;

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerDown: pressDown,
    onPointerMove: pressMove,
    onPointerUp: pressUp,
    onPointerCancel: pressCancel,
    child: _PressLayer(
      press: press,
      pullX: pullX,
      pullY: pullY,
      touch: touch,
      growth: widget.growth,
      pressedScale: 1,
      moves: !Motion.of(context).reduced,
      radius: widget.borderRadius,
      glow:
          widget.glowColor ??
          _defaultGlow(
            AccentRoles.of(context),
            Theme.of(context).brightness == Brightness.dark,
          ),
      glowInset: 0,
      hover: null,
      ring: null,
      child: widget.child,
    ),
  );
}

// ── Compositing ──────────────────────────────────────────────────────────────

class _PressLayer extends SingleChildRenderObjectWidget {
  const _PressLayer({
    required this.press,
    required this.pullX,
    required this.pullY,
    required this.touch,
    required this.growth,
    required this.pressedScale,
    required this.moves,
    required this.radius,
    required this.glow,
    required this.glowInset,
    required this.hover,
    required this.ring,
    required super.child,
  });

  final SpringValue press;
  final SpringValue pullX;
  final SpringValue pullY;
  final ValueNotifier<Offset> touch;
  final double? growth;
  final double pressedScale;
  final bool moves;
  final BorderRadius radius;
  final Color glow;
  final double glowInset;
  final Color? hover;
  final Color? ring;

  @override
  RenderPressLayer createRenderObject(BuildContext context) =>
      RenderPressLayer._(this);

  @override
  void updateRenderObject(BuildContext context, RenderPressLayer render) =>
      render._update(this);
}

/// Scales its child inside a compositing layer and paints the touch light over
/// it. Public so tests can count its repaints.
class RenderPressLayer extends RenderProxyBox {
  RenderPressLayer._(this._config);

  _PressLayer _config;

  /// Times this control has painted, in debug builds.
  int debugPaints = 0;

  @override
  bool get isRepaintBoundary => true;

  void _update(_PressLayer config) {
    final old = _config;
    _config = config;
    // The springs live as long as the state, so the listeners never move.
    assert(identical(old.press, config.press));
    if (old.radius != config.radius ||
        old.glow != config.glow ||
        old.glowInset != config.glowInset ||
        old.hover != config.hover ||
        old.ring != config.ring ||
        old.growth != config.growth ||
        old.pressedScale != config.pressedScale ||
        old.moves != config.moves) {
      markNeedsPaint();
    }
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _config.press.addListener(_pressed);
    _config.pullX.addListener(markNeedsCompositedLayerUpdate);
    _config.pullY.addListener(markNeedsCompositedLayerUpdate);
    _config.touch.addListener(_touched);
  }

  @override
  void detach() {
    _config.press.removeListener(_pressed);
    _config.pullX.removeListener(markNeedsCompositedLayerUpdate);
    _config.pullY.removeListener(markNeedsCompositedLayerUpdate);
    _config.touch.removeListener(_touched);
    super.detach();
  }

  void _pressed() {
    markNeedsPaint();
    markNeedsCompositedLayerUpdate();
  }

  void _touched() {
    if (_config.press.value > 0.01) markNeedsPaint();
  }

  /// The press as a transform about the control's centre.
  Matrix4 get _matrix {
    final p = _config.press.value;
    final pull = Offset(_config.pullX.value, _config.pullY.value);
    final result = Matrix4.identity();
    if (!hasSize || size.isEmpty || !_config.moves) return result;
    if (p == 0 && pull == Offset.zero) return result;
    final longest = size.longestSide;
    final growth =
        _config.growth ??
        ((_config.pressedScale - 1) * longest).clamp(-4.0, 8.0);
    final grow = 1 + growth * p / longest;
    // Longer along the pull, thinner across it, so the area stays about the
    // same: that is what makes it read as a soft body and not as a zoom.
    final ex = pull.dx.abs() / size.width;
    final ey = pull.dy.abs() / size.height;
    final sx = grow * (1 + ex) / math.sqrt(1 + ey);
    final sy = grow * (1 + ey) / math.sqrt(1 + ex);
    final centre = size.center(Offset.zero);
    final shift = centre + pull * 0.35;
    return result
      ..translateByDouble(shift.dx, shift.dy, 0, 1)
      ..scaleByDouble(sx, sy, 1, 1)
      ..translateByDouble(-centre.dx, -centre.dy, 0, 1);
  }

  @override
  OffsetLayer updateCompositedLayer({
    required covariant TransformLayer? oldLayer,
  }) => (oldLayer ?? TransformLayer())..transform = _matrix;

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) =>
      transform.multiply(_matrix);

  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset);
    assert(() {
      debugPaints++;
      return true;
    }());
    final p = _config.press.value.clamp(0.0, 1.0);
    final hover = _config.hover;
    final ring = _config.ring;
    if (p < 0.01 && hover == null && ring == null) return;
    final rect = (offset & size).deflate(_config.glowInset);
    if (rect.isEmpty) return;
    final outline = _config.radius.toRRect(rect);
    final canvas = context.canvas;
    if (hover != null) canvas.drawRRect(outline, Paint()..color = hover);
    if (p >= 0.01) {
      final glow = _config.glow;
      final reach = math.max(56.0, rect.shortestSide * 1.5) * (0.6 + 0.4 * p);
      Color at(double share) => glow.withValues(alpha: glow.a * share * p);
      // Drawn as the control's own outline, so it needs no clip.
      canvas.drawRRect(
        outline,
        Paint()
          ..shader = ui.Gradient.radial(
            offset + _config.touch.value,
            reach,
            <Color>[at(1), at(0.62), at(0.34)],
            const <double>[0, 0.45, 1],
          ),
      );
    }
    if (ring != null) {
      canvas.drawRRect(
        outline.deflate(AppStrokes.focus / 2),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = AppStrokes.focus
          ..color = ring,
      );
    }
  }
}
