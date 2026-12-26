import 'package:cyclecare/features/education/application/library_rules.dart';
import 'package:cyclecare/features/education/education_screen.dart';
import 'package:cyclecare/features/education/presentation/article_shelf.dart';
import 'package:cyclecare/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shots/shot_harness.dart';

void main() {
  setUpAll(loadShotFonts);

  Finder subject(ArticleCategory category) =>
      find.byKey(ValueKey('subject-${category.name}'));

  Future<void> end(WidgetTester tester) async {
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 5));
  }

  testWidgets('it opens on the shelf it came from, and any subject is a tap', (
    tester,
  ) async {
    await pumpShotScreen(
      tester,
      const EducationScreen(
        title: 'Fertility',
        categories: {ArticleCategory.fertility},
      ),
      height: 2400,
    );
    expect(
      tester.widget<ItemPill>(subject(ArticleCategory.fertility)).selected,
      isTrue,
    );
    final fertility = kArticles.where(
      (a) => a.category == ArticleCategory.fertility,
    );
    for (final article in fertility) {
      expect(find.text(article.title), findsOneWidget);
    }
    expect(find.text('Why Cramps Happen'), findsNothing);

    await tester.ensureVisible(subject(ArticleCategory.symptoms));
    await tester.tap(subject(ArticleCategory.symptoms));
    await settleShot(tester);
    expect(find.text('Why Cramps Happen'), findsOneWidget);
    expect(find.text(fertility.first.title), findsNothing);
    await end(tester);
  });

  testWidgets('a search looks through every article and can come up empty', (
    tester,
  ) async {
    await pumpShotScreen(tester, const EducationScreen(search: true));
    await tester.enterText(find.byType(TextField), 'fibroids');
    await settleShot(tester);
    expect(find.text('Fibroids'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'zzzz');
    await settleShot(tester);
    expect(find.text('No articles match'), findsOneWidget);
    await tester.tap(find.text('See all articles'));
    await settleShot(tester);
    expect(find.text('Start here'), findsOneWidget);
    await end(tester);
  });

  testWidgets('only the shelves in sight are built', (tester) async {
    await pumpShotScreen(tester, const EducationScreen());
    expect(
      find.byType(ArticleCard, skipOffstage: false).evaluate().length,
      lessThan(20),
    );
    await end(tester);
  });

  testWidgets('after a loss it does not offer cycles, fertility or babies', (
    tester,
  ) async {
    await pumpShotScreen(
      tester,
      const EducationScreen(),
      prefs: {
        ...ShotSeed.empty(),
        'cc.life.postpartum_since': ShotSeed.today
            .subtract(const Duration(days: 9))
            .toIso8601String(),
        'cc.life.postpartum_birth': false,
      },
      height: 3600,
    );
    for (final category in kNotAfterLoss) {
      expect(subject(category), findsNothing);
    }
    for (final card in tester.widgetList<ArticleCard>(
      find.byType(ArticleCard),
    )) {
      expect(kNotAfterLoss, isNot(contains(card.article.category)));
    }
    // Someone who looks for it still finds it.
    await tester.enterText(find.byType(TextField), 'pregnancy');
    await settleShot(tester);
    expect(find.text('Early Signs of Pregnancy'), findsOneWidget);
    await end(tester);
  });
}
