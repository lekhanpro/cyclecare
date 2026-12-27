import '../../../core/utils/calendar_day.dart';
import '../../tracking/domain/cycle_models.dart';
import '../../tracking/domain/life_stage.dart';
import 'article.dart';

/// An article and the plain reason it is suggested.
class ArticlePick {
  const ArticlePick(this.article, this.reason);
  final Article article;
  final String reason;
}

/// Up to [limit] articles for [today], from what was really logged in the
/// last 14 days, then the conditions someone chose, then their stage.
///
/// Fixed rules on the phone. Every pick says why, and nothing private (sex,
/// tests, notes) is used: a suggestion can be read over a shoulder.
List<ArticlePick> pickArticles({
  required DateTime today,
  required List<Article> articles,
  required List<DailyLog> logs,
  required LifeStage stage,
  required Iterable<String> conditionArticleIds,
  required Set<String> read,
  int? age,
  bool fertility = true,
  bool phases = true,
  int limit = 3,
}) {
  final byId = {for (final article in articles) article.id: article};
  final recent = [
    for (final log in logs)
      if (calendarDaysBetween(log.date, today) case final ago
          when ago >= 0 && ago < 14)
        log,
  ];
  int days(bool Function(DailyLog) test) => recent.where(test).length;

  final candidates = <(String, String)>[
    if (days(
          (l) =>
              l.flow == FlowIntensity.veryHeavy ||
              l.largeClots == true ||
              l.bleedingMissed == true,
        ) >
        0)
      ('heavy-periods', 'You logged very heavy bleeding'),
    if (days((l) => (l.painLevel ?? 0) >= 7) > 0)
      ('cramps', 'You logged strong pain'),
  ];

  // Most logged first, so the pick follows what is actually going on.
  final symptomDays = <String, int>{};
  for (final log in recent) {
    for (final symptom in log.symptoms.toSet()) {
      if (_symptomArticles.containsKey(symptom)) {
        symptomDays[symptom] = (symptomDays[symptom] ?? 0) + 1;
      }
    }
    // Low days explained as PMS only where a cycle's phases may be named.
    if (phases && log.moods.any(_lowMoods.contains)) {
      symptomDays['mood'] = (symptomDays['mood'] ?? 0) + 1;
    }
  }
  final ranked = symptomDays.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  for (final entry in ranked) {
    candidates.add(
      entry.key == 'mood'
          ? ('pms-pmdd', 'You logged low or tense days')
          : (
              _symptomArticles[entry.key]!,
              'You logged ${entry.key.toLowerCase()}',
            ),
    );
  }

  if (age != null && age < 18) {
    candidates.addAll(const [
      ('first-three-years', 'For your first years of periods'),
      ('periods-at-school', 'For your first years of periods'),
    ]);
  }
  for (final id in conditionArticleIds) {
    candidates.add((id, 'From a condition you chose'));
  }
  candidates.addAll(switch (stage) {
    LifeStage.tryingToConceive => const [
      ('fertile-window', 'Trying for a pregnancy'),
      ('lh-tests', 'Trying for a pregnancy'),
      ('bbt', 'Trying for a pregnancy'),
    ],
    LifeStage.pregnant => const [
      ('pregnancy-week-guide', 'For pregnancy'),
      ('early-pregnancy', 'For pregnancy'),
    ],
    // Nothing about birth or babies: this stage also follows a loss.
    LifeStage.postpartum => const [
      ('missed-periods', 'While your periods return'),
      ('when-to-get-help', 'While your periods return'),
    ],
    LifeStage.perimenopause => const [
      ('perimenopause', 'For perimenopause'),
      ('menopause-hrt', 'For perimenopause'),
    ],
    LifeStage.cycling => const [
      ('predictions-are-ranges', 'Good to know'),
      ('cycle-syncing', 'Good to know'),
      ('normal-period', 'Good to know'),
      ('when-to-get-help', 'Good to know'),
    ],
  });

  // Unread first, otherwise in order.
  final seen = <String>{};
  final picks = [
    for (final (id, reason) in candidates)
      if (byId[id] != null && seen.add(id)) ArticlePick(byId[id]!, reason),
  ].where((pick) => fertility || !pickSpeaksOfFertility(pick)).toList();
  return [
    ...picks.where((p) => !read.contains(p.article.id)),
    ...picks.where((p) => read.contains(p.article.id)),
  ].take(limit).toList();
}

/// Whether [pick] is about fertile days or ovulation, which may not be offered
/// while fertility details are off: paused by the person, not estimated on
/// hormonal contraception, or the fertile window switched off. Ovulation pain
/// the person logged is their own record, and stays.
bool pickSpeaksOfFertility(ArticlePick pick) =>
    pick.article.category == ArticleCategory.fertility ||
    (pick.article.id == 'ovulation-pain' &&
        !pick.reason.startsWith('You logged'));

const _lowMoods = {
  'Sad', 'Anxious', 'Irritable', 'Depressed', 'Mood swings', 'Tension', //
  'Angry', 'Panicky', 'Worried', 'Lonely', 'Tense',
};

const _symptomArticles = <String, String>{
  'Cramps': 'cramps',
  'Pelvic discomfort': 'cramps',
  'Back pain': 'cramps',
  'Headache': 'cycle-headaches',
  'Migraine': 'cycle-headaches',
  'Bloating': 'bloating-fluid',
  'Fatigue': 'iron-energy',
  'Low energy': 'iron-energy',
  'Dizziness': 'iron-energy',
  'Insomnia': 'sleep-cycle',
  'Sleep changes': 'sleep-cycle',
  'Poor sleep': 'sleep-cycle',
  'Hot flashes': 'perimenopause',
  'Night sweats': 'perimenopause',
  'Cravings': 'eating-with-cycle',
  'Spotting': 'spotting',
  'Ovulation pain': 'ovulation-pain',
  'Vaginal irritation': 'discharge',
  'Itchiness': 'discharge',
};
