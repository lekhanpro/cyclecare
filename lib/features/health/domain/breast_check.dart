import '../../education/article_sources.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Breast and chest check
//
// Three steps, about once a month: look, feel, nipples. The order, how often,
// and when to see a doctor follow the NHS page below. It never says that
// nothing is wrong, because a check at home cannot know that.
// ─────────────────────────────────────────────────────────────────────────────

enum BreastCheckStep {
  look(
    'Look',
    'Use a mirror. Look at both sides for anything that has changed since '
        'last time.',
  ),
  feel(
    'Feel',
    'Feel all of each side, a little at a time. Notice a lump, or a place that '
        'feels different.',
  ),
  nipples(
    'Nipples',
    'Look at each nipple and the skin around it for a change.',
  );

  const BreastCheckStep(this.title, this.how);
  final String title;
  final String how;
}

/// What is worth seeing a doctor about.
const List<String> breastCheckSigns = [
  'A lump',
  'A change in how one side looks or feels',
  'Pain that stays',
];

const String breastCheckSeeDoctor =
    'Book an appointment about any lump, any change, or pain that stays. Say '
    'what you noticed, where it is, and when you first saw or felt it.';

/// After "Nothing new". Says what to do next, not that all is well.
const String breastCheckNothingNew =
    'That is this month\'s check. It cannot rule anything out. If you notice a '
    'change before the next one, see a doctor then.';

const ArticleSource breastCheckSource = ArticleSource(
  title: 'How to check your breasts or chest',
  publisher: 'NHS',
  url:
      'https://www.nhs.uk/tests-and-treatments/'
      'how-to-check-your-breasts-or-chest/',
);
