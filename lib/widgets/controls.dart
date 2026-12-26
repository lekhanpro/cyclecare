import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/services/haptics.dart';
import '../core/theme/cyclecare_theme.dart';
import 'app_chip.dart';
import 'glass.dart';
import 'knob_lens.dart';
import 'level_icon.dart';
import 'motion.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Input controls
//
//   GlassSlider       a value on a scale, dragged, tapped or stepped
//   NumberStepper     an exact number, one step at a time
//   ChoiceTile        one option as an icon and a word, with an optional level
//   ChoiceChipGroup   a wrapping set of options, one or many
//
// A value nobody has entered is null, and looks and reads as "not set". It is
// never drawn as zero or as "none".
// ─────────────────────────────────────────────────────────────────────────────

/// A slider whose white thumb lifts into a clear lens under the finger.
///
/// The thumb stays exactly under a finger and springs everywhere else: to a
/// tapped point, to a value set from outside, and onto its step on release.
class GlassSlider extends StatefulWidget {
  const GlassSlider({
    super.key,
    required this.value,
    required this.onChanged,
    required this.semanticLabel,
    this.min = 0,
    this.max = 1,
    this.divisions,
    this.onChangeEnd,
    this.semanticValue,
    this.activeColor,
  }) : assert(max > min);

  final double value;

  /// Called for each step crossed (or each movement without [divisions]).
  final ValueChanged<double>? onChanged;
  final ValueChanged<double>? onChangeEnd;
  final double min;
  final double max;

  /// Number of steps. Null is continuous.
  final int? divisions;
  final String semanticLabel;

  /// What a screen reader says for a value: "Day 12", "6.5 hours".
  final String Function(double value)? semanticValue;
  final Color? activeColor;

  @override
  State<GlassSlider> createState() => _GlassSliderState();
}

