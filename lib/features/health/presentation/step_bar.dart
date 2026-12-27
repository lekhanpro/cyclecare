import 'package:flutter/material.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';

/// How far through a short set of pages somebody is.
class StepBar extends StatelessWidget {
  const StepBar({
    super.key,
    required this.step,
    required this.count,
    this.tone = AppTone.sage,
  });

  /// From 1.
  final int step;
  final int count;
  final AppTone tone;

  @override
  Widget build(BuildContext context) {
    final roles = tone.of(context);
    return Semantics(
      label: '$step of $count',
      child: ExcludeSemantics(
        child: Row(
          children: [
            for (var i = 1; i <= count; i++) ...[
              if (i > 1) const SizedBox(width: 5),
              Expanded(
                child: AnimatedContainer(
                  duration: Motion.of(context)(AppDurations.normal),
                  height: 6,
                  decoration: BoxDecoration(
                    color: i <= step ? roles.border : roles.surface,
                    borderRadius: BorderRadius.circular(AppRadii.pill),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// One answer, as wide as the page.
class AnswerButton extends StatelessWidget {
  const AnswerButton({
    super.key,
    required this.label,
    required this.onTap,
    this.selected = false,
    this.tone = AppTone.sage,
  });

  final String label;
  final bool selected;
  final AppTone tone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final roles = tone.of(context);
    final radius = BorderRadius.circular(AppRadii.card);
    return SpringPressable(
      onTap: onTap,
      growth: 4,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      semanticLabel: label,
      excludeChildSemantics: true,
      borderRadius: radius,
      child: Container(
        constraints: const BoxConstraints(minHeight: 64),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xl,
          vertical: AppSpacing.md,
        ),
        decoration: BoxDecoration(
          color: selected ? roles.surface : context.cardColor,
          borderRadius: radius,
          border: Border.all(
            color: selected ? roles.border : context.lineColor,
            width: selected ? AppStrokes.selected : AppStrokes.hairline,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: AppTextStyles.headline.copyWith(color: context.inkColor),
              ),
            ),
            if (selected) Icon(AppIcons.check, size: 20, color: roles.ink),
          ],
        ),
      ),
    );
  }
}
