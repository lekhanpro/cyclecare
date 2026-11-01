import 'package:flutter/material.dart';

import '../../../core/services/haptics.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../domain/cycle_models.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Log tiles
//
// Icon-over-label tiles for the one-tap answers on the log: flow, mood,
// symptoms. A grid of tiles is faster to scan than a wrap of text chips,
// because the eye finds the picture before it reads the word.
//
// Selected is shown three ways at once: a fill, a heavier border, and a check
// badge in the corner. The fill alone would fail anyone who cannot tell the
// accent from the card, and the badge is what a screenshot or a glance shows.
// ─────────────────────────────────────────────────────────────────────────────

IconData flowIcon(FlowIntensity flow) => switch (flow) {
      FlowIntensity.none => Icons.do_not_disturb_on_outlined,
      FlowIntensity.spotting => AppIcons.spotting,
      FlowIntensity.light => Icons.water_drop_outlined,
      FlowIntensity.medium => Icons.water_drop_rounded,
      FlowIntensity.heavy => Icons.waves_rounded,
      FlowIntensity.veryHeavy => Icons.flood_rounded,
    };

/// Flow tiles the current log screen offers. [FlowIntensity.veryHeavy] is
/// stored, restored and displayed, but is a planned option without a control
/// until the redesigned flow picker ships.
const flowTileChoices = [
  FlowIntensity.none,
  FlowIntensity.spotting,
  FlowIntensity.light,
  FlowIntensity.medium,
  FlowIntensity.heavy,
];

/// Fallback is a neutral dot, so a mood or symptom added later still renders.
IconData moodIcon(String mood) => switch (mood) {
      'Happy' => AppIcons.moodHappy,
      'Sad' => AppIcons.moodSad,
      'Anxious' => AppIcons.moodAnxious,
      'Irritable' => AppIcons.moodIrritable,
      'Calm' => AppIcons.moodCalm,
      'Energetic' => AppIcons.moodEnergetic,
      'Emotional' => Icons.favorite_border_rounded,
      'Focused' => AppIcons.moodFocused,
      'Stressed' => Icons.bolt_rounded,
      'Sensitive' => Icons.spa_outlined,
      _ => Icons.circle_outlined,
    };

IconData symptomIcon(String symptom) => switch (symptom) {
      'Cramps' => AppIcons.cramps,
      'Headache' => AppIcons.headache,
      'Acne' => Icons.face_retouching_natural_rounded,
      'Bloating' => AppIcons.bloating,
      'Fatigue' => Icons.battery_2_bar_rounded,
      'Nausea' => Icons.sick_outlined,
      'Back pain' => Icons.accessibility_new_rounded,
      'Cravings' => Icons.cookie_outlined,
      'Tender breasts' => Icons.favorite_border_rounded,
      'Dizziness' => Icons.blur_circular_rounded,
      'Digestive changes' => Icons.restaurant_rounded,
      'Sleep changes' => AppIcons.sleep,
      'Hot flashes' => Icons.local_fire_department_outlined,
      'Night sweats' => Icons.nightlight_round,
      'Pelvic discomfort' => AppIcons.pain,
      'Insomnia' => Icons.bedtime_off_outlined,
      _ => Icons.star_rounded,
    };

/// A grid of equal tiles. Four across on a phone, three when the text is large
/// enough that a quarter of the width would clip the labels.
class LogTileGrid extends StatelessWidget {
  const LogTileGrid({
    super.key,
    required this.children,
    this.trailing,
    this.columns,
  });

  final List<Widget> children;

  /// Preferred column count. Flow has exactly five options, and four columns
  /// would strand the last one on a row by itself.
  final int? columns;

  /// Full-width row after the grid, e.g. "See all".
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return LayoutBuilder(builder: (context, constraints) {
      final columns = constraints.maxWidth < 300 || scale > 1.25
          ? 3
          : this.columns ?? (constraints.maxWidth > 560 ? 6 : 4);
      const gap = AppSpacing.sm;
      final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (final child in children)
                SizedBox(width: width, child: child),
            ],
          ),
          if (trailing != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Align(alignment: AlignmentDirectional.centerStart, child: trailing),
          ],
        ],
      );
    });
  }
}

class LogTile extends StatelessWidget {
  const LogTile({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.accent,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  /// Defaults to the palette accent. Flow passes the period colour.
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final motion = Motion.of(context);
    final tone = accent ?? context.accentColor;
    final dark = context.isDark;
    final radius = BorderRadius.circular(AppRadii.control);
    final text = Theme.of(context).textTheme;

    return Pressable(
      onTap: () {
        Haptics.selection();
        onTap();
      },
      haptic: false,
      selected: selected,
      semanticLabel: label,
      semanticHint: selected ? 'Selected. Tap to clear' : 'Tap to select',
      excludeChildSemantics: true,
      scale: 0.95,
      borderRadius: radius,
      child: AnimatedContainer(
        duration: motion(AppDurations.fast),
        curve: AppCurves.out,
        constraints: const BoxConstraints(minHeight: 84),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.xs,
          AppSpacing.md,
          AppSpacing.xs,
          AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: selected
              ? Color.alphaBlend(
                  tone.withOpacity(dark ? 0.28 : 0.14), context.cardColor)
              : context.cardColor,
          borderRadius: radius,
          border: Border.all(
            color: selected ? tone : context.lineColor,
            width: selected ? AppStrokes.focus : AppStrokes.hairline,
          ),
        ),
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon,
                    size: 26, color: selected ? tone : context.mutedColor),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: text.labelSmall?.copyWith(
                    height: 1.15,
                    color: context.inkColor,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  ),
                ),
              ],
            ),
            if (selected)
              PositionedDirectional(
                top: -AppSpacing.sm,
                end: -AppSpacing.xxs,
                child: Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(color: tone, shape: BoxShape.circle),
                  child: Icon(Icons.check_rounded,
                      size: 13, color: ThemeData.estimateBrightnessForColor(tone) ==
                              Brightness.dark
                          ? Colors.white
                          : Colors.black),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
