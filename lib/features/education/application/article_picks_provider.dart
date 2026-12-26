import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/today_provider.dart';
import '../../health/application/health_controller.dart';
import '../../modes/application/conceive_controller.dart';
import '../../tracking/application/cycle_tracker_controller.dart';
import '../../tracking/application/life_stage_provider.dart';
import '../domain/article_library.dart';
import '../domain/article_picks.dart';
import 'education_controller.dart';
import 'library_rules.dart';

/// "For you today" on the Learn page.
final articlePicksProvider = Provider<List<ArticlePick>>((ref) {
  final tracker = ref.watch(cycleTrackerControllerProvider).valueOrNull;
  if (tracker == null) return const [];
  final today = ref.watch(todayProvider);
  final born = tracker.preferences.profileBirthYear;
  final afterLoss = ref.watch(afterLossProvider);
  final policy = ref.watch(estimatePolicyProvider);
  return pickArticles(
    today: today,
    articles: afterLoss
        ? [
            for (final article in kArticles)
              if (!kNotAfterLoss.contains(article.category)) article,
          ]
        : kArticles,
    logs: tracker.logs,
    stage: policy.stage,
    // Off with the policy, and on the days someone trying to conceive asked
    // for a break, so Care, Learn and the stories agree.
    fertility:
        policy.fertility &&
        !(ref.watch(conceiveChoicesProvider).valueOrNull?.isQuietOn(today) ??
            false),
    conditionArticleIds: ref.watch(conditionSuggestionsProvider).articleIds,
    read: ref.watch(educationProgressProvider).toSet(),
    age: born == null ? null : today.year - born,
  );
});
