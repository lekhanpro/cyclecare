import '../../../core/router/app_router.dart';
import '../../../core/theme/app_tones.dart';
import '../../../core/utils/calendar_day.dart';
import '../../education/domain/article.dart';
import '../../education/domain/article_library.dart';
import '../../education/domain/article_picks.dart';
import '../../pregnancy/pregnancy_content.dart';
import '../../self_care/domain/breathing_pattern.dart';
import '../../self_care/domain/comfort_tips.dart';
import '../../tracking/domain/cycle_models.dart';
import '../../tracking/domain/life_stage.dart';
import '../../tracking/domain/phase_guidance.dart';
import 'story.dart';

// ─────────────────────────────────────────────────────────────────────────────
// For you today
//
// Fixed rules on the phone, in a fixed order, so the same records give the same
// cards. Every sentence is quoted from the reviewed library or from guidance
// already in the app. A symptom is used, never sex, tests, medicine or notes:
// a card can be read over a shoulder.
//
// After a loss there is nothing about cycles, fertility or babies.
// ─────────────────────────────────────────────────────────────────────────────

const int kMostStories = 6;
const int kFewestStories = 4;

class StoryFacts {
  const StoryFacts({
    required this.today,
    required this.policy,
    this.afterLoss = false,
    this.afterBirth = false,
    this.positiveTest = false,
    this.fertility = true,
    this.phase,
    this.cycleDay,
    this.late = false,
    this.pregnancyWeek,
    this.todayLog,
    this.yesterdayLog,
    this.picks = const [],
    this.hormonal = false,
    this.age,
  });

  final DateTime today;
  final EstimatePolicy policy;

  /// A pregnancy ended without a birth, or it is not known which.
  final bool afterLoss;
  final bool afterBirth;
  final bool positiveTest;

  /// Whether fertile days may be spoken of.
  final bool fertility;

  /// Null where a phase may not be named. Already without ovulation when that
  /// is hidden.
  final CyclePhase? phase;
  final int? cycleDay;
  final bool late;
  final int? pregnancyWeek;
  final DailyLog? todayLog;
  final DailyLog? yesterdayLog;

  /// Articles picked from the records, best first.
  final List<ArticlePick> picks;
  final bool hormonal;
  final int? age;
}

List<Story> storiesFor(StoryFacts facts) {
  if (facts.afterLoss) return _afterLoss();
  if (facts.policy.stage == LifeStage.pregnant) {
    return _pregnant(facts.pregnancyWeek);
  }
  if (facts.afterBirth) return _afterBirth();
  if (facts.policy.stage == LifeStage.postpartum) return _afterLoss();
  if (facts.positiveTest) return _positive();

  final chosen = <Story>[];
  void add(Story? story) {
    if (story == null || chosen.length >= kMostStories) return;
    final taken = chosen.any(
      (s) =>
          s.id == story.id ||
          (s.articleId != null && s.articleId == story.articleId),
    );
    if (!taken) chosen.add(story);
  }

  final perimenopause = facts.policy.stage == LifeStage.perimenopause;
  if (facts.late && facts.policy.late) add(_late());
  if (!perimenopause) add(_day(facts));
  add(_logged(facts));
  if (perimenopause) {
    _perimenopause().forEach(add);
  } else {
    add(_discharge(facts));
  }

  // One or two articles with a reason in the records, then ones that are good
  // to know, a different one each day.
  final reasons = facts.picks.where(
    (p) =>
        p.reason != 'Good to know' &&
        (facts.fertility || !pickSpeaksOfFertility(p)),
  );
  for (final pick in reasons.take(2)) {
    add(articleStory(pick.article, eyebrow: pick.reason));
  }
  final pool = _poolFor(facts);
  final start = calendarDaysBetween(DateTime(2026), facts.today).abs();
  final wanted = chosen.length < 5 ? 5 : chosen.length;
  for (var i = 0; i < pool.length && chosen.length < wanted; i++) {
    final article = articleById(pool[(start + i) % pool.length])!;
    add(articleStory(article, eyebrow: 'Good to know'));
  }
  return chosen;
}

