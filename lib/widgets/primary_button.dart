import 'package:flutter/material.dart';

import '../core/services/haptics.dart';
import '../core/theme/app_accents.dart';
import '../core/theme/app_motion.dart';
import '../core/theme/app_text_styles.dart';
import '../core/theme/app_tokens.dart';
import '../core/theme/phase_colors.dart';
import 'glass.dart';
import 'motion.dart';

/// The app's main action button, as a Liquid Glass capsule.
///
///  * default — the prominent accent capsule: the accent fill lit from above
///    (a sheen and a bright rim), with a soft accent glow beneath;
///  * [outlined] — the glass capsule: a translucent pane with a lit rim and
///    accent ink, for the secondary action beside a prominent one;
///  * [destructive] — the prominent capsule in the danger fill, or (with
///    [outlined]) danger ink on glass.
///
/// The minimum height grows for enlarged text; nothing is a fixed height.
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.outlined = false,
    this.destructive = false,
    this.expand = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool loading;
  final bool outlined;
  final bool destructive;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final motion = Motion.of(context);
    final accent = context.accent;
    final brightness = Theme.of(context).brightness;
    final dark = brightness == Brightness.dark;
    final danger = AccentRoles.destructive(brightness);
    final dangerText = AccentRoles.dangerText(brightness);
    final hasAction = onPressed != null;
    final enabled = hasAction && !loading;
    final fillTone = destructive ? danger.$1 : accent.fill;
    final textTone = destructive ? dangerText : accent.text;
    final activeForeground = outlined
        ? textTone
        : (destructive ? danger.$2 : accent.onFill);
    final foreground = hasAction || loading
        ? activeForeground
        : context.inkColor.withValues(alpha: 0.38);

    final labelContent = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 19, color: foreground),
          const SizedBox(width: AppSpacing.sm),
        ],
        Flexible(
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: AppTextStyles.headline.copyWith(
              color: foreground,
              height: 1.25,
            ),
          ),
        ),
      ],
    );

    // The label remains laid out to preserve button width. The indeterminate
    // indicator only exists while loading, so idle buttons own no ticker.
    final content = Stack(
      alignment: Alignment.center,
      children: [
        AnimatedOpacity(
          opacity: loading ? 0 : 1,
          duration: motion(AppDurations.fast),
          curve: AppCurves.fade,
          child: labelContent,
        ),
        if (loading)
          SizedBox(
            width: AppSpacing.xl,
            height: AppSpacing.xl,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              valueColor: AlwaysStoppedAnimation(activeForeground),
            ),
          ),
      ],
    );

    final radius = BorderRadius.circular(AppRadii.pill);
    final plain = GlassPreferences.reduceTransparencyOf(context);

    final GlassDecoration decoration;
    if (outlined) {
      decoration = GlassDecoration.of(
        context,
        material: GlassMaterial.regular,
        elevation: hasAction ? GlassElevation.resting : GlassElevation.none,
        borderRadius: radius,
        borderColor: destructive && hasAction ? dangerText : null,
      );
    } else if (!hasAction) {
      decoration = GlassDecoration(
        fill: context.inkColor.withValues(alpha: 0.08),
        borderRadius: radius,
        stroke: context.inkColor.withValues(alpha: 0.10),
      );
    } else {
      // The prominent capsule: the accent itself, lit from above. The sheen
      // and rim are white at low alpha, so the label's measured contrast on
      // the accent is unchanged where the text sits.
      decoration = GlassDecoration(
        fill: fillTone,
        borderRadius: radius,
        rimTop: Colors.white.withValues(alpha: dark ? 0.40 : 0.55),
        rimBottom: Colors.white.withValues(alpha: 0.06),
        sheen: plain ? 0 : (dark ? 0.10 : 0.14),
        glow: plain ? 0 : (dark ? 0.16 : 0.22),
        shadows: plain
            ? const <BoxShadow>[]
            : [
                BoxShadow(
                  color: fillTone.withValues(alpha: dark ? 0.22 : 0.26),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
      );
    }

    final surface = AnimatedContainer(
      duration: motion(AppDurations.fast),
      curve: AppCurves.out,
      constraints: const BoxConstraints(minHeight: AppLayout.buttonHeight),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xxl,
        vertical: AppSpacing.md,
      ),
      decoration: decoration.copyWith(shadows: const <BoxShadow>[]),
      child: Center(heightFactor: 1, child: content),
    );

    final button = Pressable(
      onTap: enabled
          ? () {
              if (destructive) Haptics.warn();
              onPressed!();
            }
          : null,
      enabled: enabled,
      selected: null,
      semanticLabel: label,
      semanticValue: loading ? 'Loading' : null,
      semanticHint: loading ? 'Please wait' : null,
      liveRegion: loading,
      excludeChildSemantics: true,
      haptic: !destructive,
      // Liquid Glass press: the capsule swells a touch and lights from the
      // finger, instead of sinking.
      scale: 1.03,
      bloom: true,
      borderRadius: radius,
      child: surface,
    );

    final lit = GlassShadow(
      shadows: decoration.shadows,
      borderRadius: radius,
      child: button,
    );

    return expand ? SizedBox(width: double.infinity, child: lit) : lit;
  }
}
