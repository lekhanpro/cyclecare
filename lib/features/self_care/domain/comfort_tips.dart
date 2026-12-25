import '../../education/article_sources.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Period comfort tips
//
// Short, general self-care suggestions. Editorial rules, matching the in-app
// cramps article and the record care guidance:
//  • Suggest, never prescribe: no medicines, doses or treatment claims.
//  • Each tip names where the general idea comes from, using only source URLs
//    already verified in `article_sources.dart`.
//  • Care guidance repeats the app's existing wording about when to speak to a
//    healthcare professional and never diagnoses.
// ─────────────────────────────────────────────────────────────────────────────

enum ComfortTipKind { heat, movement, rest, hydration }

class ComfortTip {
  const ComfortTip({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    required this.sources,
  });

  final String id;
  final ComfortTipKind kind;
  final String title;
  final String body;
  final List<ArticleSource> sources;
}

// Same URLs as the verified entries in `article_sources.dart`.
const ArticleSource comfortSourceNhsPeriodPain = ArticleSource(
  title: 'Period pain',
  publisher: 'NHS',
  url: 'https://www.nhs.uk/symptoms/period-pain/',
);
const ArticleSource comfortSourceNhsHeavyPeriods = ArticleSource(
  title: 'Heavy periods',
  publisher: 'NHS',
  url: 'https://www.nhs.uk/conditions/heavy-periods/',
);
const ArticleSource comfortSourceNhsExercise = ArticleSource(
  title: 'Exercise',
  publisher: 'NHS',
  url: 'https://www.nhs.uk/live-well/exercise/',
);
const ArticleSource comfortSourceNhsEatWell = ArticleSource(
  title: 'Eat well',
  publisher: 'NHS',
  url: 'https://www.nhs.uk/live-well/eat-well/',
);

const List<ComfortTip> comfortTips = [
  ComfortTip(
    id: 'heat',
    kind: ComfortTipKind.heat,
    title: 'Gentle warmth',
    body:
        'Some people find warmth on the lower tummy or back eases cramping, '
        'such as a wrapped hot water bottle, a heat pad or a warm bath. Check '
        'it is comfortably warm, not hot enough to burn.',
    sources: [comfortSourceNhsPeriodPain],
  ),
  ComfortTip(
    id: 'movement',
    kind: ComfortTipKind.movement,
    title: 'Gentle movement',
    body:
        'A walk, stretching or easy yoga helps some people. Go at whatever '
        'pace feels right today.',
    sources: [comfortSourceNhsPeriodPain, comfortSourceNhsExercise],
  ),
  ComfortTip(
    id: 'rest',
    kind: ComfortTipKind.rest,
    title: 'Rest and relaxation',
    body:
        'Relaxation, a breathing exercise or an early night can make '
        'discomfort easier to cope with.',
    sources: [comfortSourceNhsPeriodPain],
  ),
  ComfortTip(
    id: 'hydration',
    kind: ComfortTipKind.hydration,
    title: 'Keep sipping',
    body:
        'Drink when you are thirsty, as on any other day. A warm drink can '
        'be a comforting pause.',
    sources: [comfortSourceNhsEatWell],
  ),
];

/// A tip varied by [day], so a card changes daily without stored state.
ComfortTip comfortTipFor(int day) =>
    comfortTips[day.abs() % comfortTips.length];

/// When to look for care. Wording follows the app's existing record care
/// guidance.
class ComfortCareGuidance {
  const ComfortCareGuidance._();

  static const String title = 'When to get help';

  static const List<String> points = [
    ('If periods or pain disrupt everyday life, speak with a healthcare '
        'professional.'),
    ('Seek urgent local medical advice for severe or worsening period or '
        'pelvic pain when pain relief has not helped.'),
    ('Get medical help today if you soak through a pad or tampon every hour '
        'for more than 2 hours in a row.'),
    ('Get emergency help if you soak two or more an hour, feel faint, confused '
        'or short of breath, or are or could be pregnant.'),
    ('Heavy bleeding that affects your daily life is worth discussing with a '
        'healthcare professional.'),
  ];

  static const String disclaimer =
      'These tips are general self-care ideas. They do not diagnose or treat '
      'a condition.';

  static const List<ArticleSource> sources = [
    comfortSourceNhsPeriodPain,
    comfortSourceNhsHeavyPeriods,
  ];
}
