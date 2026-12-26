import 'package:flutter/material.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../tracking/domain/cycle_models.dart';

/// The things CycleCare can be for, as cards. The same ones at first run and on
/// the You page, so the choice is recognised when it is met again.
class GoalCards extends StatelessWidget {
  const GoalCards({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  final TrackingGoal? selected;
  final ValueChanged<TrackingGoal> onSelected;

  static const _main = [
    (
      TrackingGoal.trackPeriods,
      AppIcons.goalTrack,
      AppTone.rose,
      'Follow my cycle',
    ),
    (
      TrackingGoal.tryingToConceive,
      AppIcons.goalConceive,
      AppTone.teal,
      'Try to conceive',
    ),
    (
      TrackingGoal.pregnancy,
      AppIcons.goalPregnancy,
      AppTone.peach,
      'Follow a pregnancy',
    ),
    (
      TrackingGoal.perimenopause,
      AppIcons.goalPerimenopause,
      AppTone.violet,
      'Understand perimenopause',
    ),
  ];

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      // One under another they need less height with the picture at the side.
      final wide = PictureGrid.fit(context, constraints.maxWidth).$1 == 1;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PictureGrid(
            children: [
              for (final (goal, icon, tone, title) in _main)
                PictureChoice(
                  key: ValueKey('goal-${goal.name}'),
                  title: title,
                  icon: icon,
                  tone: tone,
                  wide: wide,
                  selected: goal == selected,
                  onTap: () => onSelected(goal),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          PictureChoice(
            key: const ValueKey('goal-symptomWellness'),
            title: 'Keep track of symptoms',
            icon: AppIcons.goalWellness,
            tone: AppTone.blue,
            wide: true,
            selected: selected == TrackingGoal.symptomWellness,
            onTap: () => onSelected(TrackingGoal.symptomWellness),
          ),
        ],
      );
    },
  );
}
