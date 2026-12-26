import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';

import '../core/services/haptics.dart';
import '../core/theme/app_accents.dart';
import '../core/theme/app_icons.dart';
import '../core/theme/app_motion.dart';
import '../core/theme/app_springs.dart';
import '../core/theme/app_text_styles.dart';
import '../core/theme/app_tokens.dart';
import '../core/theme/phase_colors.dart';
import 'glass.dart';
import 'liquid_pane.dart';
import 'motion.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Buttons
//
// One solid colour per screen: the accent, on the one thing the screen is for.
// Everything beside it is quieter glass.
//
//   primary            the accent capsule, once per screen
//   tonal              a wash of the accent, for the second most likely action
//   glass              a clear capsule with a lit rim
//   quiet              words only
//   destructive        the danger capsule, only inside a confirmation
//   destructiveGlass   danger ink on glass, to open that confirmation
//
// A busy button draws in to a circle with a spinner and opens out again, or
// shows a check first. Its place in the layout never changes, so nothing around
// it moves.
// ─────────────────────────────────────────────────────────────────────────────

enum GlassButtonKind {
  primary,
  tonal,
  glass,
  quiet,
  destructive,
  destructiveGlass,
}

enum GlassButtonState { idle, loading, success }

class GlassButton extends StatelessWidget {
  const GlassButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.kind = GlassButtonKind.primary,
    this.state = GlassButtonState.idle,
    this.icon,
    this.expand = false,
    this.compact = false,
    this.semanticHint,
  });

  final String label;

  /// Null shows the button disabled.
  final VoidCallback? onPressed;
  final GlassButtonKind kind;

  /// Anything but idle ignores taps.
  final GlassButtonState state;
  final IconData? icon;

  /// Fills the width it is given.
  final bool expand;

  /// 40 points tall instead of 52. The target stays 48.
  final bool compact;
  final String? semanticHint;

  @override
  Widget build(BuildContext context) {
    final busy = state != GlassButtonState.idle;
    final hasAction = onPressed != null;
    final enabled = hasAction && !busy;
    final look = _ButtonLook.of(context, kind, active: hasAction || busy);
    final motion = Motion.of(context);
    final radius = BorderRadius.circular(AppRadii.pill);
    final height = compact ? 40.0 : AppLayout.buttonHeight;

    final label = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[
          Icon(icon, size: compact ? 17 : 19, color: look.ink),
          const SizedBox(width: AppSpacing.sm),
        ],
        Flexible(
          child: Text(
            this.label,
            textAlign: TextAlign.center,
            style: (compact ? _compactLabel : AppTextStyles.headline).copyWith(
              color: look.ink,
              height: 1.25,
            ),
          ),
        ),
      ],
    );

    final body = ConstrainedBox(
      constraints: BoxConstraints(minHeight: height),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: _MorphingCapsule(drawnIn: busy, decoration: look.decoration),
          ),
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: compact ? AppSpacing.lg : AppSpacing.xxl,
              vertical: compact ? AppSpacing.sm : AppSpacing.md,
            ),
            child: AnimatedOpacity(
              opacity: busy ? 0 : 1,
              duration: motion(AppDurations.press),
              curve: AppCurves.fade,
              child: label,
            ),
          ),
          if (state == GlassButtonState.loading)
            SizedBox.square(
              dimension: compact ? 18 : 22,
              child: CircularProgressIndicator(
                strokeWidth: 2.2,
                strokeCap: StrokeCap.round,
                color: look.ink,
              ),
            ),
          if (state == GlassButtonState.success)
            SpringBuilder(
              from: 0.4,
              value: 1,
              spring: AppSprings.release,
              builder: (context, scale, child) =>
                  Transform.scale(scale: scale, child: child),
              child: Icon(
                AppIcons.check,
                size: compact ? 20 : 24,
                color: look.ink,
              ),
            ),
        ],
      ),
    );

    final danger =
        kind == GlassButtonKind.destructive ||
        kind == GlassButtonKind.destructiveGlass;
    final button = SpringPressable(
      onTap: enabled
          ? () {
              if (danger) Haptics.warn();
              onPressed!();
            }
          : null,
      enabled: enabled,
      semanticLabel: this.label,
      semanticValue: switch (state) {
        GlassButtonState.idle => null,
        GlassButtonState.loading => 'Loading',
        GlassButtonState.success => 'Done',
      },
      semanticHint: state == GlassButtonState.loading
          ? 'Please wait'
          : semanticHint,
      liveRegion: busy,
      excludeChildSemantics: true,
      haptic: !danger,
      growth: compact ? 4 : 8,
      stretch: kind == GlassButtonKind.quiet ? 0 : 0.12,
      glowColor: look.solid ? Colors.white.withValues(alpha: 0.30) : null,
      glowInset: compact ? 4 : 0,
      borderRadius: radius,
      child: compact
          ? Center(widthFactor: 1, heightFactor: 1, child: body)
          : body,
    );
    return expand ? SizedBox(width: double.infinity, child: button) : button;
  }

  static TextStyle get _compactLabel => AppTextStyles.body(
    fontSize: 14,
    letterSpacing: -0.1,
    fontWeight: FontWeight.w600,
  );
}

/// The colours and glass of one kind of button.
class _ButtonLook {
  const _ButtonLook(this.decoration, this.ink, {this.solid = false});

  final GlassDecoration decoration;
  final Color ink;

  /// A saturated fill, which takes white light under the finger.
  final bool solid;

