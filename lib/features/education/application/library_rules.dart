import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../tracking/application/life_stage_provider.dart';
import '../../tracking/domain/life_stage.dart';
import '../domain/article.dart';

/// Subjects that are not offered after a loss: cycles, fertility and babies.
/// Search still finds them, for someone who goes looking.
const Set<ArticleCategory> kNotAfterLoss = {
  ArticleCategory.basics,
  ArticleCategory.fertility,
  ArticleCategory.contraception,
  ArticleCategory.pregnancy,
  ArticleCategory.lifeStages,
};

/// The articles offered after a loss, chosen one by one: the subjects above
/// are the ones never offered, but symptoms, nutrition and wellbeing are
/// mostly about cycles too (PMS, cramps, eating or moving with a cycle). These
/// are about getting help, bleeding, sleep, iron and stress. Search still
/// finds the rest.
const Set<String> kAfterLossArticleIds = {
  'when-to-get-help',
  'heavy-periods',
  'period-products',
  'iron-energy',
  'sleep-cycle',
  'stress-late',
};

/// Subjects that are not offered in first period mode: sex, contraception,
/// getting pregnant and pregnancy. Search still finds them.
const Set<ArticleCategory> kNotInFirstPeriods = {
  ArticleCategory.fertility,
  ArticleCategory.contraception,
  ArticleCategory.sexualHealth,
  ArticleCategory.pregnancy,
};

/// Whether [article] may be offered: after a loss only one from
/// [kAfterLossArticleIds], in first period mode none from
/// [kNotInFirstPeriods], and otherwise always. Picks, shelves, subjects and
/// related articles all use this.
bool offeredNow(
  Article article, {
  required bool afterLoss,
  bool firstPeriods = false,
}) => afterLoss
    ? kAfterLossArticleIds.contains(article.id)
    : !firstPeriods || !kNotInFirstPeriods.contains(article.category);

/// [offeredNow] for where this person is.
final articleOfferedProvider = Provider<bool Function(Article)>((ref) {
  final afterLoss = ref.watch(afterLossProvider);
  final firstPeriods = ref.watch(
    estimatePolicyProvider.select((p) => p.firstPeriods),
  );
  return (article) =>
      offeredNow(article, afterLoss: afterLoss, firstPeriods: firstPeriods);
});

/// A pregnancy ended without a birth, and no period has been recorded since.
final afterLossProvider = Provider<bool>((ref) {
  final since = ref.watch(postpartumProvider).valueOrNull;
  return since != null &&
      !since.birth &&
      ref.watch(estimatePolicyProvider).stage == LifeStage.postpartum;
});
