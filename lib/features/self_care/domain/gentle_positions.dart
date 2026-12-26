import '../../education/article_sources.dart';
import 'comfort_tips.dart';

/// A position to rest in while breathing slowly.
///
/// The NHS lists gentle exercise among the things to try for period pain. It
/// does not recommend these positions, so nothing here says that one works.
enum GentlePosition {
  kneesToChest(
    'Knees to chest',
    'Lie on your back. Bring your knees up and hold them loosely.',
  ),
  childsPose(
    "Child's pose",
    'Kneel, sit back and fold forward. Rest your head on a cushion.',
  ),
  catStretch(
    'Cat stretch',
    'On hands and knees, round your back as you breathe out. Let it down as '
        'you breathe in.',
  ),
  sideRest(
    'Rest on your side',
    'Lie on one side, knees up, with a pillow between them.',
  );

  const GentlePosition(this.title, this.how);
  final String title;
  final String how;
}

/// How long each is held: six slow breaths.
const Duration positionLength = Duration(minutes: 1);

/// Time to get into place before the first breath.
const Duration positionLead = Duration(seconds: 6);

const String gentleMovementNote =
    'Gentle movement can help some people with cramps. Go slowly, and stop if '
    'anything hurts.';

const List<ArticleSource> gentleMovementSources = [
  comfortSourceNhsPeriodPain,
  comfortSourceNhsExercise,
];
