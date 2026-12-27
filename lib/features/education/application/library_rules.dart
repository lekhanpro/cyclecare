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

/// Whether [article] may be offered: always, or after a loss only from
/// [kAfterLossArticleIds]. Picks, shelves, subjects and related articles all
/// use this.
bool offeredNow(Article article, {required bool afterLoss}) =>
    !afterLoss || kAfterLossArticleIds.contains(article.id);

/// A pregnancy ended without a birth, and no period has been recorded since.
final afterLossProvider = Provider<bool>((ref) {
  final since = ref.watch(postpartumProvider).valueOrNull;
  return since != null &&
      !since.birth &&
      ref.watch(estimatePolicyProvider).stage == LifeStage.postpartum;
});
