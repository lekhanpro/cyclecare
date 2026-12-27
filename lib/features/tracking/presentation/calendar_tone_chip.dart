import 'package:flutter/material.dart';

import '../../../core/services/haptics.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';

/// One word that narrows a list or jumps to a part of the page. Smaller than an
/// `ItemPill`, which records something.
class ToneChip extends StatelessWidget {
  const ToneChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.tone = AppTone.neutral,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final AppTone tone;

  @override
  Widget build(BuildContext context) {
    final roles = tone.of(context);
    final radius = BorderRadius.circular(AppRadii.pill);
    return SpringPressable(
      onTap: () {
        Haptics.selection();
        onTap();
      },
      haptic: false,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      semanticLabel: label,
      excludeChildSemantics: true,
      growth: 4,
      borderRadius: radius,
      child: Center(
        widthFactor: 1,
        heightFactor: 1,
        child: Container(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 36),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: selected
                ? roles.surface
                : GlassTokens.well(Theme.of(context).brightness),
            borderRadius: radius,
            border: Border.all(
              color: selected ? roles.border : Colors.transparent,
              width: 1.5,
            ),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: AppTextStyles.body(
              fontSize: 14,
              height: 1.2,
              fontWeight: FontWeight.w600,
            ).copyWith(color: context.inkColor),
          ),
        ),
      ),
    );
  }
}