/// [article] as a card.
Story articleStory(Article article, {required String eyebrow}) {
  final (tone, art) =
      _look[article.id] ??
      _categoryLook[article.category] ??
      (AppTone.neutral, StoryArt.book);
  return Story(
    id: 'article-${article.id}',
    title: _shortTitle[article.id] ?? article.title,
    eyebrow: eyebrow,
    tone: tone,
    art: art,
    pages: articlePages(article),
    articleId: article.id,
  );
}

/// Every tip for a phase or window, for the cards under the phase bar.
Story phaseStory(CyclePhase phase) {
  final (tone, art, heading) = _phaseLook(phase);
  return Story(
    id: 'phase-${phase.name}',
    title: phase.label,
    eyebrow: 'Estimated phase',
    tone: tone,
    art: art,
    pages: [
      articlePage('cycle-phases', heading: heading),
      for (final tip in PhaseGuidance.allFor(phase).take(3))
        StoryPage(title: tip.title, body: [tip.body]),
    ],
    articleId: 'cycle-phases',
  );
}

(AppTone, StoryArt, String) _phaseLook(CyclePhase phase) => switch (phase) {
  CyclePhase.menstrual => (AppTone.rose, StoryArt.petals, 'Menstruation'),
  CyclePhase.follicular => (
    AppTone.sage,
    StoryArt.sprout,
    'The follicular phase',
  ),
  CyclePhase.ovulation => (AppTone.violet, StoryArt.sun, 'Ovulation'),
  CyclePhase.luteal => (AppTone.violet, StoryArt.moon, 'The luteal phase'),
};

const _tipOf = {
  'bloating': 'Bloating',
  'cravings': 'Hungrier than usual?',
  'tender': 'Before a period',
};

Story? _day(StoryFacts facts) {
  final phase = facts.phase;
  final day = facts.cycleDay;
  if (phase == null || day == null) return null;
  final (tone, art, heading) = _phaseLook(phase);
  // The card about a logged symptom already says these.
  final told = _logged(facts)?.id;
  final tips =
      [for (var i = 0; i < 4; i++) PhaseGuidance.tipFor(phase, day: day + i)]
          .where((tip) => _tipOf[told] != tip.title)
          .where((tip) => day == 1 || tip.title != 'Log the first day')
          .toList();
  final first = tips.first;
  final second = tips[1];
  return Story(
    id: 'day',
    title: first.title,
    eyebrow: 'For day $day',
    context: 'Day $day, ${phase.label.toLowerCase()} phase, estimated',
    tone: tone,
    art: art,
    pages: [
      StoryPage(title: first.title, body: [first.body]),
      StoryPage(title: second.title, body: [second.body]),
      articlePage('cycle-phases', heading: heading),
    ],
    articleId: 'cycle-phases',
  );
}

Story _late() => Story(
  id: 'late',
  title: 'Why a period can be late',
  eyebrow: 'Later than expected',
  tone: AppTone.honey,
  art: StoryArt.hourglass,
  pages: [
    articlePage(
      'missed-periods',
      heading: 'Common causes',
      sentences: 0,
      points: const [0, 1, 4, 5],
    ),
    articlePage('missed-periods', heading: 'Ruling out pregnancy'),
    articlePage(
      'missed-periods',
      heading: 'When to see a doctor',
      sentences: 0,
      points: const [0, 2, 3],
    ),
  ],
  articleId: 'missed-periods',
);

Story? _discharge(StoryFacts facts) {
  if (facts.phase == CyclePhase.menstrual) {
    return Story(
      id: 'flow',
      title: 'Reading your flow',
      eyebrow: 'During a period',
      tone: AppTone.rose,
      art: StoryArt.drops,
      pages: [
        articlePage('reading-flow', heading: 'Colour'),
        articlePage(
          'reading-flow',
          heading: 'Signs a period may be heavy',
          sentences: 0,
          points: const [0, 2, 3, 4],
        ),
        ?carePage('heavy-periods', title: 'When bleeding needs help today'),
      ],
      articleId: 'reading-flow',
    );
  }
  if (facts.phase == null) return null;
  return Story(
    id: 'discharge',
    title: 'Discharge now',
    eyebrow: 'What is usual',
    tone: AppTone.teal,
    art: StoryArt.drops,
    pages: [
      articlePage('discharge', heading: 'How it changes with your cycle'),
      articlePage('discharge', heading: 'Usually normal'),
      articlePage(
        'discharge',
        heading: 'Get help from a doctor or a sexual health clinic if',
        title: 'Worth getting checked',
        sentences: 0,
        points: const [0, 1, 2],
      ),
    ],
    articleId: 'discharge',
  );
}

