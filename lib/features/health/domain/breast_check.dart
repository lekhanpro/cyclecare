import '../../education/article_sources.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Breast and chest check
//
// Three steps, about once a month: look, feel, nipples. The order, how often,
// the signs and when to see a doctor follow the NHS page below, read again on
// 26 December 2026. It never says that nothing is wrong, because a check at home
// cannot know that.
// ─────────────────────────────────────────────────────────────────────────────

enum BreastCheckStep {
  look(
    'Look',
    'Stand at a mirror with your arms down, then raise them. Compare the size, '
        'shape and skin of each side with last time. Redness can be harder to '
        'see on brown or black skin.',
  ),
  feel(
    'Feel',
    'Move your fingers in circles over each side, up to your collarbone and '
        'into each armpit. Press lightly, then a little more firmly, never so '
        'hard that it hurts. It can be easier in the shower or lying down.',
  ),
  nipples(
    'Nipples',
    'Feel around and over each nipple. Look for a rash, fluid, or a nipple '
        'that has changed shape or turned inwards.',
  );

  const BreastCheckStep(this.title, this.how);
  final String title;
  final String how;
}

/// What is worth seeing a doctor about.
const List<String> breastCheckSigns = [
  'A lump or swelling in your breast, chest or armpit',
  'A change in size or shape',
  'Dimpled or red skin, or a sore',
  'A nipple that turns inwards, changes shape or has a rash',
  'Fluid from a nipple, if you are not pregnant or breastfeeding',
  'Pain in your breast or armpit that does not go away',
];

const String breastCheckSeeDoctor =
    'See a GP or another doctor about anything new or unusual for you, even if '
    'you are not sure. Changes like these are common and often have a harmless '
    'cause, but they need checking. Say what you noticed, where it is, and when '
    'it began.';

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
