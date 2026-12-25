import 'package:flutter/material.dart';

import '../../core/services/haptics.dart';
import '../../core/theme/cyclecare_theme.dart';
import '../../widgets/widgets.dart';
import '../pet/pet_models.dart';
import 'companion_choice.dart';

/// The companions, and an equal way to have none.
class CompanionPicker extends StatelessWidget {
  const CompanionPicker({
    super.key,
    required this.selected,
    required this.none,
    required this.onChanged,
  });

  final PetType? selected;

  /// True once "No companion" was chosen. Separate from an open question.
  final bool none;
  final ValueChanged<PetType?> onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      LayoutBuilder(
        builder: (context, constraints) {
          final large = MediaQuery.textScalerOf(context).scale(14) > 14 * 1.5;
          final columns = large || constraints.maxWidth < 260 ? 1 : 2;
          final width =
              ((constraints.maxWidth - AppSpacing.md * (columns - 1)) / columns)
                  .floorToDouble();
          return Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.md,
            children: [
              for (final type in PetType.values)
                SizedBox(
                  width: width,
                  child: OnboardingChoice(
                    icon: type.icon,
                    title: companionDefaultName(type),
                    selected: !none && selected == type,
                    onTap: () => onChanged(type),
                  ),
                ),
            ],
          );
        },
      ),
      const SizedBox(height: AppSpacing.md),
      OnboardingChoice(
        icon: AppIcons.blocked,
        title: 'No companion, thanks',
        selected: none,
        onTap: () => onChanged(null),
      ),
    ],
  );
}

/// One option in a set: icon, words, and a tick when chosen.
class OnboardingChoice extends StatelessWidget {
  const OnboardingChoice({
    super.key,
    required this.title,
    required this.selected,
    required this.onTap,
    this.icon,
    this.subtitle,
    this.exclusive = true,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final bool selected;
  final VoidCallback onTap;

  /// False when several tiles may be chosen together.
  final bool exclusive;

  @override
  Widget build(BuildContext context) {
    final accent = context.accent;
    final radius = BorderRadius.circular(AppRadii.card);
    return Pressable(
      onTap: () {
        Haptics.selection();
        onTap();
      },
      haptic: false,
      selected: selected,
      inMutuallyExclusiveGroup: exclusive,
      semanticLabel: subtitle == null ? title : '$title. $subtitle',
      excludeChildSemantics: true,
      scale: 0.98,
      borderRadius: radius,
      child: AnimatedContainer(
        duration: Motion.of(context)(AppDurations.fast),
        curve: AppCurves.out,
        constraints: const BoxConstraints(minHeight: 60),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        decoration: BoxDecoration(
          color: selected ? accent.surface : context.cardColor,
          borderRadius: radius,
          border: Border.all(
            color: selected ? accent.border : context.lineColor,
            width: selected ? AppStrokes.selected : AppStrokes.hairline,
          ),
        ),
        child: Row(
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: AppSpacing.xxl,
                color: selected ? accent.onSurface : context.mutedColor,
              ),
              const SizedBox(width: AppSpacing.md),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTextStyles.body(
                      fontSize: 16,
                      height: 1.3,
                      fontWeight: FontWeight.w600,
                    ).copyWith(
                      color: selected ? accent.onSurface : context.inkColor,
                    ),
                  ),
                  if (subtitle != null)
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.xxs),
                      child: Text(
                        subtitle!,
                        style: AppTextStyles.body(
                          fontSize: 13,
                          height: 1.4,
                        ).copyWith(color: context.mutedColor),
                      ),
                    ),
                ],
              ),
            ),
            // Kept in the layout when unchosen, so nothing shifts on a tap.
            Opacity(
              opacity: selected ? 1 : 0,
              child: Icon(
                AppIcons.check,
                size: AppSpacing.xl,
                color: accent.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