class _GlassSliderState extends State<GlassSlider>
    with TickerProviderStateMixin {
  late final SpringValue _at = SpringValue(
    vsync: this,
    initial: _fraction(widget.value),
  );
  late final KnobLens _lens = KnobLens(vsync: this, knob: _at, shape: _shape);
  bool _dragging = false;
  bool _focused = false;
  double _finger = 0;
  double _sent = 0;

  bool get _enabled => widget.onChanged != null;
  bool get _reduced => Motion.of(context).reduced;
  bool get _mirrored => Directionality.of(context) == TextDirection.rtl;

  double _fraction(double value) =>
      ((value - widget.min) / (widget.max - widget.min)).clamp(0.0, 1.0);

  double _valueAt(double fraction) {
    final steps = widget.divisions;
    final t = steps == null || steps <= 0
        ? fraction
        : (fraction * steps).round() / steps;
    return widget.min + t * (widget.max - widget.min);
  }

  @override
  void didUpdateWidget(GlassSlider old) {
    super.didUpdateWidget(old);
    if (!_dragging) _moveTo(_fraction(widget.value));
  }

  void _moveTo(double fraction) {
    if (_reduced) {
      _at.jumpTo(fraction);
    } else {
      _at.animateTo(fraction, AppSprings.toggle);
    }
  }

  /// The thumb, lifted by [lift]. The painter and the lens both draw this.
  Rect _shape(double lift) {
    final width = context.size?.width ?? 0;
    const half = _SliderPainter.thumb / 2;
    final x = half + (width - half * 2) * _at.value.clamp(0.0, 1.0);
    final body = KnobLens.grow(
      Offset(_mirrored ? width - x : x, AppLayout.minTouchTarget / 2),
      const Size.square(_SliderPainter.thumb),
      _SliderPainter.held,
      lift,
    );
    // Stretches with its speed.
    final speed = math.min(_at.velocity.abs() * 2.2, 8.0);
    return Rect.fromCenter(
      center: body.center,
      width: body.width + speed,
      height: body.height - speed * 0.3,
    );
  }

  void _held(bool held) {
    if (!mounted) return;
    if (held) {
      _lens.raise(animate: !_reduced);
    } else {
      _lens.lower();
    }
  }

  double _fractionAt(Offset local) {
    final width = context.size!.width - _SliderPainter.thumb;
    final t = (local.dx - _SliderPainter.thumb / 2) / math.max(1, width);
    return (_mirrored ? 1 - t : t).clamp(0.0, 1.0);
  }

  void _send(double fraction) {
    final value = _valueAt(fraction);
    if (value == _sent) return;
    _sent = value;
    if (widget.divisions != null) Haptics.scrub();
    widget.onChanged!(value);
  }

  void _start(DragStartDetails details) {
    _dragging = true;
    _sent = widget.value;
    _held(true);
    _finger = _at.value;
    _follow(_fractionAt(details.localPosition), catchUp: true);
  }

  void _update(DragUpdateDetails details) =>
      _follow(_fractionAt(details.localPosition));

  void _follow(double fraction, {bool catchUp = false}) {
    // Picked up away from the thumb: the thumb runs to the finger, then sticks.
    final far = (fraction - _finger).abs() > 0.04;
    _finger = fraction;
    if ((catchUp && far || _at.isAnimating) && !_reduced) {
      _at.animateTo(fraction, AppSprings.track);
    } else {
      _at.jumpTo(fraction);
    }
    _send(fraction);
  }

  void _end() {
    if (!_dragging) return;
    _dragging = false;
    // The thumb sets off first, so the lens lands once it is there.
    _moveTo(_fraction(_valueAt(_finger)));
    _held(false);
    widget.onChangeEnd?.call(_valueAt(_finger));
  }

  void _tap(TapUpDetails details) {
    final fraction = _fractionAt(details.localPosition);
    _sent = widget.value;
    _moveTo(_fraction(_valueAt(fraction)));
    _send(fraction);
    widget.onChangeEnd?.call(_valueAt(fraction));
  }

  double get _step =>
      (widget.max - widget.min) / (widget.divisions ?? 20).clamp(1, 1000);

  void _nudge(int direction) {
    final next = (widget.value + direction * _step).clamp(
      widget.min,
      widget.max,
    );
    if (next == widget.value) return;
    Haptics.selection();
    widget.onChanged!(next);
    widget.onChangeEnd?.call(next);
  }

  String _say(double value) =>
      widget.semanticValue?.call(value) ??
      (value == value.roundToDouble()
          ? value.round().toString()
          : value.toStringAsFixed(1));

  @override
  void dispose() {
    _lens.dispose();
    _at.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    final accent = context.accent;
    final enabled = _enabled;
    double clamped(int direction) =>
        (widget.value + direction * _step).clamp(widget.min, widget.max);

    return Semantics(
      container: true,
      slider: true,
      enabled: enabled,
      label: widget.semanticLabel,
      value: _say(widget.value),
      increasedValue: enabled ? _say(clamped(1)) : null,
      decreasedValue: enabled ? _say(clamped(-1)) : null,
      onIncrease: enabled ? () => _nudge(1) : null,
      onDecrease: enabled ? () => _nudge(-1) : null,
      excludeSemantics: true,
      child: FocusableActionDetector(
        enabled: enabled,
        onShowFocusHighlight: (value) => setState(() => _focused = value),
        shortcuts: <ShortcutActivator, Intent>{
          const SingleActivator(LogicalKeyboardKey.arrowRight): _NudgeIntent(
            _mirrored ? -1 : 1,
          ),
          const SingleActivator(LogicalKeyboardKey.arrowLeft): _NudgeIntent(
            _mirrored ? 1 : -1,
          ),
        },
        actions: <Type, Action<Intent>>{
          _NudgeIntent: CallbackAction<_NudgeIntent>(
            onInvoke: (intent) => _nudge(intent.direction),
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTapUp: enabled ? _tap : null,
          onHorizontalDragStart: enabled ? _start : null,
          onHorizontalDragUpdate: enabled ? _update : null,
          onHorizontalDragEnd: enabled ? (_) => _end() : null,
          onHorizontalDragCancel: enabled ? _end : null,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              RepaintBoundary(
                child: CustomPaint(
                  size: const Size(double.infinity, AppLayout.minTouchTarget),
                  painter: _SliderPainter(
                    lens: _lens,
                    clear: KnobLens.clearIn(context),
                    active: (widget.activeColor ?? accent.fill).withValues(
                      alpha: enabled ? 1 : 0.4,
                    ),
                    track: dark
                        ? Colors.white.withValues(alpha: 0.16)
                        : AppColors.ink.withValues(alpha: 0.12),
                    knob: dark ? AppColors.darkText : Colors.white,
                    divisions: widget.divisions,
                    mirrored: _mirrored,
                    ring: _focused ? accent.border : null,
                  ),
                ),
              ),
              if (KnobLens.clearIn(context))
                Positioned.fill(
                  child: KnobLensView(
                    lens: _lens,
                    trackHeight: _SliderPainter.bar,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NudgeIntent extends Intent {
  const _NudgeIntent(this.direction);
  final int direction;
}

class _SliderPainter extends CustomPainter {
  _SliderPainter({
    required this.lens,
    required this.clear,
    required this.active,
    required this.track,
    required this.knob,
    required this.divisions,
    required this.mirrored,
    required this.ring,
  }) : super(repaint: lens);

  static const double thumb = 26;
  static const Size held = Size(46, 34);
  static const double bar = 6;

  final KnobLens lens;

  /// Whether the thumb gives way to the lens. If not, it stays solid and swells.
  final bool clear;
  final Color active;
  final Color track;
  final Color knob;
  final int? divisions;
  final bool mirrored;
  final Color? ring;

  @override
  void paint(Canvas canvas, Size size) {
    if (mirrored) {
      canvas
        ..translate(size.width, 0)
        ..scale(-1, 1);
    }
    final lift = lens.lift.value.clamp(0.0, 1.2);
    final y = size.height / 2;
    const left = thumb / 2;
    final right = size.width - thumb / 2;
    final x = left + (right - left) * lens.knob.value.clamp(0.0, 1.0);
    final thick = bar + 2 * lift;
    RRect span(double from, double to) => RRect.fromLTRBR(
      from,
      y - thick / 2,
      to,
      y + thick / 2,
      Radius.circular(thick / 2),
    );
    canvas
      ..drawRRect(span(left - 4, right + 4), Paint()..color = track)
      ..drawRRect(span(left - 4, x), Paint()..color = active);

    // Steps are marked only where they are far enough apart to be told apart.
    final steps = divisions;
    if (steps != null && (right - left) / steps >= 14) {
      for (var i = 0; i <= steps; i++) {
        final dot = left + (right - left) * i / steps;
        if ((dot - x).abs() < thumb * 0.6) continue;
        canvas.drawCircle(
          Offset(dot, y),
          1.4,
          Paint()
            ..color = dot < x
                ? Colors.white.withValues(alpha: 0.7)
                : active.withValues(alpha: 0.35),
        );
      }
    }

    final shape = lens.shape(clear ? lift : lift * 0.2);
    // The canvas is already mirrored; the shape is where the thumb is on screen.
    final body = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(x, y),
        width: shape.width,
        height: shape.height,
      ),
      const Radius.circular(thumb),
    );
    final solid = clear ? lens.solid : 1.0;
    if (solid > 0) {
      canvas
        ..drawRRect(
          body.shift(const Offset(0, 2)),
          Paint()
            ..color = Colors.black.withValues(alpha: 0.20 * solid)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
        )
        ..drawRRect(body, Paint()..color = knob.withValues(alpha: solid))
        ..drawRRect(
          body.deflate(0.5),
          Paint()
            ..style = PaintingStyle.stroke
            ..color = active.withValues(alpha: 0.22 * solid),
        );
    }
    final ring = this.ring;
    if (ring != null) {
      canvas.drawRRect(
        body.inflate(3),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = ring,
      );
    }
  }

  @override
  bool shouldRepaint(_SliderPainter old) =>
      old.lens != lens ||
      old.clear != clear ||
      old.active != active ||
      old.track != track ||
      old.knob != knob ||
      old.divisions != divisions ||
      old.mirrored != mirrored ||
      old.ring != ring;
}

/// An exact number with a button either side. Hold a button to run.
///
/// A null [value] shows [placeholder]; the first press starts at [initial].
class NumberStepper extends StatefulWidget {
  const NumberStepper({
    super.key,
    required this.value,
    required this.onChanged,
    required this.semanticLabel,
    this.min = 0,
    this.max = 99,
    this.step = 1,
    this.initial,
    this.format,
    this.placeholder = 'Not set',
  });

  final num? value;
  final ValueChanged<num>? onChanged;
  final String semanticLabel;
  final num min;
  final num max;
  final num step;

  /// The first value a press gives when there is none yet. Defaults to [min].
  final num? initial;

  /// How the number is written and read: `(v) => '$v ml'`.
  final String Function(num value)? format;
  final String placeholder;

  @override
  State<NumberStepper> createState() => _NumberStepperState();
}

class _NumberStepperState extends State<NumberStepper> {
  Timer? _run;
  int _ticks = 0;

  /// Which way the number last moved, so it slides the same way.
  int _direction = 1;

  num? _next(int direction) {
    final value = widget.value;
    if (value == null) {
      return (widget.initial ?? widget.min).clamp(widget.min, widget.max);
    }
    final next = (value + direction * widget.step).clamp(
      widget.min,
      widget.max,
    );
    return next == value ? null : next;
  }

  void _change(int direction) {
    final next = _next(direction);
    if (next == null || widget.onChanged == null) {
      _stop();
      return;
    }
    Haptics.selection();
    setState(() => _direction = direction);
    widget.onChanged!(next);
  }

  void _startRun(int direction) {
    _stop();
    _ticks = 0;
    void tick() {
      _change(direction);
      if (_next(direction) == null) return;
      _ticks++;
      // Eases into its run: 180 ms a step at first, 60 once it is going.
      _run = Timer(
        Duration(milliseconds: math.max(60, 180 - _ticks * 12)),
        tick,
      );
    }

    tick();
  }

  void _stop() {
    _run?.cancel();
    _run = null;
  }

  String _write(num? value) => value == null
      ? widget.placeholder
      : widget.format?.call(value) ??
            (value is int || value == value.roundToDouble()
                ? '${value.round()}'
                : value.toStringAsFixed(1));

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  Widget _button(int direction, IconData icon, String label) {
    final enabled = widget.onChanged != null && _next(direction) != null;
    return Listener(
      onPointerUp: (_) => _stop(),
      onPointerCancel: (_) => _stop(),
      child: SpringPressable(
        onTap: enabled ? () => _change(direction) : null,
        onLongPress: enabled ? () => _startRun(direction) : null,
        enabled: enabled,
        haptic: false,
        semanticLabel: label,
        excludeChildSemantics: true,
        growth: 6,
        stretch: 0.2,
        glowInset: 4,
        borderRadius: BorderRadius.circular(AppRadii.pill),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: DecoratedBox(
            decoration: glassThumbDecoration(context),
            child: SizedBox.square(
              dimension: 40,
              child: Icon(
                icon,
                size: 18,
                color: enabled
                    ? context.accent.text
                    : context.inkColor.withValues(alpha: 0.32),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final enabled = widget.onChanged != null;
    final value = widget.value;
    final up = _next(1);
    final down = _next(-1);
    final text = _write(value);
    final reduced = Motion.of(context).reduced;

    return Semantics(
      container: true,
      label: widget.semanticLabel,
      value: text,
      increasedValue: enabled && up != null ? _write(up) : null,
      decreasedValue: enabled && down != null ? _write(down) : null,
      onIncrease: enabled && up != null ? () => _change(1) : null,
      onDecrease: enabled && down != null ? () => _change(-1) : null,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: GlassTokens.well(brightness),
          shape: const StadiumBorder(),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _button(-1, AppIcons.minus, 'Less'),
            Flexible(
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 56),
                child: ClipRect(
                  child: AnimatedSwitcher(
                    duration: Motion.of(context)(AppDurations.fast),
                    switchInCurve: AppCurves.out,
                    switchOutCurve: AppCurves.out,
                    transitionBuilder: (child, animation) {
                      if (reduced) return child;
                      final entering = child.key == ValueKey<String>(text);
                      return FadeTransition(
                        opacity: animation,
                        child: SlideTransition(
                          position: Tween<Offset>(
                            begin: Offset(
                              0,
                              0.55 * _direction * (entering ? 1 : -1),
                            ),
                            end: Offset.zero,
                          ).animate(animation),
                          child: child,
                        ),
                      );
                    },
                    child: Padding(
                      key: ValueKey<String>(text),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.xs,
                      ),
                      child: Text(
                        text,
                        textAlign: TextAlign.center,
                        style:
                            AppTextStyles.body(
                              fontSize: value == null ? 14 : 17,
                              height: 1.25,
                              letterSpacing: -0.2,
                              fontWeight: value == null
                                  ? FontWeight.w500
                                  : FontWeight.w700,
                            ).copyWith(
                              color: value == null
                                  ? context.mutedColor
                                  : context.inkColor,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            _button(1, AppIcons.plus, 'More'),
          ],
        ),
      ),
    );
  }
}

/// One option as an icon and a word.
///
/// Selected is carried by the fill, the edge, the weight and a check, so it
/// reads without colour. Give it a [level] to fill the icon from the bottom.
class ChoiceTile extends StatelessWidget {
  const ChoiceTile({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.level,
    this.tone,
    this.exclusive = false,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final IconData? icon;
  final double? level;

  /// A phase or category hue for the icon and edge. Defaults to the accent.
  final Color? tone;

  /// True where only one of the set can be selected.
  final bool exclusive;

  @override
  Widget build(BuildContext context) {
    final accent = context.accent;
    final dark = context.isDark;
    final tone = this.tone;
    final surface = tone == null
        ? accent.surface
        : Color.alphaBlend(
            tone.withValues(alpha: dark ? 0.28 : 0.14),
            context.cardColor,
          );
    Color readable(Color on, Color fallback) => tone == null
        ? fallback
        : AppContrast.readable(tone, surface: on, isDark: dark);
    final ink = selected
        ? readable(surface, accent.onSurface)
        : context.inkColor;
    final glyph = selected ? ink : readable(context.cardColor, accent.text);
    final radius = BorderRadius.circular(AppRadii.control + 4);

    return SpringPressable(
      onTap: onTap == null
          ? null
          : () {
              Haptics.selection();
              onTap!();
            },
      enabled: onTap != null,
      haptic: false,
      selected: selected,
      inMutuallyExclusiveGroup: exclusive,
      semanticLabel: label,
      excludeChildSemantics: true,
      growth: 4,
      borderRadius: radius,
      child: AnimatedContainer(
        duration: Motion.of(context)(AppDurations.fast),
        curve: AppCurves.out,
        constraints: const BoxConstraints(minHeight: 76),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xs,
          vertical: AppSpacing.md,
        ),
        decoration: GlassDecoration.of(
          context,
          material: GlassMaterial.regular,
          borderRadius: radius,
          tint: selected ? surface : null,
          borderColor: selected
              ? readable(context.cardColor, accent.border)
              : null,
        ),
        foregroundDecoration: selected ? _CheckBadge(color: ink) : null,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              level == null
                  ? Icon(icon, size: 26, color: glyph)
                  : LevelIcon(icon: icon!, level: level!, color: glyph),
              const SizedBox(height: AppSpacing.sm - 2),
            ],
            Text(
              label,
              textAlign: TextAlign.center,
              style: AppTextStyles.body(
                fontSize: 13,
                height: 1.25,
                letterSpacing: -0.1,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ).copyWith(color: ink),
            ),
          ],
        ),
      ),
    );
  }
}

/// A small tick in the top corner, so a selected tile reads without colour and
/// its label keeps its full width.
class _CheckBadge extends Decoration {
  const _CheckBadge({required this.color});

  final Color color;

  @override
  Decoration? lerpFrom(Decoration? a, double t) => this;

  @override
  Decoration? lerpTo(Decoration? b, double t) => t < 0.5 ? this : b;

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) =>
      _CheckBadgePainter(color);

  @override
  bool operator ==(Object other) =>
      other is _CheckBadge && other.color == color;

  @override
  int get hashCode => color.hashCode;
}

class _CheckBadgePainter extends BoxPainter {
  _CheckBadgePainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Offset offset, ImageConfiguration configuration) {
    final size = configuration.size ?? Size.zero;
    final end = configuration.textDirection == TextDirection.rtl
        ? 13.0
        : size.width - 13;
    final centre = offset + Offset(end, 13);
    canvas.drawPath(
      Path()
        ..moveTo(centre.dx - 4, centre.dy)
        ..lineTo(centre.dx - 1, centre.dy + 3)
        ..lineTo(centre.dx + 4.5, centre.dy - 3.5),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = color,
    );
  }
}

/// One option in a [ChoiceChipGroup].
@immutable
class Choice<T> {
  const Choice(this.value, this.label, {this.icon, this.level, this.tone});

  final T value;
  final String label;
  final IconData? icon;

  /// 0 to 1: fills the icon from the bottom.
  final double? level;
  final Color? tone;
}

/// A set of options, any number of which can be on.
///
/// [columns] lays them out as equal tiles; without it they are chips that wrap.
/// Set [single] where picking one clears the others. Tapping the selected one
/// again always clears it, so an answer can be taken back.
class ChoiceChipGroup<T> extends StatelessWidget {
  const ChoiceChipGroup({
    super.key,
    required this.choices,
    required this.selected,
    required this.onChanged,
    this.single = false,
    this.columns,
    this.semanticLabel,
  });

  final List<Choice<T>> choices;
  final Set<T> selected;
  final ValueChanged<Set<T>>? onChanged;
  final bool single;

  /// Tiles per row at normal text size. Larger text uses fewer.
  final int? columns;
  final String? semanticLabel;

  void _toggle(T value) {
    final on = selected.contains(value);
    onChanged!(
      <T>{if (!single) ...selected, if (!on) value}
        ..removeWhere((v) => on && v == value),
    );
  }

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    label: semanticLabel,
    child: columns == null ? _chips(context) : _tiles(context),
  );

  Widget _tiles(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      const gap = AppSpacing.sm;
      final scale = MediaQuery.textScalerOf(context).scale(13) / 13;
      final fit = (constraints.maxWidth / (62 * scale)).floor();
      final count = math.max(1, math.min(columns!, fit));
      final width = (constraints.maxWidth - gap * (count - 1)) / count;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final choice in choices)
            SizedBox(
              // Rounded down, so rounding never pushes a tile onto a new row.
              width: width.floorToDouble(),
              child: ChoiceTile(
                label: choice.label,
                icon: choice.icon,
                level: choice.level,
                tone: choice.tone,
                exclusive: single,
                selected: selected.contains(choice.value),
                onTap: onChanged == null ? null : () => _toggle(choice.value),
              ),
            ),
        ],
      );
    },
  );

  Widget _chips(BuildContext context) => Wrap(
    spacing: AppSpacing.sm,
    runSpacing: AppSpacing.sm,
    children: [
      for (final choice in choices)
        SelectableChip(
          label: choice.label,
          icon: choice.icon,
          level: choice.level,
          accent: choice.tone,
          exclusive: single,
          selected: selected.contains(choice.value),
          onSelected: onChanged == null ? null : (_) => _toggle(choice.value),
        ),
    ],
  );
}
