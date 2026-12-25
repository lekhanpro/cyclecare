import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/services/haptics.dart';
import '../core/theme/cyclecare_theme.dart';
import 'list_row.dart' show RowDividers;
import 'motion.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Switches
//
// A 51 by 31 capsule with a 27 point knob, in a 48 point target. The knob can
// be tapped, flicked or dragged. It widens under a finger, stretches with its
// speed, and squashes against the end it lands on instead of stopping dead.
//
//  * On is sage, not the accent: "on" is a state, not an action.
//  * Dark mode's track is a pale sage on which a white knob measures 1.4:1, so
//    the knob darkens as it crosses. Every colour follows the knob's position,
//    so nothing flips halfway.
//  * It is one painter on one spring: moving it rebuilds nothing.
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

  static const double trackWidth = 51;
  static const double trackHeight = 31;
  static const double trackInset = 2;

  /// 27, from the track height less its inset on both edges.
  static const double knobSize = trackHeight - trackInset * 2;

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
      DragSwitch.trackWidth - DragSwitch.trackInset * 2 - DragSwitch.knobSize;

  late final SpringValue _knob = SpringValue(
    vsync: this,
    initial: widget.value ? 1 : 0,
  );
  late final SpringValue _hold = SpringValue(vsync: this);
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

  void _held(bool held) {
    if (!widget.enabled) return;
    if (_reduced) {
      _hold.jumpTo(held ? 1 : 0);
    } else {
      _hold.animateTo(
        held ? 1 : 0,
        held ? AppSprings.press : AppSprings.release,
      );
    }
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
    _held(false);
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
    _knob.dispose();
    _hold.dispose();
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
          knob: _knob,
          hold: _hold,
          trackOn: dark ? AppColors.darkSage : AppColors.sage,
          trackOff: dark
              ? Colors.white.withValues(alpha: 0.20)
              : AppColors.ink.withValues(alpha: 0.18),
          knobOn: dark ? AppColors.darkOnAccent : AppColors.white,
          opacity: enabled ? 1 : 0.45,
          mirrored: _forward < 0,
          ring: _focused ? context.accent.border : null,
        ),
      ),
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
          onTap: enabled ? _toggle : null,
          // A list took the touch.
          onTapCancel: enabled ? () => _held(false) : null,
          onHorizontalDragStart: enabled ? _dragStart : null,
          onHorizontalDragUpdate: enabled ? _dragUpdate : null,
          onHorizontalDragEnd: enabled ? _dragEnd : null,
          onHorizontalDragCancel: enabled ? () => _held(false) : null,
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
    required this.knob,
    required this.hold,
    required this.trackOn,
    required this.trackOff,
    required this.knobOn,
    required this.opacity,
    required this.mirrored,
    required this.ring,
  }) : super(repaint: Listenable.merge([knob, hold]));

  final SpringValue knob;
  final SpringValue hold;
  final Color trackOn;
  final Color trackOff;
  final Color knobOn;
  final double opacity;
  final bool mirrored;
  final Color? ring;

  @override
  void paint(Canvas canvas, Size size) {
    if (mirrored) {
      canvas
        ..translate(size.width, 0)
        ..scale(-1, 1);
    }
    Color faded(Color c) => c.withValues(alpha: c.a * opacity);
    final raw = knob.value;
    final p = raw.clamp(0.0, 1.0);
    final track = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(size.height / 2),
    );
    canvas.drawRRect(
      track,
      Paint()..color = faded(Color.lerp(trackOff, trackOn, p)!),
    );

    const inset = DragSwitch.trackInset;
    const side = DragSwitch.knobSize;
    final beyond = (raw - p).abs();
    // Wider while held and with speed, narrower against an end.
    final width =
        side +
        4 * hold.value.clamp(0.0, 1.2) +
        math.min(knob.velocity.abs() * 0.7, 6) -
        math.min(beyond * 34, 5);
    final left = inset + (size.width - inset * 2 - width) * p;
    final tall = math.min(beyond * 6, 1.0);
    final body = RRect.fromRectAndRadius(
      Rect.fromLTWH(left, inset - tall, width, side + tall * 2),
      const Radius.circular(side / 2 + 1),
    );
    canvas
      ..drawRRect(
        body.shift(const Offset(0, 2)),
        Paint()
          ..color = Colors.black.withValues(alpha: 0.18 * opacity)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      )
      ..drawRRect(
        body,
        Paint()..color = faded(Color.lerp(AppColors.white, knobOn, p)!),
      );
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
      old.trackOn != trackOn ||
      old.trackOff != trackOff ||
      old.knobOn != knobOn ||
      old.opacity != opacity ||
      old.mirrored != mirrored ||
      old.ring != ring;
}

/// A title, a muted description and a trailing [DragSwitch], over a hairline.
///
/// The whole row is the control: the switch itself is 51 points wide on a 342
/// point row. The switch at its end can still be dragged.
class SwitchRow extends StatelessWidget {
  const SwitchRow({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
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
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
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