  factory _ButtonLook.of(
    BuildContext context,
    GlassButtonKind kind, {
    required bool active,
  }) {
    final brightness = Theme.of(context).brightness;
    final accent = context.accent;
    final radius = BorderRadius.circular(AppRadii.pill);
    final off = context.inkColor.withValues(alpha: 0.42);

    _ButtonLook filled(Color fill, Color ink) => active
        ? _ButtonLook(prominentGlass(context, fill), ink, solid: true)
        : _ButtonLook(
            GlassDecoration(
              fill: context.inkColor.withValues(alpha: 0.08),
              borderRadius: radius,
              stroke: context.inkColor.withValues(alpha: 0.08),
            ),
            off,
          );

    _ButtonLook clear(Color ink, {Color? tint}) => _ButtonLook(
      GlassDecoration.of(
        context,
        elevation: active && tint == null
            ? GlassElevation.resting
            : GlassElevation.none,
        borderRadius: radius,
        tint: active ? tint : null,
      ),
      active ? ink : off,
    );

    return switch (kind) {
      GlassButtonKind.primary => filled(accent.fill, accent.onFill),
      GlassButtonKind.destructive => filled(
        AccentRoles.destructive(brightness).$1,
        AccentRoles.destructive(brightness).$2,
      ),
      GlassButtonKind.tonal => clear(accent.onSurface, tint: accent.surface),
      GlassButtonKind.glass => clear(accent.text),
      GlassButtonKind.destructiveGlass => clear(
        AccentRoles.dangerText(brightness),
      ),
      GlassButtonKind.quiet => _ButtonLook(
        const GlassDecoration(
          fill: Colors.transparent,
          borderRadius: BorderRadius.all(Radius.circular(AppRadii.pill)),
          rimWidth: 0,
        ),
        active ? accent.text : off,
      ),
    };
  }
}

/// A saturated capsule lit from above, with its own colour in its shadow. The
/// light is white at low alpha, so a label's measured contrast on [fill] is
/// unchanged where the label sits.
GlassDecoration prominentGlass(
  BuildContext context,
  Color fill, {
  BoxShape shape = BoxShape.rectangle,
}) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  final plain = GlassPreferences.reduceTransparencyOf(context);
  return GlassDecoration(
    fill: fill,
    borderRadius: BorderRadius.circular(AppRadii.pill),
    shape: shape,
    rimTop: Colors.white.withValues(alpha: dark ? 0.55 : 0.42),
    rimBottom: Colors.white.withValues(alpha: 0.05),
    rimWidth: plain ? 0 : 1,
    sheen: plain ? 0 : (dark ? 0.08 : 0.07),
    glow: plain ? 0 : 0.14,
    shadows: plain
        ? const <BoxShadow>[]
        : [
            BoxShadow(
              color: fill.withValues(alpha: dark ? 0.16 : 0.24),
              blurRadius: 18,
              offset: const Offset(0, 7),
            ),
          ],
  );
}

/// The button's body, which draws in to a circle while it is busy.
class _MorphingCapsule extends StatelessWidget {
  const _MorphingCapsule({required this.drawnIn, required this.decoration});

  final bool drawnIn;
  final GlassDecoration decoration;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final height = constraints.maxHeight;
      return SpringBuilder(
        value: drawnIn ? 1 : 0,
        spring: AppSprings.snap,
        builder: (context, t, child) => Center(
          child: SizedBox(
            width: lerpDouble(constraints.maxWidth, height, t.clamp(0.0, 1.0)),
            height: height,
            child: child,
          ),
        ),
        child: LiquidPane(decoration: decoration),
      );
    },
  );
}

/// The one floating action over a scrolling page.
///
/// Give it a [label] and it is a capsule; set [extended] to false as the page
/// scrolls and it draws in to the icon.
class GlassFab extends StatelessWidget {
  const GlassFab({
    super.key,
    required this.icon,
    required this.semanticLabel,
    required this.onPressed,
    this.label,
    this.extended = true,
  });

  final IconData icon;
  final String semanticLabel;
  final VoidCallback? onPressed;
  final String? label;
  final bool extended;

  static const double size = 58;

  @override
  Widget build(BuildContext context) {
    final accent = context.accent;
    final enabled = onPressed != null;
    final ink = enabled
        ? accent.onFill
        : context.inkColor.withValues(alpha: 0.42);
    return SpringPressable(
      onTap: onPressed,
      enabled: enabled,
      semanticLabel: semanticLabel,
      excludeChildSemantics: true,
      growth: 6,
      stretch: 0.2,
      glowColor: Colors.white.withValues(alpha: 0.30),
      borderRadius: BorderRadius.circular(AppRadii.pill),
      child: LiquidPane(
        decoration: enabled
            ? prominentGlass(context, accent.fill)
            : GlassDecoration.of(
                context,
                material: GlassMaterial.thick,
                borderRadius: BorderRadius.circular(AppRadii.pill),
              ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: size, minWidth: size),
          child: SpringBuilder(
            value: label != null && extended ? 1 : 0,
            spring: AppSprings.snap,
            child: Padding(
              padding: const EdgeInsetsDirectional.only(end: AppSpacing.xxl),
              child: Text(
                label ?? '',
                style: AppTextStyles.headline.copyWith(color: ink),
              ),
            ),
            builder: (context, spring, words) {
              final t = spring.clamp(0.0, 1.0);
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    // Round on its own; closer to the word beside one.
                    width: size - 6 * t,
                    height: size,
                    child: Icon(icon, size: 24, color: ink),
                  ),
                  if (t > 0)
                    ClipRect(
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        heightFactor: 1,
                        widthFactor: t,
                        child: words,
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