/// The first of today's and yesterday's symptoms there is something to say
/// about, today's first.
Story? _logged(StoryFacts facts) {
  for (final log in [facts.todayLog, facts.yesterdayLog]) {
    if (log == null) continue;
    for (final MapEntry(key: labels, value: build) in _symptomStories.entries) {
      final label = log.symptoms.where(labels.contains).firstOrNull;
      if (label == null) continue;
      final story = build(facts, 'You logged ${label.toLowerCase()}');
      if (story != null) return story;
    }
    if (facts.policy.phases && log.moods.any(_lowMoods.contains)) {
      return _lowDays();
    }
  }
  return null;
}

const _lowMoods = {
  'Sad', 'Anxious', 'Irritable', 'Depressed', 'Mood swings', 'Tension', //
  'Angry', 'Panicky', 'Worried', 'Lonely', 'Tense', 'Stressed',
};

Story _lowDays() => Story(
  id: 'low-days',
  title: 'Low or tense days',
  eyebrow: 'From your log',
  tone: AppTone.peach,
  art: StoryArt.cloud,
  pages: [
    articlePage(
      'pms-pmdd',
      heading: 'What can help',
      sentences: 0,
      points: const [0, 1, 2],
    ),
    articlePage('pms-pmdd', heading: 'Track before you talk'),
    ?carePage('pms-pmdd'),
  ],
  articleId: 'pms-pmdd',
);

typedef _SymptomStory = Story? Function(StoryFacts facts, String eyebrow);

