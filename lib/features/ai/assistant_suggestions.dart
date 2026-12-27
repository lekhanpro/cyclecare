import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../education/application/library_rules.dart';
import '../tracking/application/life_stage_provider.dart';
import '../tracking/domain/life_stage.dart';

/// The questions offered in the assistant, as (symbol, question). They
/// follow the estimate policy and a loss, like every other suggestion: no
/// cycle phases where phases are paused, no fertile window where fertility is
/// not estimated, and nothing about cycles, fertility or babies after a loss.
List<(String, String)> assistantSuggestions({
  required EstimatePolicy policy,
  required bool afterLoss,
}) {
  final cycles =
      !afterLoss &&
      policy.stage != LifeStage.pregnant &&
      policy.stage != LifeStage.postpartum;
  return [
    if (cycles && policy.phases)
      ('cycle_basics', 'What are the phases of a cycle?'),
    if (cycles) ('cramps', 'What helps with cramps?'),
    if (cycles && policy.fertility)
      ('fertile_window', 'How does the fertile window work?'),
    if (cycles) ('stressed', 'Can stress change my cycle?'),
    if (!cycles) ...[
      ('help_now', 'When should I see a doctor?'),
      ('sleep', 'How can I sleep better?'),
      ('fatigue', 'Why do I feel so tired?'),
    ],
  ];
}

final assistantSuggestionsProvider = Provider<List<(String, String)>>(
  (ref) => assistantSuggestions(
    policy: ref.watch(estimatePolicyProvider),
    afterLoss: ref.watch(afterLossProvider),
  ),
);
