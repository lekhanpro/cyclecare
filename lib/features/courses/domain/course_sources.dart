import '../../education/article_sources.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Sources behind the courses and fact or myth cards.
//
// Every page and card names the sources it relies on. The NHS pages were read
// in full on 26 December 2026 and answered 200 at these addresses; the papers
// are the ones the education library already cites (article_sources.dart),
// repeated here so this feature does not reach into that file's private names.
// The words in the courses are our own; no sentence is copied.
// ─────────────────────────────────────────────────────────────────────────────

const nhsPeriods = ArticleSource(
  title: 'Periods',
  publisher: 'NHS',
  url: 'https://www.nhs.uk/conditions/periods/',
);
const nhsFertilityCycle = ArticleSource(
  title: 'Periods and fertility in the menstrual cycle',
  publisher: 'NHS',
  url:
      'https://www.nhs.uk/conditions/periods/fertility-in-the-menstrual-cycle/',
);
const nhsPeriodPain = ArticleSource(
  title: 'Period pain',
  publisher: 'NHS',
  url: 'https://www.nhs.uk/symptoms/period-pain/',
);
const nhsHeavyPeriods = ArticleSource(
  title: 'Heavy periods',
  publisher: 'NHS',
  url: 'https://www.nhs.uk/conditions/heavy-periods/',
);
const nhsPms = ArticleSource(
  title: 'PMS (premenstrual syndrome)',
  publisher: 'NHS',
  url: 'https://www.nhs.uk/conditions/pre-menstrual-syndrome/',
);
const nhsIronAnaemia = ArticleSource(
  title: 'Iron deficiency anaemia',
  publisher: 'NHS',
  url: 'https://www.nhs.uk/conditions/iron-deficiency-anaemia/',
);
const nhsIron = ArticleSource(
  title: 'Vitamins and minerals: iron',
  publisher: 'NHS',
  url: 'https://www.nhs.uk/conditions/vitamins-and-minerals/iron/',
);
const nhsVitaminC = ArticleSource(
  title: 'Vitamins and minerals: vitamin C',
  publisher: 'NHS',
  url: 'https://www.nhs.uk/conditions/vitamins-and-minerals/vitamin-c/',
);
const nhsEatwell = ArticleSource(
  title: 'The Eatwell Guide',
  publisher: 'NHS',
  url:
      'https://www.nhs.uk/live-well/eat-well/food-guidelines-and-food-labels/'
      'the-eatwell-guide/',
);
const nhsEndometriosis = ArticleSource(
  title: 'Endometriosis',
  publisher: 'NHS',
  url: 'https://www.nhs.uk/conditions/endometriosis/',
);
const nhsInsomnia = ArticleSource(
  title: 'Insomnia',
  publisher: 'NHS',
  url: 'https://www.nhs.uk/conditions/insomnia/',
);
const nhsSleep = ArticleSource(
  title: 'Sleep problems',
  publisher: 'NHS Every Mind Matters',
  url: 'https://www.nhs.uk/every-mind-matters/mental-health-issues/sleep/',
);
const nhsToxicShock = ArticleSource(
  title: 'Toxic shock syndrome',
  publisher: 'NHS',
  url: 'https://www.nhs.uk/conditions/toxic-shock-syndrome/',
);
const nhsUrgentMentalHealth = ArticleSource(
  title: 'Where to get urgent help for mental health',
  publisher: 'NHS',
  url:
      'https://www.nhs.uk/nhs-services/mental-health-services/'
      'where-to-get-urgent-help-for-mental-health/',
);
const paperSleep = ArticleSource(
  title: 'The Menstrual Cycle and Sleep',
  publisher: 'Sleep Medicine Clinics',
  year: 2023,
  type: ArticleSourceType.research,
  url: 'https://pmc.ncbi.nlm.nih.gov/articles/PMC11562818/',
);
const cochraneExercise = ArticleSource(
  title: 'Exercise for dysmenorrhoea',
  publisher: 'Cochrane Database of Systematic Reviews',
  year: 2019,
  type: ArticleSourceType.research,
  url: 'https://www.cochrane.org/evidence/CD004142_exercise-dysmenorrhoea',
);
const cochraneNsaids = ArticleSource(
  title: 'Nonsteroidal anti-inflammatory drugs for dysmenorrhoea',
  publisher: 'Cochrane Database of Systematic Reviews',
  year: 2015,
  type: ArticleSourceType.research,
  url:
      'https://www.cochrane.org/CD001751/'
      'MENSTR_nonsteroidal-anti-inflammatory-drugs-dysmenorrhoea',
);
const paperSeedCycling = ArticleSource(
  title:
      'Efficacy of Seed Cycling as an Integrative Therapy for Premenstrual '
      'Syndrome and Polycystic Ovary Syndrome in Reproductive-Aged Women: A '
      'Systematic Review',
  publisher: 'Cureus',
  year: 2025,
  type: ArticleSourceType.research,
  url: 'https://pmc.ncbi.nlm.nih.gov/articles/PMC12461132/',
);

/// Every source used by this feature, for the test that checks each one is
/// named and has an address.
const kCourseSources = <ArticleSource>[
  nhsPeriods,
  nhsFertilityCycle,
  nhsPeriodPain,
  nhsHeavyPeriods,
  nhsPms,
  nhsIronAnaemia,
  nhsIron,
  nhsVitaminC,
  nhsEatwell,
  nhsEndometriosis,
  nhsInsomnia,
  nhsSleep,
  nhsToxicShock,
  nhsUrgentMentalHealth,
  paperSleep,
  cochraneExercise,
  cochraneNsaids,
  paperSeedCycling,
];