final Map<Set<String>, _SymptomStory> _symptomStories = {
  const {
    'Cramps',
    'Pelvic discomfort',
    'Pelvic pressure',
    'Back pain',
  }: (_, eyebrow) => Story(
    id: 'cramps',
    title: 'Easing cramps',
    eyebrow: eyebrow,
    tone: AppTone.clay,
    art: StoryArt.bottle,
    pages: [
      articlePage(
        'cramps',
        heading: 'Things that can help',
        sentences: 0,
        points: const [0, 2, 1],
      ),
      articlePage(
        'cramps',
        heading: 'Things that can help',
        title: 'If you take painkillers',
        sentences: 0,
        points: const [3],
      ),
      articlePage('cramps', heading: 'What it feels like'),
      ?carePage('cramps'),
    ],
    articleId: 'cramps',
  ),
  const {'Headache', 'Migraine'}: (_, eyebrow) => Story(
    id: 'headache',
    title: 'Headaches and your cycle',
    eyebrow: eyebrow,
    tone: AppTone.violet,
    art: StoryArt.cloud,
    pages: [
      articlePage(
        'cycle-headaches',
        heading: 'Patterns worth logging',
        sentences: 0,
        points: const [0, 1, 2, 3],
      ),
      articlePage(
        'cycle-headaches',
        heading: 'When to see a doctor',
        sentences: 0,
        points: const [0, 1, 2],
      ),
      ?carePage('cycle-headaches'),
    ],
    articleId: 'cycle-headaches',
  ),
  const {'Bloating', 'Flatulence', 'Constipation'}: (_, eyebrow) => Story(
    id: 'bloating',
    title: 'Feeling bloated',
    eyebrow: eyebrow,
    tone: AppTone.honey,
    art: StoryArt.tea,
    pages: [
      articlePage(
        'bloating-fluid',
        heading: 'What can help',
        sentences: 0,
        points: const [0, 1, 2, 3],
      ),
      articlePage(
        'bloating-fluid',
        heading: 'See a doctor if',
        sentences: 0,
        points: const [0, 1, 2],
      ),
      ?carePage('bloating-fluid'),
    ],
    articleId: 'bloating-fluid',
  ),
  const {'Spotting'}: (_, eyebrow) => Story(
    id: 'spotting',
    title: 'About spotting',
    eyebrow: eyebrow,
    tone: AppTone.rose,
    art: StoryArt.petals,
    pages: [
      articlePage('spotting', title: 'What spotting is'),
      articlePage(
        'spotting',
        heading: 'See a doctor if',
        sentences: 0,
        points: const [0, 1, 2],
      ),
      ?carePage('spotting'),
    ],
    articleId: 'spotting',
  ),
  const {'Fatigue', 'Low energy', 'Dizziness'}: (_, eyebrow) => Story(
    id: 'tired',
    title: 'Tired lately?',
    eyebrow: eyebrow,
    tone: AppTone.honey,
    art: StoryArt.bowl,
    pages: [
      articlePage(
        'iron-energy',
        heading: 'Signs of low iron',
        sentences: 0,
        points: const [0, 1, 2, 3],
      ),
      articlePage('iron-energy', heading: 'Testing comes first'),
      articlePage('iron-energy', heading: 'Food and absorption', sentences: 1),
      ?carePage('iron-energy', title: 'Before you take iron'),
    ],
    articleId: 'iron-energy',
  ),
  const {'Insomnia', 'Sleep changes', 'Poor sleep'}: (_, eyebrow) => Story(
    id: 'sleep',
    title: 'A better night',
    eyebrow: eyebrow,
    tone: AppTone.blue,
    art: StoryArt.pillow,
    pages: [
      articlePage(
        'sleep-cycle',
        heading: 'Habits that help any week',
        sentences: 0,
        points: const [1, 2, 3],
      ),
      articlePage('sleep-cycle', title: 'Sleep and your period', sentences: 1),
    ],
    articleId: 'sleep-cycle',
  ),
  const {'Hot flashes', 'Night sweats'}: (facts, eyebrow) =>
      facts.policy.stage == LifeStage.perimenopause || (facts.age ?? 0) >= 40
      ? _flushes(eyebrow)
      : null,
  const {'Cravings', 'Appetite changes', 'Hunger'}: (_, eyebrow) => Story(
    id: 'cravings',
    title: 'Hungrier than usual',
    eyebrow: eyebrow,
    tone: AppTone.honey,
    art: StoryArt.bowl,
    pages: [
      articlePage('eating-with-cycle', heading: 'Before a period'),
      articlePage('eating-with-cycle', heading: 'Supplements'),
    ],
    articleId: 'eating-with-cycle',
  ),
  const {'Ovulation pain'}: (_, eyebrow) => Story(
    id: 'ovulation-pain',
    title: 'A one-sided twinge',
    eyebrow: eyebrow,
    tone: AppTone.violet,
    art: StoryArt.sun,
    pages: [
      articlePage(
        'ovulation-pain',
        heading: 'What it is usually like',
        sentences: 0,
        points: const [0, 1, 2],
      ),
      articlePage('ovulation-pain', heading: 'What helps', sentences: 1),
      ?carePage('ovulation-pain'),
    ],
    articleId: 'ovulation-pain',
  ),
  const {'Vaginal irritation', 'Itchiness'}: (_, eyebrow) => Story(
    id: 'irritation',
    title: 'When to get it checked',
    eyebrow: eyebrow,
    tone: AppTone.teal,
    art: StoryArt.umbrella,
    pages: [
      articlePage(
        'discharge',
        heading: 'Get help from a doctor or a sexual health clinic if',
        title: 'Worth getting checked',
        sentences: 0,
        points: const [0, 1, 2],
      ),
      articlePage('discharge', heading: 'Usually normal'),
    ],
    articleId: 'discharge',
  ),
  const {'Tender breasts', 'Breast sensitivity'}: (facts, eyebrow) =>
      facts.policy.phases
      ? Story(
          id: 'tender',
          title: 'Before a period',
          eyebrow: eyebrow,
          tone: AppTone.peach,
          art: StoryArt.moon,
          pages: [
            articlePage(
              'pms-pmdd',
              heading: 'Common PMS symptoms',
              sentences: 0,
              points: const [0, 1, 2, 3],
            ),
            articlePage(
              'pms-pmdd',
              heading: 'What can help',
              sentences: 0,
              points: const [0, 1, 2],
            ),
            ?carePage('pms-pmdd'),
          ],
          articleId: 'pms-pmdd',
        )
      : null,
};

