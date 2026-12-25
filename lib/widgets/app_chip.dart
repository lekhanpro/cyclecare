import 'package:flutter/material.dart';

import '../core/services/haptics.dart';
import '../core/theme/app_accents.dart';
import '../core/theme/app_contrast.dart';
import '../core/theme/app_motion.dart';
import '../core/theme/app_text_styles.dart';
import '../core/theme/app_tokens.dart';
import '../core/theme/app_icons.dart';
import '../core/theme/phase_colors.dart';
import 'glass.dart';
import 'level_icon.dart';
import 'motion.dart';
import 'segmented_tabs.dart';

/// A chip that can be on or off, with explicit semantics.
class SelectableChip extends StatelessWidget {
  const SelectableChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
    this.icon,
    this.accent,
    this.level,
    this.exclusive = false,
  });

  final String label;
  final bool selected;

  /// Null shows the chip disabled.
  final ValueChanged<bool>? onSelected;
  final IconData? icon;
  final Color? accent;

  /// 0 to 1: fills [icon] from the bottom to show an amount.
  final double? level;

  /// True where only one of the set can be selected.
  final bool exclusive;

  @override
  Widget build(BuildContext context) {
    final motion = Motion.of(context);
    final roles = context.accent;
    final custom = accent;
    // Selected: the design's `.chip.selected` — accent surface, accent border,
    // accent text. A caller tone (a phase colour) gets the same treatment,
    // with its text measured against the tint rather than assumed.
    final selectedFill = custom == null
        ? roles.surface
        : Color.alphaBlend(
            custom.withOpacity(context.isDark ? 0.30 : 0.14),
            context.cardColor,
          );
    final selectedText = custom == null
        ? roles.onSurface
        : AppContrast.readable(
            custom,
            surface: selectedFill,
            isDark: context.isDark,
          );
    final selectedBorder = custom == null
        ? roles.border
        : AppContrast.readable(
            custom,
            surface: context.canvasColor,
            isDark: context.isDark,
            floor: AppContrast.largeFloor,
          );
    final foreground = selected ? selectedText : context.inkColor;
    final radius = BorderRadius.circular(AppRadii.pill);

    return SpringPressable(
      onTap: onSelected == null
          ? null
          : () {
              Haptics.selection();
              onSelected!(!selected);
            },
      enabled: onSelected != null,
      haptic: false,
      selected: selected,
      semanticLabel: label,
      semanticHint: selected ? 'Tap to deselect' : 'Tap to select',
      excludeChildSemantics: true,
      inMutuallyExclusiveGroup: exclusive,
      growth: 4,
      borderRadius: radius,
      child: AnimatedContainer(
        duration: motion(AppDurations.fast),
        curve: AppCurves.out,
        constraints: const BoxConstraints(
          minHeight: AppLayout.minTouchTarget,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.sm,
        ),
        // Glass capsules: thin clear glass at rest, the accent's wash as glass
        // with an accent edge when selected. Selection is also carried by
        // weight and the check glyph, never by colour alone.
        decoration: GlassDecoration.of(
          context,
          material: selected ? GlassMaterial.thick : GlassMaterial.thin,
          borderRadius: radius,
          tint: selected ? selectedFill : null,
          borderColor: selected ? selectedBorder : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null || selected) ...[
              icon != null && level != null
                  ? LevelIcon(
                      icon: icon!,
                      level: level!,
                      size: 18,
                      color: selected ? selectedText : context.accent.text,
                    )
                  : Icon(
                      icon ?? AppIcons.check,
                      size: 16,
                      color: selected ? selectedText : context.mutedColor,
                    ),
              const SizedBox(width: AppSpacing.sm),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.body(
                  fontSize: 14,
                  height: 1.3,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                ).copyWith(color: foreground),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Compatibility wrapper for existing call sites.
class SymptomChip extends StatelessWidget {
  const SymptomChip({
    required this.label,
    required this.selected,
    required this.onSelected,
    super.key,
  });

  final String label;
  final bool selected;
  final ValueChanged<bool> onSelected;

  @override
  Widget build(BuildContext context) => SelectableChip(
        label: label,
        selected: selected,
        onSelected: onSelected,
      );
}

/// The segmented control for a plain map of values to labels.
class SegmentedSelector<T> extends StatelessWidget {
  const SegmentedSelector({
    super.key,
    required this.segments,
    required this.value,
    required this.onChanged,
  }) : assert(segments.length > 0, 'segments cannot be empty');

  final Map<T, String> segments;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => SegmentedTabs<T>(
    segments: [
      for (final MapEntry(:key, :value) in segments.entries)
        SegmentOption<T>(value: key, label: value),
    ],
    value: value,
    onChanged: onChanged,
  );
}
