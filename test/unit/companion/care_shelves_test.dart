import 'package:cyclecare/features/education/domain/article.dart';
import 'package:cyclecare/features/education/domain/article_library.dart';
import 'package:cyclecare/features/pet/domain/care_shelves.dart';
import 'package:cyclecare/features/tracking/domain/life_stage.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  List<CareShelf> shelves(
    LifeStage stage, {
    bool loss = false,
    bool fertility = true,
    bool gentle = false,
  }) => careShelves(
    stage: stage,
    loss: loss,
    fertility: fertility,
    gentle: gentle,
  );

  test('a loss leaves comfort and checks', () {
    expect(shelves(LifeStage.postpartum, loss: true, gentle: true), [
      CareShelf.comfort,
      CareShelf.check,
    ]);
  });

  test('fertility follows the goal and the estimate policy', () {
    expect(shelves(LifeStage.cycling), CareShelf.values);
    expect(shelves(LifeStage.tryingToConceive)[1], CareShelf.fertility);
    for (final stage in LifeStage.values) {
      expect(
        shelves(stage, fertility: false),
        isNot(contains(CareShelf.fertility)),
      );
    }
    for (final stage in [LifeStage.pregnant, LifeStage.postpartum]) {
      expect(shelves(stage), isNot(contains(CareShelf.fertility)));
      expect(shelves(stage), isNot(contains(CareShelf.body)));
    }
  });

  test('comfort comes first on a hard day, and nothing is lost for it', () {
    for (final stage in LifeStage.values) {
      final gentle = shelves(stage, gentle: true);
      expect(gentle.first, CareShelf.comfort);
      expect(gentle.toSet(), shelves(stage).toSet());
    }
  });

  test('every article on a shelf exists and suits the stage', () {
    for (final shelf in CareShelf.values) {
      for (final stage in LifeStage.values) {
        for (final id in careArticles(shelf, stage)) {
          final article = articleById(id);
          expect(article, isNotNull, reason: id);
          if (stage == LifeStage.cycling || stage == LifeStage.perimenopause) {
            expect(article!.category, isNot(ArticleCategory.pregnancy));
          }
        }
      }
    }
  });
}