Story _flushes(String eyebrow) => Story(
  id: 'flushes',
  title: 'Flushes and other changes',
  eyebrow: eyebrow,
  tone: AppTone.clay,
  art: StoryArt.breeze,
  pages: [
    articlePage(
      'perimenopause',
      heading: 'Other common symptoms',
      sentences: 1,
      points: const [0, 1, 2, 4],
    ),
    articlePage('menopause-hrt', heading: 'Hormone replacement therapy (HRT)'),
    ?carePage('menopause-hrt'),
  ],
  articleId: 'menopause-hrt',
);

List<Story> _perimenopause() => [
  Story(
    id: 'peri-cycles',
    title: 'How cycles change',
    eyebrow: 'Perimenopause',
    tone: AppTone.violet,
    art: StoryArt.path,
    pages: [
      articlePage('perimenopause', heading: 'How cycles change', sentences: 1),
      articlePage('perimenopause', heading: 'You can still get pregnant'),
      articlePage(
        'perimenopause',
        heading: 'When to see a doctor',
        sentences: 0,
        points: const [0, 1, 2],
      ),
    ],
    articleId: 'perimenopause',
  ),
  _flushes('Common in these years'),
  Story(
    id: 'peri-sleep',
    title: 'A better night',
    eyebrow: 'Any week',
    tone: AppTone.blue,
    art: StoryArt.pillow,
    pages: [
      articlePage(
        'sleep-cycle',
        heading: 'Habits that help any week',
        sentences: 0,
        points: const [0, 1, 2, 3],
      ),
      articlePage('sleep-cycle', heading: 'What may be going on'),
    ],
    articleId: 'sleep-cycle',
  ),
];

/// A test was positive: early pregnancy, and nothing about cycles.
List<Story> _positive() => [
  Story(
    id: 'test-result',
    title: 'Reading a test',
    eyebrow: 'After a positive test',
    tone: AppTone.teal,
    art: StoryArt.thermometer,
    pages: [
      articlePage('pregnancy-tests', heading: 'Reading the result'),
      articlePage('pregnancy-tests', heading: 'On the pill'),
    ],
    articleId: 'pregnancy-tests',
  ),
  _earlySigns(),
];

Story _earlySigns() => Story(
  id: 'early-signs',
  title: 'Early signs, and when to call',
  eyebrow: 'First weeks',
  tone: AppTone.clay,
  art: StoryArt.umbrella,
  pages: [
    articlePage(
      'early-pregnancy',
      heading: 'Common early signs',
      sentences: 0,
      points: const [2, 3, 4, 5],
    ),
    articlePage('early-pregnancy', heading: 'Bleeding in pregnancy'),
    ?carePage('early-pregnancy'),
  ],
  articleId: 'early-pregnancy',
);

