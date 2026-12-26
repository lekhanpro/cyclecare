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
    this.firstPeriods = false,
    this.onFirstPeriods,
  });

  final TrackingGoal? selected;
  final ValueChanged<TrackingGoal> onSelected;

  /// First period mode is kept beside the goal, not in it. While it is on it
  /// is the one that is marked.
  final bool firstPeriods;

  /// Null leaves its card out, where it has no place.
  final VoidCallback? onFirstPeriods;

  static const firstPeriodsTitle = 'My first periods';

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
          selected: !firstPeriods && goal == selected,
          onTap: () => onSelected(goal),
        ),
      if (onFirstPeriods != null)
        PictureChoice(
          key: const ValueKey('goal-firstPeriods'),
          title: firstPeriodsTitle,
          symbol: 'first_period',
          selected: firstPeriods,
          onTap: onFirstPeriods!,
        ),
    ],
  );
}
