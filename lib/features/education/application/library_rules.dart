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

/// A pregnancy ended without a birth, and no period has been recorded since.
final afterLossProvider = Provider<bool>((ref) {
  final since = ref.watch(postpartumProvider).valueOrNull;
  return since != null &&
      !since.birth &&
      ref.watch(estimatePolicyProvider).stage == LifeStage.postpartum;
});
