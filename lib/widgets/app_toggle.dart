import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/services/haptics.dart';
import '../core/theme/cyclecare_theme.dart';
import 'glass.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Toggles
//
// The iOS switch, in the Liquid Glass direction: a 51×31 capsule track with a
// 27pt white knob that carries a soft two-layer shadow. The track is a
// recessed glass well when off and the palette's sage when on (sage, not the
// accent, because "on" is a state, not a brand moment — and it is the colour
// every settings spec in the redesign uses).
//
//  * The painted track is 31 tall; the *gesture* target is 48, because a 31pt
//    tap target fails the project's touch-target invariant. The extra height
//    is transparent.
//  * Dark mode's ON track is the pale sage token (#acd1b9). A white knob on it
//    measures about 1.4:1 and disappears, so dark mode's knob is the dark ink
//    the design puts on its pale `.dark .primary` fill.
//  * The knob travels in 190ms on the strong ease-out; under reduced motion it
//    moves instantly. Its position is the signal, so the state still reads
//    with colour removed.
// ─────────────────────────────────────────────────────────────────────────────

/// The iOS-style switch. A switch, not a checkbox: the knob's position is the
/// signal, so it still reads with colour removed.
class AppToggle extends StatelessWidget {
  const AppToggle({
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

  void _toggle() {
    Haptics.selection();
    onChanged!(!value);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final motion = Motion.of(context);

    final trackOn = isDark ? AppColors.darkSage : AppColors.sage;
    final trackOff = isDark
        ? Colors.white.withValues(alpha: 0.18)
        : AppColors.ink.withValues(alpha: 0.14);
    final knobColor = value && isDark
        ? AppColors.darkOnAccent
        : AppColors.white;

    // The knob is a drop of glass: it stretches along the track while it
    // travels and settles on the Liquid Glass spring. Under reduced motion it
    // jumps; its position alone carries the state.
    const travel = trackWidth - trackInset * 2 - knobSize;
    Widget control = TweenAnimationBuilder<double>(
      tween: Tween<double>(end: value ? 1 : 0),
      duration: motion(AppDurations.normal),
      curve: AppCurves.liquid,
      builder: (context, t, _) {
        final p = t.clamp(0.0, 1.0);
        final moving = !motion.reduced && p > 0.02 && p < 0.98;
        final stretch = moving ? math.sin(math.pi * p) * 9 : 0.0;
        final knobWidth = knobSize + stretch;
        final left = (t * travel - stretch / 2).clamp(
          0.0,
          travel + knobSize - knobWidth,
        );
        final track = Color.lerp(trackOff, trackOn, p)!;
        return Container(
          width: trackWidth,
          height: trackHeight,
          padding: const EdgeInsets.all(trackInset),
          decoration: ShapeDecoration(
            color: track,
            shape: const StadiumBorder(),
          ),
          child: Stack(
            children: [
              Positioned(
                left: left,
                top: 0,
                width: knobWidth,
                height: knobSize,
                child: DecoratedBox(
                  decoration: GlassDecoration(
                    // In flight the knob turns to clear glass, so the track
                    // colour shows through it; at rest it is solid.
                    fill: moving
                        ? knobColor.withValues(alpha: isDark ? 0.78 : 0.72)
                        : knobColor,
                    borderRadius: BorderRadius.circular(AppRadii.pill),
                    rimTop: Colors.white.withValues(alpha: isDark ? 0.5 : 1),
                    rimBottom: Colors.white.withValues(
                      alpha: isDark ? 0.1 : 0.6,
                    ),
                    rimWidth: 0.8,
                    glow: moving ? (isDark ? 0.2 : 0.9) : 0,
                    shadows: [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: isDark ? 0.30 : 0.12,
                        ),
                        blurRadius: 1,
                        offset: const Offset(0, 1),
                      ),
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: isDark ? 0.30 : 0.14,
                        ),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );

    if (!enabled) {
      control = Opacity(opacity: 0.45, child: control);
    }

    final target = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: enabled ? _toggle : null,
      child: SizedBox(
        width: trackWidth,
        height: AppLayout.minTouchTarget,
        child: Center(child: control),
      ),
    );

    if (!includeSemantics) return ExcludeSemantics(child: target);

    return Semantics(
      container: true,
      toggled: value,
      enabled: enabled,
      label: semanticLabel,
      hint: semanticHint,
      // The action is restated here because the child's semantics are
      // excluded; without it the node would describe a switch nobody can
      // activate with assistive technology.
      onTap: enabled ? _toggle : null,
      excludeSemantics: true,
      child: target,
    );
  }
}

/// The design's `.sp-switch-row`: a title, a muted description and a trailing
/// [AppToggle], over a bottom hairline.
///
/// The whole row is the control. That is both what the boards imply and the
/// only way the description text is tappable, which matters more than it
/// sounds — the switch itself is 51pt wide on a 342pt row.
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
    Haptics.selection();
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
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: enabled ? _toggle : null,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: showDivider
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
