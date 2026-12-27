import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/services/haptics.dart';
import '../core/theme/cyclecare_theme.dart';
import 'app_symbol.dart';
import 'knob_lens.dart';
import 'list_row.dart' show RowDividers;
import 'motion.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Switches
//
// A 60 by 28 capsule with a wide white knob, in a 48 point target. The knob can
// be tapped, flicked or dragged. Under a finger it lifts into a clear lens larger
// than the track (knob_lens.dart), stretches with its speed, squashes against the
// end it lands on, and lands white again.
//
//  * On is sage, not the accent: "on" is a state, not an action.
//  * Dark mode's track is a pale sage on which a white knob measures 1.4:1, so
//    the knob darkens as it crosses. Every colour follows the knob's position,
//    so nothing flips halfway.
//  * It is one painter on two springs: moving it rebuilds nothing. The lens is
//    in the tree only while it is up.
//  * Under reduced motion the knob jumps. Its position is the signal.
// ─────────────────────────────────────────────────────────────────────────────

/// The app's switch, under the name most call sites use.
typedef AppToggle = DragSwitch;

class DragSwitch extends StatefulWidget {
  const DragSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.semanticLabel,
    this.semanticHint,
    this.includeSemantics = true,
  });

  static const double trackWidth = 60;
  static const double trackHeight = 28;
  static const double trackInset = 2;

  /// The knob lying in the track, and lifted out of it as a lens.
  static const double knobWidth = 37;
  static const Size knob = Size(knobWidth, trackHeight - trackInset * 2);
  static const Size lens = Size(54, 39);

  final bool value;

  /// Null renders the control as disabled rather than hiding it, so a switch
  /// that is off because a permission is missing still says what it is.
  final ValueChanged<bool>? onChanged;

  final String? semanticLabel;
  final String? semanticHint;

  /// False when a parent (such as [SwitchRow]) already exposes the switch
  /// semantics, so a screen reader does not announce the control twice.
  final bool includeSemantics;

  bool get enabled => onChanged != null;

  @override
  State<DragSwitch> createState() => _DragSwitchState();
}

class _DragSwitchState extends State<DragSwitch> with TickerProviderStateMixin {
  static const double _travel =
      DragSwitch.trackWidth - DragSwitch.trackInset * 2 - DragSwitch.knobWidth;

  late final SpringValue _knob = SpringValue(
    vsync: this,
    initial: widget.value ? 1 : 0,
  );
  late final KnobLens _lens = KnobLens(vsync: this, knob: _knob, shape: _shape);
  double _drag = 0;
  bool _focused = false;

  /// The side the knob was last on during a drag, for the tick at the middle.
  bool _side = false;

  bool get _reduced => Motion.of(context).reduced;
  double get _forward =>
      Directionality.of(context) == TextDirection.rtl ? -1 : 1;

  @override
  void didUpdateWidget(DragSwitch old) {
    super.didUpdateWidget(old);
    if (widget.value != old.value) _settle();
  }

  void _settle() {
    final target = widget.value ? 1.0 : 0.0;
    if (_reduced) {
      _knob.jumpTo(target);
    } else {
      _knob.animateTo(target, AppSprings.toggle);
    }
  }

  /// The knob, lifted by [lift]. The painter and the lens both draw this.
  Rect _shape(double lift) {
    final raw = _knob.value;
    final p = raw.clamp(0.0, 1.0);
    final beyond = (raw - p).abs();
    final middle =
        DragSwitch.trackInset + DragSwitch.knob.width / 2 + _travel * p;
    // Longer and flatter with speed, narrower and taller against an end.
    final speed = math.min(_knob.velocity.abs() * 0.7, 6.0);
    final body = KnobLens.grow(
      Offset(
        _forward < 0 ? DragSwitch.trackWidth - middle : middle,
        DragSwitch.trackHeight / 2,
      ),
      DragSwitch.knob,
      DragSwitch.lens,
      lift,
    );
    return Rect.fromCenter(
      center: body.center,
      width: body.width + speed - math.min(beyond * 34, 5),
      height: body.height + math.min(beyond * 6, 1) * 2 - speed * 0.5 * lift,
    );
  }

  /// A drag is under way: its end lowers the lens, after sending the knob.
  bool _dragging = false;

  void _held(bool held) {
    // The rest of a touch still arrives after the switch has left the tree.
    if (!mounted || !widget.enabled) return;
    if (!held && _dragging) return;
    if (held) {
      _lens.raise(animate: !_reduced);
    } else {
      _lens.lower();
    }
  }

