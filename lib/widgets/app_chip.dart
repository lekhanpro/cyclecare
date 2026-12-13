import 'package:flutter/material.dart';

import '../core/services/haptics.dart';
import '../core/theme/app_accents.dart';
import '../core/theme/app_contrast.dart';
import '../core/theme/app_motion.dart';
import '../core/theme/app_text_styles.dart';
import '../core/theme/app_tokens.dart';
import '../core/theme/app_icons.dart';
import '../core/theme/phase_colors.dart';
import 'fluid_selection.dart';
import 'glass.dart';
import 'motion.dart';

/// Palette-aware selectable chip with fixed geometry and explicit semantics.
class SelectableChip extends StatelessWidget {
  const SelectableChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
    this.icon,
    this.accent,
  });

  final String label;
  final bool selected;
  final ValueChanged<bool> onSelected;
  final IconData? icon;
  final Color? accent;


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

    return Pressable(
      onTap: () {
        Haptics.selection();
        onSelected(!selected);
      },
      haptic: false,
      selected: selected,
      semanticLabel: label,
      semanticHint: selected ? 'Tap to deselect' : 'Tap to select',
      excludeChildSemantics: true,
      inMutuallyExclusiveGroup: false,
      scale: 1.04,
      bloom: true,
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
              Icon(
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
                  fontSize: 13,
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

/// Material 3 segmented selector with a single quiet moving indicator.
class SegmentedSelector<T> extends StatelessWidget {
  const SegmentedSelector({
    super.key,
    required this.segments,
    required this.value,
    required this.onChanged,
    this.accent,
  }) : assert(segments.length > 0, 'segments cannot be empty');

  final Map<T, String> segments;
  final T value;
  final ValueChanged<T> onChanged;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final motion = Motion.of(context);
    final custom = accent;
    // Selected label: the accent as text on the paper thumb.
    final tone = custom == null
        ? context.accent.text
        : AppContrast.readable(
            custom,
            surface: context.cardColor,
            isDark: context.isDark,
          );
    final keys = segments.keys.toList();
    final selectedIndex = keys.indexOf(value);
    final index = selectedIndex < 0 ? 0 : selectedIndex;

    return LayoutBuilder(
      builder: (context, constraints) {
        const trackPadding = AppSpacing.xs;
        final slotWidth =
            (constraints.maxWidth - trackPadding * 2) / keys.length;

        return Container(
          height: AppLayout.minTouchTarget,
          padding: const EdgeInsets.all(trackPadding),
          // A recessed glass well with a sliding glass thumb, the same family
          // as SegmentedTabs.
          decoration: ShapeDecoration(
            color: GlassTokens.well(Theme.of(context).brightness),
            shape: StadiumBorder(
              side: BorderSide(
                color: GlassTokens.separator(Theme.of(context).brightness),
                width: 0.5,
              ),
            ),
          ),
          child: Stack(
            children: [
              FluidSelection(
                start: Directionality.of(context) == TextDirection.rtl
                    ? slotWidth * (keys.length - 1 - index)
                    : slotWidth * index,
                width: slotWidth,
                squash: 0.12,
                child: DecoratedBox(
                  decoration: glassThumbDecoration(context),
                ),
              ),
              Row(
                children: [
                  for (var itemIndex = 0;
                      itemIndex < keys.length;
                      itemIndex++)
                    Expanded(
                      child: Pressable(
                        onTap: () {
                          final key = keys[itemIndex];
                          if (key == value) return;
                          Haptics.selection();
                          onChanged(key);
                        },
                        haptic: false,
                        selected: keys[itemIndex] == value,
                        semanticLabel: segments[keys[itemIndex]]!,
                        semanticValue: '${itemIndex + 1} of ${keys.length}',
                        excludeChildSemantics: true,
                        inMutuallyExclusiveGroup: true,
                        scale: 0.97,
                        borderRadius:
                            BorderRadius.circular(AppRadii.pill),
                        minimumSize: Size.zero,
                        child: Center(
                          child: AnimatedDefaultTextStyle(
                            duration: motion(AppDurations.fast),
                            curve: AppCurves.out,
                            style: AppTextStyles.body(
                              fontSize: 13,
                              height: 1.25,
                              fontWeight: keys[itemIndex] == value
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ).copyWith(
                              color: keys[itemIndex] == value
                                  ? tone
                                  : context.mutedColor,
                            ),
                            child: Text(
                              segments[keys[itemIndex]]!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
