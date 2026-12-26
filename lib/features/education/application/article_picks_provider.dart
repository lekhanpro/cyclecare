import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/today_provider.dart';
import '../../health/application/health_controller.dart';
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
  return pickArticles(
    today: today,
    articles: afterLoss
        ? [
            for (final article in kArticles)
              if (!kNotAfterLoss.contains(article.category)) article,
          ]
        : kArticles,
    logs: tracker.logs,
    stage: ref.watch(estimatePolicyProvider).stage,
    conditionArticleIds: ref.watch(conditionSuggestionsProvider).articleIds,
    read: ref.watch(educationProgressProvider).toSet(),
    age: born == null ? null : today.year - born,
  );
});