/// Cards for a pregnancy. [atWeek] is null without dates: then no week is
/// named, and none is made up. Before week 4 the weekly notes have not begun,
/// so no week is called current either.
List<Story> _pregnant(int? atWeek) {
  if (atWeek == null || atWeek < PregnancyContent.minWeek) {
    return [
      _whenToCall(),
      if (atWeek == null) _addDates() else _earlySigns(),
      _vaccines(),
      _trimesters(atWeek == null ? 'Good to know' : 'First trimester'),
    ];
  }
  final week = atWeek.clamp(PregnancyContent.minWeek, PregnancyContent.maxWeek);
  final entry = PregnancyContent.forWeek(week);
  final next = PregnancyContent.forWeek(week + 1);
  final size = PregnancyContent.sizeFor(week);
  final weight = size?.weightLabel;
  final trimester = PregnancyContent.trimesterFor(week);
  return [
    Story(
      id: 'week-baby',
      title: 'Your baby now',
      eyebrow: 'Week $week',
      tone: AppTone.peach,
      art: StoryArt.booties,
      pages: [
        StoryPage(title: 'This week', body: [entry.babyUpdate]),
        if (size != null)
          StoryPage(
            title: 'About ${size.lengthLabel}',
            body: [
              'Measured ${size.measuredLabel}. '
                  '${weight == null ? 'Sizes are typical' : 'Often $weight. Sizes are typical'}'
                  ', and every baby differs.',
            ],
          ),
        if (next.week != entry.week)
          StoryPage(title: 'Next week', body: [next.babyUpdate]),
      ],
      articleId: 'pregnancy-week-guide',
    ),
    Story(
      id: 'week-body',
      title: 'Your body now',
      eyebrow: 'Week $week',
      tone: AppTone.rose,
      art: StoryArt.heart,
      pages: [
        StoryPage(title: 'How it can feel', body: [entry.bodyUpdate]),
        StoryPage(title: 'One small thing', body: [entry.tip]),
        if (entry.callNote case final note?)
          StoryPage(title: 'When to call', body: [note], care: true),
      ],
      route: AppRoutes.pregnancyHelp,
    ),
    if (trimester == 1) _earlySigns(),
    _vaccines(),
    _trimesters(
      '${PregnancyContent.trimesterLabel(trimester)} trimester',
    ),
  ];
}

List<Story> _afterBirth() => [
  Story(
    id: 'birth-bleeding',
    title: 'Bleeding after birth',
    eyebrow: 'While you heal',
    tone: AppTone.rose,
    art: StoryArt.petals,
    pages: [
      articlePage('after-birth', heading: 'Bleeding after birth', sentences: 3),
      articlePage('after-birth', heading: 'When periods come back'),
      ?carePage('after-birth', title: 'Warning signs'),
    ],
    articleId: 'after-birth',
  ),
  Story(
    id: 'birth-warning',
    title: 'Signs to act on',
    eyebrow: 'For the first year',
    tone: AppTone.clay,
    art: StoryArt.umbrella,
    pages: [
      ?carePage('after-birth', title: 'Get help straight away for'),
      articlePage(
        'after-birth',
        heading: 'Bleeding after birth',
        title: 'What bleeding usually does',
      ),
    ],
    route: AppRoutes.pregnancyHelp,
  ),
  Story(
    id: 'birth-tired',
    title: 'Worn out?',
    eyebrow: 'Good to know',
    tone: AppTone.honey,
    art: StoryArt.bowl,
    pages: [
      articlePage(
        'iron-energy',
        heading: 'Signs of low iron',
        sentences: 0,
        points: const [0, 1, 2, 3],
      ),
      articlePage('iron-energy', heading: 'Testing comes first'),
    ],
    articleId: 'iron-energy',
  ),
  Story(
    id: 'birth-pregnant',
    title: 'Before your first period',
    eyebrow: 'Good to know',
    tone: AppTone.sage,
    art: StoryArt.nest,
    pages: [
      articlePage(
        'after-birth',
        heading: 'You can get pregnant before your first period',
        title: 'Pregnancy is possible',
      ),
      articlePage('after-birth', heading: 'Contraception choices'),
    ],
    articleId: 'after-birth',
  ),
];

