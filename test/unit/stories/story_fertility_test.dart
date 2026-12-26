import 'package:cyclecare/features/education/domain/article.dart';
import 'package:cyclecare/features/education/domain/article_library.dart';
import 'package:cyclecare/features/education/domain/article_picks.dart';
import 'package:cyclecare/features/stories/domain/story_rules.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/life_stage.dart';
import 'package:flutter_test/flutter_test.dart';

// Review 3.1, finding 4: fertility details off means no fertility card.
void main() {
  final today = DateTime(2026, 6, 20);
  const conceiving = EstimatePolicy(stage: LifeStage.tryingToConceive);

  List<ArticlePick> picks({bool fertility = true, List<DailyLog>? logs}) =>
      pickArticles(
        today: today,
        articles: kArticles,
        logs: logs ?? const [],
        stage: LifeStage.tryingToConceive,
        conditionArticleIds: const [],
        read: const {},
        fertility: fertility,
      );

  test('trying to conceive with fertility details off picks none of them', () {
    expect(
      picks().map((p) => p.article.category),
      contains(ArticleCategory.fertility),
      reason: 'with them on, they are picked',
    );
    expect(
      picks(fertility: false).map((p) => p.article.category),
      isNot(contains(ArticleCategory.fertility)),
    );
  });

  test('logged ovulation pain is still explained', () {
    final logged = picks(
      fertility: false,
      logs: [
        DailyLog(date: today, symptoms: const ['Ovulation pain']),
      ],
    );
    expect(logged.map((p) => p.article.id), contains('ovulation-pain'));
  });

  test('the story rail drops fertility picks it is handed', () {
    final stories = storiesFor(
      StoryFacts(
        today: today,
        policy: conceiving,
        fertility: false,
        cycleDay: 3,
        picks: picks(),
      ),
    );
    final said = [for (final s in stories) s.articleId];
    for (final id in ['fertile-window', 'lh-tests', 'bbt', 'cervical-mucus']) {
      expect(said, isNot(contains(id)), reason: id);
    }
    expect(stories.length, inInclusiveRange(kFewestStories, kMostStories));
  });
}
