import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/ai/assistant_suggestions.dart';
import 'package:cyclecare/features/education/application/article_picks_provider.dart';
import 'package:cyclecare/features/education/application/library_rules.dart';
import 'package:cyclecare/features/education/domain/article_library.dart';
import 'package:cyclecare/features/education/domain/article_picks.dart';
import 'package:cyclecare/features/education/education_screen.dart';
import 'package:cyclecare/features/education/presentation/article_shelf.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/life_stage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../shots/shot_harness.dart';
import '../../support/home_seeds.dart';
import '../../support/seeded_container.dart';

// Review 3.1, finding 8: after a loss, nothing about cycles, by article.
void main() {
  final today = ShotSeed.today;
  Map<String, Object> afterLoss({List<DailyLog> logs = const []}) => homeSeed(
    cycleDay: 80,
    logs: logs,
    extra: {
      'cc.life.postpartum_since': addCalendarDays(today, -6).toIso8601String(),
      'cc.life.postpartum_birth': false,
    },
  );
  final lowAndAching = [
    DailyLog(
      date: addCalendarDays(today, -1),
      moods: const ['Sad'],
      symptoms: const ['Cramps', 'Ovulation pain', 'Cravings'],
    ),
  ];

  test('the list holds nothing from a subject never offered', () {
    for (final id in kAfterLossArticleIds) {
      final article = articleById(id);
      expect(article, isNotNull, reason: id);
      expect(kNotAfterLoss, isNot(contains(article!.category)), reason: id);
    }
  });

  test('low days are not explained as PMS where phases are paused', () {
    final picks = pickArticles(
      today: today,
      articles: kArticles,
      logs: lowAndAching,
      stage: LifeStage.cycling,
      conditionArticleIds: const [],
      read: const {},
      phases: false,
    );
    expect(picks.map((p) => p.article.id), isNot(contains('pms-pmdd')));
  });

  testWidgets('For you today offers only the listed articles', (tester) async {
    final container = await seededContainer(
      tester,
      afterLoss(logs: lowAndAching),
    );
    expect(container.read(afterLossProvider), isTrue);
    final picks = container.read(articlePicksProvider);
    expect(picks, isNotEmpty);
    for (final pick in picks) {
      expect(kAfterLossArticleIds, contains(pick.article.id));
    }
    expect(
      container.read(assistantSuggestionsProvider).map((s) => s.$2).join(' '),
      isNot(matches(RegExp('cycle|fertile|phase', caseSensitive: false))),
    );
  });

  testWidgets('Learn shows no cycle article on its shelves or subjects', (
    tester,
  ) async {
    await loadShotFontsOnce(tester);
    await pumpShotScreen(
      tester,
      const EducationScreen(),
      prefs: afterLoss(logs: lowAndAching),
      height: 4000,
    );
    final shown = [
      for (final card in tester.widgetList<ArticleCard>(
        find.byType(ArticleCard),
      ))
        card.article.id,
    ];
    expect(shown, isNotEmpty);
    for (final id in shown) {
      expect(kAfterLossArticleIds, contains(id));
    }
    expect(find.text('PMS and PMDD'), findsNothing);
    // A subject lists only what is offered.
    await tester.tap(find.byKey(const ValueKey('subject-symptoms')));
    await settleShot(tester);
    for (final card in tester.widgetList<ArticleCard>(
      find.byType(ArticleCard),
    )) {
      expect(kAfterLossArticleIds, contains(card.article.id));
    }
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 5));
  });

  test(
    'the assistant offers no phase or fertile window where they are off',
    () {
      final hormonal = resolveEstimatePolicy(
        goal: TrackingGoal.trackPeriods,
        pregnancyActive: false,
        postpartum: false,
        hormonalContraception: true,
        predictPeriods: true,
      );
      final questions = assistantSuggestions(
        policy: hormonal,
        afterLoss: false,
      ).map((s) => s.$2);
      expect(questions, isNot(contains('How does the fertile window work?')));
      expect(questions, isNot(contains('What are the phases of a cycle?')));
      expect(questions, isNotEmpty);
    },
  );
}

Future<void> loadShotFontsOnce(WidgetTester tester) =>
    tester.runAsync(loadShotFonts);
