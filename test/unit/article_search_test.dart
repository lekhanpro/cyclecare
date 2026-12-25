import 'package:cyclecare/features/education/domain/article_library.dart';
import 'package:cyclecare/features/education/domain/article_picks.dart';
import 'package:cyclecare/features/education/domain/article_search.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/life_stage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  List<String> ids(String query) => [
    for (final hit in searchArticles(query, kArticles)) hit.article.id,
  ];

  // Each of these returned unrelated articles before: the search looked at 26
  // of 45 articles and matched parts of words.
  const answers = {
    'can I get the morning after pill': 'emergency-contraception',
    'plan b time limit': 'emergency-contraception',
    'toxic shock from tampons': 'period-products',
    'PCOS symptoms': 'pcos',
    'does endo show on a scan': 'endometriosis',
    'why am I so tired before my period?': 'iron-energy',
    'Can stress change my cycle?': 'stress-late',
    'when should I take a pregnancy test': 'pregnancy-tests',
    'hot flashes at night': 'menopause-hrt',
    'my period is late': 'missed-periods',
    'cycle syncing workouts': 'cycle-syncing',
    'period leaks at school': 'periods-at-school',
    'What are the phases of a cycle?': 'cycle-phases',
    'What helps with cramps?': 'cramps',
    'How does the fertile window work?': 'fertile-window',
    'smelly discharge': 'discharge',
    'fibroid': 'fibroids',
  };
  for (final MapEntry(:key, :value) in answers.entries) {
    test('"$key" finds $value', () => expect(ids(key), contains(value)));
  }

  test('unrelated or empty questions find nothing', () {
    for (final query in [
      'How do I fix the brakes on the car',
      'who won the football',
      'xylophonexyz',
      'what is the',
      '',
      '???',
    ]) {
      expect(ids(query), isEmpty, reason: query);
    }
  });

  test('whole words only: "car" is not "care"', () {
    expect(ids('car'), isEmpty);
  });

  test('typing matches the start of the last word', () {
    final typed = searchArticles('endom', kArticles, typing: true);
    expect(typed.first.article.id, 'endometriosis');
    expect(searchArticles('endom', kArticles), isEmpty);
  });

  test('an excerpt keeps the reason to get help', () {
    final hit = searchArticles(
      'period products tampon',
      kArticles,
    ).firstWhere((h) => h.article.id == 'period-products');
    expect([hit.passage, ...hit.cautions].join(' '), contains('emergency'));
  });

  test('every hand-picked related article exists', () {
    for (final MapEntry(:key, :value) in kRelatedArticles.entries) {
      expect(articleById(key), isNotNull, reason: key);
      for (final id in value) {
        expect(articleById(id), isNotNull, reason: '$key -> $id');
        expect(id, isNot(key));
      }
    }
    for (final article in kArticles) {
      expect(
        relatedArticles(article, kArticles).length,
        greaterThanOrEqualTo(2),
        reason: article.id,
      );
    }
  });

  group('for you today', () {
    final today = DateTime(2026, 9, 20);
    List<ArticlePick> picks({
      List<DailyLog> logs = const [],
      LifeStage stage = LifeStage.cycling,
      Set<String> read = const {},
      int? age,
    }) => pickArticles(
      today: today,
      articles: kArticles,
      logs: logs,
      stage: stage,
      conditionArticleIds: const [],
      read: read,
      age: age,
    );

    test('follow recent logs and say why', () {
      final result = picks(
        logs: [
          DailyLog(date: DateTime(2026, 9, 19), symptoms: const ['Migraine']),
          DailyLog(date: DateTime(2026, 9, 18), symptoms: const ['Migraine']),
          DailyLog(date: DateTime(2026, 9, 18), symptoms: const ['Bloating']),
          DailyLog(date: DateTime(2026, 8, 1), symptoms: const ['Spotting']),
        ],
      );
      expect(result.first.article.id, 'cycle-headaches');
      expect(result.first.reason, 'You logged migraine');
      expect(result.map((p) => p.article.id), isNot(contains('spotting')));
    });

    test('private records never shape them', () {
      final result = picks(
        logs: [
          DailyLog(
            date: today,
            pregnancyTest: 'Positive',
            intimacy: 'Partnered',
            painContexts: const ['During or after sex'],
          ),
        ],
      );
      expect(result.map((p) => p.reason).toSet(), {'Good to know'});
    });

    test('nothing about babies after a pregnancy ended', () {
      final text = picks(
        stage: LifeStage.postpartum,
      ).map((p) => '${p.article.title} ${p.reason}').join(' ').toLowerCase();
      expect(text, isNot(contains('birth')));
      expect(text, isNot(contains('pregnan')));
    });

    test('unread first, and teens get the early-years articles', () {
      expect(
        picks(read: {'predictions-are-ranges'}).first.article.id,
        'cycle-syncing',
      );
      expect(picks(age: 14).first.article.id, 'first-three-years');
    });
  });
}