  /// A tap is over before the knob has left, so the lens is held up until it has
  /// been carried across.
  void _tap() {
    _held(true);
    _toggle();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _lens.lower();
    });
  }

  void _toggle() {
    if (!widget.enabled) return;
    Haptics.tap();
    widget.onChanged!(!widget.value);
  }

  void _dragStart(DragStartDetails details) {
    _drag = _knob.value.clamp(0.0, 1.0);
    _side = widget.value;
    _held(true);
    _dragging = true;
  }

  void _dragUpdate(DragUpdateDetails details) {
    _drag += details.delta.dx * _forward / _travel;
    // Past either end the knob gives a little and no more.
    final eased = _drag < 0
        ? -0.18 * (1 - 1 / (1 - _drag))
        : _drag > 1
        ? 1 + 0.18 * (1 - 1 / _drag)
        : _drag;
    _knob.jumpTo(eased);
    final side = _drag > 0.5;
    if (side != _side) {
      _side = side;
      Haptics.tap();
    }
  }

  void _dragEnd(DragEndDetails details) {
    _dragging = false;
    final speed = details.velocity.pixelsPerSecond.dx * _forward / _travel;
    final next = speed.abs() > 6 ? speed > 0 : _drag > 0.5;
    if (_reduced) {
      _knob.jumpTo(next ? 1 : 0);
    } else {
      _knob.animateTo(
        next ? 1 : 0,
        AppSprings.toggle,
        velocity: speed.clamp(-20.0, 20.0),
      );
    }
    // Only now: with the knob on its way, the lens waits for it to arrive.
    _held(false);
    if (next == widget.value) return;
    if (next != _side) Haptics.tap();
    widget.onChanged!(next);
    // The owner may refuse, a permission dialog for one. Then the knob goes
    // back to what is true.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _settle();
    });
  }

  @override
  void dispose() {
    _lens.dispose();
    _knob.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    final enabled = widget.enabled;

    Widget control = RepaintBoundary(
      child: CustomPaint(
        size: const Size(DragSwitch.trackWidth, DragSwitch.trackHeight),
        painter: _SwitchPainter(
          lens: _lens,
          clear: KnobLens.clearIn(context),
          trackOn: dark ? AppColors.darkSage : AppColors.sage,
          trackOff: dark
              ? Colors.white.withValues(alpha: 0.20)
              : AppColors.ink.withValues(alpha: 0.18),
          knobOn: dark ? AppColors.darkOnAccent : AppColors.white,
          opacity: enabled ? 1 : 0.45,
          ring: _focused ? context.accent.border : null,
        ),
      ),
    );
    control = Stack(
      clipBehavior: Clip.none,
      children: [
        control,
        if (KnobLens.clearIn(context))
          Positioned.fill(
            child: KnobLensView(
              lens: _lens,
              trackHeight: DragSwitch.trackHeight,
            ),
          ),
      ],
    );

    control = FocusableActionDetector(
      enabled: enabled && widget.includeSemantics,
      mouseCursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
      onShowFocusHighlight: (value) => setState(() => _focused = value),
      actions: <Type, Action<Intent>>{
        ActivateIntent: CallbackAction<ActivateIntent>(
          onInvoke: (_) => _toggle(),
        ),
      },
      child: Listener(
        onPointerDown: (_) => _held(true),
        onPointerUp: (_) => _held(false),
        onPointerCancel: (_) => _held(false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTap: enabled ? _tap : null,
          // A list took the touch.
          onTapCancel: enabled ? () => _held(false) : null,
          onHorizontalDragStart: enabled ? _dragStart : null,
          onHorizontalDragUpdate: enabled ? _dragUpdate : null,
          onHorizontalDragEnd: enabled ? _dragEnd : null,
          onHorizontalDragCancel: enabled
              ? () {
                  _dragging = false;
                  _held(false);
                }
              : null,
          child: SizedBox(
            width: DragSwitch.trackWidth,
            height: AppLayout.minTouchTarget,
            child: Center(child: control),
          ),
        ),
      ),
    );

    if (!widget.includeSemantics) return ExcludeSemantics(child: control);

    return Semantics(
      container: true,
      toggled: widget.value,
      enabled: enabled,
      label: widget.semanticLabel,
      hint: widget.semanticHint,
      // The action is restated here because the child's semantics are
      // excluded; without it the node would describe a switch nobody can
      // activate with assistive technology.
      onTap: enabled ? _toggle : null,
      excludeSemantics: true,
      child: control,
    );
  }
}

class _SwitchPainter extends CustomPainter {
  _SwitchPainter({
    required this.lens,
    required this.clear,
    required this.trackOn,
    required this.trackOff,
    required this.knobOn,
    required this.opacity,
    required this.ring,
  }) : super(repaint: lens);

