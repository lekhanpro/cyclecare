import '../../../core/theme/app_tones.dart';
import '../../../widgets/art/paper_art.dart';
import '../domain/article.dart';

/// The picture and colour of an article, the same wherever it is offered.
extension ArticleArt on Article {
  AppTone get tone => category.cardTone;

  ArtScene get scene => _scenes[id] ?? category._scene;
}

extension ArticleCategoryArt on ArticleCategory {
  AppTone get cardTone => switch (this) {
    ArticleCategory.basics => AppTone.rose,
    ArticleCategory.fertility => AppTone.teal,
    ArticleCategory.symptoms => AppTone.violet,
    ArticleCategory.nutrition => AppTone.honey,
    ArticleCategory.conditions => AppTone.clay,
    ArticleCategory.wellbeing => AppTone.blue,
    ArticleCategory.contraception => AppTone.magenta,
    ArticleCategory.pregnancy => AppTone.peach,
    ArticleCategory.lifeStages => AppTone.sage,
    ArticleCategory.sexualHealth => AppTone.magenta,
  };

  ArtScene get _scene => switch (this) {
    ArticleCategory.basics => ArtScene.moonHills,
    ArticleCategory.fertility => ArtScene.flower,
    ArticleCategory.symptoms => ArtScene.hotWaterBottle,
    ArticleCategory.nutrition => ArtScene.bowl,
    ArticleCategory.conditions => ArtScene.leaves,
    ArticleCategory.wellbeing => ArtScene.blanket,
    ArticleCategory.contraception => ArtScene.umbrella,
    ArticleCategory.pregnancy => ArtScene.sunWindow,
    ArticleCategory.lifeStages => ArtScene.path,
    ArticleCategory.sexualHealth => ArtScene.umbrella,
  };
}

const Map<String, ArtScene> _scenes = {
  'cycle-phases': ArtScene.moonHills,
  'cycle-length': ArtScene.path,
  'reading-flow': ArtScene.notebook,
  'hormones-101': ArtScene.flower,
  'real-world-cycles': ArtScene.book,
  'irregular-periods': ArtScene.leaves,
  'normal-period': ArtScene.teaCup,
  // A forecast, so weather.
  'predictions-are-ranges': ArtScene.umbrella,
  'missed-periods': ArtScene.notebook,
  'fertile-window': ArtScene.sunWindow,
  'bbt': ArtScene.moonHills,
  'cervical-mucus': ArtScene.waterGlass,
  'lh-tests': ArtScene.notebook,
  'cramps': ArtScene.hotWaterBottle,
  'pms-pmdd': ArtScene.umbrella,
  'cycle-headaches': ArtScene.moonHills,
  'heavy-periods': ArtScene.blanket,
  'spotting': ArtScene.flower,
  'ovulation-pain': ArtScene.bath,
  'discharge': ArtScene.waterGlass,
  'eating-with-cycle': ArtScene.bowl,
  'iron-energy': ArtScene.leaves,
  'bloating-fluid': ArtScene.teaCup,
  'pcos': ArtScene.flower,
  'endometriosis': ArtScene.hotWaterBottle,
  'thyroid-cycle': ArtScene.sunWindow,
  'adenomyosis': ArtScene.blanket,
  'fibroids': ArtScene.leaves,
  'sleep-cycle': ArtScene.moonHills,
  'movement-cycle': ArtScene.path,
  'stress-late': ArtScene.bath,
  'period-products': ArtScene.leaves,
  'cycle-syncing': ArtScene.sunWindow,
  'when-to-get-help': ArtScene.notebook,
  'contraception-basics': ArtScene.umbrella,
  'contraception-effectiveness': ArtScene.book,
  'emergency-contraception': ArtScene.sunWindow,
  'fertility-awareness': ArtScene.notebook,
  'pregnancy-tests': ArtScene.notebook,
  'early-pregnancy': ArtScene.flower,
  'pregnancy-week-guide': ArtScene.sunWindow,
  'after-birth': ArtScene.bath,
  'perimenopause': ArtScene.leaves,
  'menopause-hrt': ArtScene.sunWindow,
  'first-periods': ArtScene.flower,
  'first-three-years': ArtScene.path,
  'periods-at-school': ArtScene.book,
};
