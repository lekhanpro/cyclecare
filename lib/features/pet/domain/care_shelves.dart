import '../../tracking/domain/life_stage.dart';

/// The shelves of the Care tab.
enum CareShelf {
  today('For today'),
  comfort('Comfort now'),
  body('Understand your body'),
  fertility('Fertility'),
  conditions('Conditions'),
  lifeStages('Life stages'),
  check('Check something');

  const CareShelf(this.title);
  final String title;
}

/// Which shelves suit now, and in what order. Pure, so every rule is tested.
///
/// After a loss nothing here is about cycles, fertility or babies. During a
/// pregnancy and after a birth nothing is about cycles or getting pregnant.
/// [fertility] is the estimate policy's answer, so turning those details off,
/// or a method that stops ovulation, takes the shelf away too. On a hard day or
/// a period, comfort comes before anything else.
List<CareShelf> careShelves({
  required LifeStage stage,
  required bool loss,
  required bool fertility,
  required bool gentle,
}) {
  if (loss) return const [CareShelf.comfort, CareShelf.check];
  final shelves = switch (stage) {
    LifeStage.pregnant || LifeStage.postpartum => const [
      CareShelf.today,
      CareShelf.comfort,
      CareShelf.lifeStages,
      CareShelf.check,
    ],
    LifeStage.tryingToConceive => [
      CareShelf.today,
      if (fertility) CareShelf.fertility,
      CareShelf.comfort,
      CareShelf.body,
      CareShelf.conditions,
      CareShelf.lifeStages,
      CareShelf.check,
    ],
    LifeStage.perimenopause => const [
      CareShelf.today,
      CareShelf.lifeStages,
      CareShelf.comfort,
      CareShelf.body,
      CareShelf.conditions,
      CareShelf.check,
    ],
    LifeStage.cycling => [
      CareShelf.today,
      CareShelf.comfort,
      CareShelf.body,
      if (fertility) CareShelf.fertility,
      CareShelf.conditions,
      CareShelf.lifeStages,
      CareShelf.check,
    ],
  };
  return gentle
      ? [
          CareShelf.comfort,
          ...shelves.where((shelf) => shelf != CareShelf.comfort),
        ]
      : shelves;
}

/// The articles on a shelf, most useful first. "See all" has the others.
List<String> careArticles(CareShelf shelf, LifeStage stage) => switch (shelf) {
  CareShelf.body => const [
    'cramps',
    'normal-period',
    'cycle-phases',
    'discharge',
    'sleep-cycle',
    'hormones-101',
    'bloating-fluid',
    'iron-energy',
    'movement-cycle',
    'eating-with-cycle',
  ],
  CareShelf.fertility => switch (stage) {
    LifeStage.tryingToConceive => const [
      'fertile-window',
      'cervical-mucus',
      'lh-tests',
      'bbt',
      'pregnancy-tests',
      'early-pregnancy',
    ],
    _ => const [
      'fertile-window',
      'cervical-mucus',
      'contraception-basics',
      'contraception-effectiveness',
      'emergency-contraception',
      'fertility-awareness',
      'bbt',
      'lh-tests',
    ],
  },
  CareShelf.lifeStages => switch (stage) {
    LifeStage.pregnant => const [
      'pregnancy-week-guide',
      'early-pregnancy',
      'after-birth',
    ],
    LifeStage.postpartum => const ['after-birth', 'contraception-basics'],
    LifeStage.perimenopause => const [
      'perimenopause',
      'menopause-hrt',
      'irregular-periods',
      'heavy-periods',
    ],
    _ => const [
      'first-periods',
      'first-three-years',
      'periods-at-school',
      'perimenopause',
      'menopause-hrt',
    ],
  },
  _ => const [],
};