  final KnobLens lens;

  /// Whether the knob gives way to the lens. If not, it stays solid and swells.
  final bool clear;
  final Color trackOn;
  final Color trackOff;
  final Color knobOn;
  final double opacity;
  final Color? ring;

  @override
  void paint(Canvas canvas, Size size) {
    Color faded(Color c, [double by = 1]) =>
        c.withValues(alpha: c.a * opacity * by);
    final p = lens.knob.value.clamp(0.0, 1.0);
    final track = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(size.height / 2),
    );
    canvas.drawRRect(
      track,
      Paint()..color = faded(Color.lerp(trackOff, trackOn, p)!),
    );

    final solid = clear ? lens.solid : 1.0;
    if (solid > 0) {
      final body = lens.shape(clear ? lens.lift.value : lens.lift.value * 0.12);
      final knob = RRect.fromRectAndRadius(
        body,
        Radius.circular(body.height / 2),
      );
      canvas
        ..drawRRect(
          knob.shift(const Offset(0, 2)),
          Paint()
            ..color = Colors.black.withValues(alpha: 0.18 * opacity * solid)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
        )
        ..drawRRect(
          knob,
          Paint()
            ..color = faded(Color.lerp(AppColors.white, knobOn, p)!, solid),
        );
    }
    final ring = this.ring;
    if (ring != null) {
      canvas.drawRRect(
        track.inflate(3),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = ring,
      );
    }
  }

  @override
  bool shouldRepaint(_SwitchPainter old) =>
      old.lens != lens ||
      old.clear != clear ||
      old.trackOn != trackOn ||
      old.trackOff != trackOff ||
      old.knobOn != knobOn ||
      old.opacity != opacity ||
      old.ring != ring;
}

/// A title, a muted description and a trailing [DragSwitch], over a hairline.
///
/// The whole row is the control: the switch itself is 60 points wide on a 342
/// point row. The switch at its end can still be dragged.
class SwitchRow extends StatelessWidget {
  const SwitchRow({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
    this.symbol,
    this.description,
    this.showDivider = true,
    this.titleStyle,
    this.descriptionStyle,
  });

  /// Vertical padding of an inset-grouped row.
  static const double verticalPadding = 12;

  /// Gap between the copy and the switch.
  static const double gap = 14;

  final String title;

  /// A picture of what is switched, by `AppSymbol` name.
  final String? symbol;
  final String? description;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final bool showDivider;

  /// Set only where a dense page measures its own value; the defaults are the
  /// design's.
  final TextStyle? titleStyle;
  final TextStyle? descriptionStyle;

  bool get enabled => onChanged != null;

  void _toggle() {
    Haptics.tap();
    onChanged!(!value);
  }

  @override
  Widget build(BuildContext context) {
    final muted = context.mutedColor;
    final picture = symbol == null ? null : AppSymbol(symbol!, size: 40);
    // Large words need the width more than the picture does.
    final stacked = MediaQuery.textScalerOf(context).scale(10) > 13;

    return Semantics(
      container: true,
      toggled: value,
      enabled: enabled,
      label: title,
      hint: description,
      onTap: enabled ? _toggle : null,
      excludeSemantics: true,
      child: SpringPressable(
        onTap: enabled ? _toggle : null,
        haptic: false,
        growth: 0,
        // The switch answers the finger. A lit row under it would be two answers.
        glowColor: Colors.transparent,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: showDivider && RowDividers.of(context)
                ? Border(
                    bottom: BorderSide(
                      color: GlassTokens.separator(
                        Theme.of(context).brightness,
                      ),
                      width: 0.5,
                    ),
                  )
                : null,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: verticalPadding),
            child: Row(
              children: [
                if (picture != null && !stacked) ...[
                  picture,
                  const SizedBox(width: AppSpacing.md),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (picture != null && stacked) ...[
                        picture,
                        const SizedBox(height: AppSpacing.sm),
                      ],
                      Text(
                        title,
                        style:
                            titleStyle ??
                            AppTextStyles.body(
                              fontSize: 16,
                              height: 1.3,
                              letterSpacing: -0.2,
                              fontWeight: FontWeight.w500,
                            ).copyWith(
                              color: enabled
                                  ? context.inkColor
                                  : context.subtleColor,
                            ),
                      ),
                      if (description != null)
                        Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.xs),
                          child: Text(
                            description!,
                            style:
                                descriptionStyle ??
                                AppTextStyles.body(
                                  fontSize: 13,
                                  height: 1.4,
                                ).copyWith(color: muted),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: gap),
                AppToggle(
                  value: value,
                  onChanged: onChanged,
                  includeSemantics: false,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