/// Quiet, general and without a word about why.
List<Story> _afterLoss() {
  StoryPage tip(ComfortTipKind kind) {
    final tip = comfortTips.firstWhere((t) => t.kind == kind);
    return StoryPage(title: tip.title, body: [tip.body]);
  }

  return [
    Story(
      id: 'quiet-rest',
      title: 'Rest',
      eyebrow: 'When you want it',
      tone: AppTone.blue,
      art: StoryArt.pillow,
      pages: [
        tip(ComfortTipKind.rest),
        articlePage(
          'sleep-cycle',
          heading: 'Habits that help any week',
          title: 'Easier nights',
          sentences: 0,
          points: const [1, 2, 3],
        ),
      ],
    ),
    Story(
      id: 'quiet-breath',
      title: 'Breathe slowly',
      eyebrow: 'A minute or two',
      tone: AppTone.sage,
      art: StoryArt.candle,
      pages: [
        StoryPage(
          title: BreathingPattern.calm.title,
          body: [BreathingPattern.calm.description],
        ),
        const StoryPage(title: 'At your own pace', body: [breathingSafetyNote]),
      ],
    ),
    Story(
      id: 'quiet-care',
      title: 'Small comforts',
      eyebrow: 'Nothing you have to do',
      tone: AppTone.honey,
      art: StoryArt.tea,
      pages: [tip(ComfortTipKind.hydration), tip(ComfortTipKind.movement)],
    ),
    Story(
      id: 'quiet-load',
      title: 'When it is a lot',
      eyebrow: 'For heavier days',
      tone: AppTone.violet,
      art: StoryArt.hills,
      pages: [
        articlePage(
          'stress-late',
          heading: 'Easing the load',
          title: 'What can help',
          sentences: 1,
        ),
        const StoryPage(
          title: 'If it does not ease',
          body: [
            'If stress is affecting your daily life, talk to a doctor. '
                'Talking therapies can help too.',
          ],
        ),
      ],
    ),
  ];
}

List<String> _poolFor(StoryFacts facts) => [
  if (facts.policy.stage == LifeStage.tryingToConceive && facts.fertility) ...[
    'fertile-window',
    'cervical-mucus',
    'lh-tests',
    'bbt',
  ] else ...[
    if (!facts.hormonal) ...[
      'reading-flow',
      'normal-period',
      'predictions-are-ranges',
      'hormones-101',
    ],
    'sleep-cycle',
    'period-products',
    'movement-cycle',
    'iron-energy',
    'when-to-get-help',
    'cycle-syncing',
    'eating-with-cycle',
  ],
];

const _shortTitle = {
  'cycle-phases': 'The phases of your cycle',
  'normal-period': 'What a usual period looks like',
  'predictions-are-ranges': 'Why estimates are ranges',
  'hormones-101': 'Your hormones, in short',
  'reading-flow': 'Reading your flow',
  'sleep-cycle': 'Sleep across your cycle',
  'period-products': 'Pads, tampons and cups',
  'movement-cycle': 'Moving through your cycle',
  'iron-energy': 'Iron and energy',
  'when-to-get-help': 'When to see a doctor',
  'cycle-syncing': 'Does cycle syncing work?',
  'eating-with-cycle': 'Eating well all month',
  'fertile-window': 'The fertile window',
  'cervical-mucus': 'Mucus as a sign',
  'lh-tests': 'Using ovulation tests',
  'bbt': 'Morning temperature',
  'cramps': 'Why cramps happen',
  'pms-pmdd': 'PMS and PMDD',
  'cycle-headaches': 'Headaches and your cycle',
  'bloating-fluid': 'Bloating before a period',
  'heavy-periods': 'Heavy periods',
  'first-three-years': 'Your first three years',
  'periods-at-school': 'Periods at school',
};

const _look = <String, (AppTone, StoryArt)>{
  'cycle-phases': (AppTone.violet, StoryArt.ring),
  'normal-period': (AppTone.rose, StoryArt.calendar),
  'predictions-are-ranges': (AppTone.teal, StoryArt.path),
  'hormones-101': (AppTone.magenta, StoryArt.hills),
  'reading-flow': (AppTone.rose, StoryArt.drops),
  'sleep-cycle': (AppTone.blue, StoryArt.pillow),
  'period-products': (AppTone.magenta, StoryArt.petals),
  'movement-cycle': (AppTone.sage, StoryArt.hills),
  'iron-energy': (AppTone.honey, StoryArt.bowl),
  'when-to-get-help': (AppTone.teal, StoryArt.umbrella),
  'cycle-syncing': (AppTone.peach, StoryArt.ring),
  'eating-with-cycle': (AppTone.honey, StoryArt.bowl),
  'fertile-window': (AppTone.sage, StoryArt.sun),
  'cervical-mucus': (AppTone.teal, StoryArt.drops),
  'lh-tests': (AppTone.violet, StoryArt.thermometer),
  'bbt': (AppTone.peach, StoryArt.thermometer),
  'cramps': (AppTone.clay, StoryArt.bottle),
  'pms-pmdd': (AppTone.violet, StoryArt.moon),
  'cycle-headaches': (AppTone.blue, StoryArt.cloud),
  'bloating-fluid': (AppTone.honey, StoryArt.tea),
  'heavy-periods': (AppTone.rose, StoryArt.drops),
  'first-three-years': (AppTone.peach, StoryArt.sprout),
  'periods-at-school': (AppTone.blue, StoryArt.journal),
  'perimenopause': (AppTone.violet, StoryArt.path),
  'menopause-hrt': (AppTone.clay, StoryArt.breeze),
};

