import 'package:flutter/material.dart';

import '../../core/theme/cyclecare_theme.dart';
import '../../widgets/widgets.dart';
import '../pet/pet_models.dart';
import '../pet/presentation/companion_picker.dart';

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
      CompanionPortraits(
        selected: none ? null : selected,
        onChanged: onChanged,
      ),
      const SizedBox(height: AppSpacing.md),
      PictureChoice(
        icon: AppIcons.minus,
        title: 'No companion, thanks',
        wide: true,
        selected: none,
        onTap: () => onChanged(null),
      ),
    ],
  );
}
