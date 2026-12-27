import 'package:flutter/material.dart';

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

  static const _goals = [
    (TrackingGoal.trackPeriods, 'goal_track_cycle', 'Follow my cycle'),
    (TrackingGoal.tryingToConceive, 'goal_conceive', 'Try to conceive'),
    (TrackingGoal.pregnancy, 'goal_pregnancy', 'Follow a pregnancy'),
    (
      TrackingGoal.perimenopause,
      'goal_perimenopause',
      'Understand perimenopause',
    ),
    (TrackingGoal.symptomWellness, 'wellbeing', 'Keep track of symptoms'),
  ];

  @override
  Widget build(BuildContext context) => ChoiceGrid(
    children: [
      for (final (goal, symbol, title) in _goals)
        PictureChoice(
          key: ValueKey('goal-${goal.name}'),
          title: title,
          symbol: symbol,
          selected: goal == selected,
          onTap: () => onSelected(goal),
        ),
    ],
  );
}