const _categoryLook = <ArticleCategory, (AppTone, StoryArt)>{
  ArticleCategory.basics: (AppTone.rose, StoryArt.ring),
  ArticleCategory.fertility: (AppTone.sage, StoryArt.sun),
  ArticleCategory.symptoms: (AppTone.violet, StoryArt.cloud),
  ArticleCategory.nutrition: (AppTone.honey, StoryArt.bowl),
  ArticleCategory.conditions: (AppTone.teal, StoryArt.book),
  ArticleCategory.wellbeing: (AppTone.sage, StoryArt.candle),
  ArticleCategory.contraception: (AppTone.magenta, StoryArt.pack),
  ArticleCategory.pregnancy: (AppTone.peach, StoryArt.booties),
  ArticleCategory.lifeStages: (AppTone.peach, StoryArt.sprout),
  ArticleCategory.sexualHealth: (AppTone.magenta, StoryArt.umbrella),
};

Story _vaccines() => Story(
  id: 'vaccines',
  title: 'Vaccines on offer',
  eyebrow: 'Good to know',
  tone: AppTone.teal,
  art: StoryArt.umbrella,
  pages: [
    articlePage(
      'pregnancy-week-guide',
      heading: 'Vaccinations offered in pregnancy in the UK',
      title: 'Offered in the UK',
      sentences: 0,
      points: const [0, 1, 2],
    ),
    articlePage(
      'pregnancy-week-guide',
      heading: 'About our weekly notes',
      title: 'Your own care team',
    ),
  ],
  articleId: 'pregnancy-week-guide',
);

/// The three trimesters, under [eyebrow].
Story _trimesters(String eyebrow) => Story(
  id: 'trimesters',
  title: 'The three trimesters',
  eyebrow: eyebrow,
  tone: AppTone.sage,
  art: StoryArt.hills,
  pages: [
    for (final (i, name) in const [
      'First trimester',
      'Second trimester',
      'Third trimester',
    ].indexed)
      articlePage(
        'pregnancy-week-guide',
        heading: 'The three trimesters',
        title: name,
        sentences: 0,
        points: [i],
      ),
  ],
  articleId: 'pregnancy-week-guide',
);

/// When to get help in pregnancy, whatever the week (NHS "Vaginal bleeding
/// in pregnancy", via the early-pregnancy article).
Story _whenToCall() => Story(
  id: 'when-to-call',
  title: 'Bleeding, pain and when to call',
  eyebrow: 'Good to know',
  tone: AppTone.clay,
  art: StoryArt.umbrella,
  pages: [
    articlePage('early-pregnancy', heading: 'Bleeding in pregnancy'),
    ?carePage('early-pregnancy'),
  ],
  articleId: 'early-pregnancy',
  route: AppRoutes.pregnancyHelp,
);

/// Without dates there is no week to speak of. A dating scan gives one (NHS
/// "Your 1st scan (dating scan)").
Story _addDates() => const Story(
  id: 'add-dates',
  title: 'Add your dates',
  eyebrow: 'Weekly notes',
  tone: AppTone.peach,
  art: StoryArt.booties,
  pages: [
    StoryPage(
      title: 'Notes for your week',
      body: [
        _datesLine,
      ],
    ),
    StoryPage(
      title: 'Not sure of the date?',
      body: [
        _scanLine,
      ],
    ),
  ],
  route: AppRoutes.pregnancy,
);

const _datesLine =
    'With a due date, or the first day of your last period, these cards '
    'follow the week you are in.';
const _scanLine =
    'A dating scan, or your midwife or doctor, can give you one. Add it '
    'whenever you have it.';
