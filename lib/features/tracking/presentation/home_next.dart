import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../stories/application/stories_provider.dart';
import '../domain/log_symbols.g.dart';
import '../domain/logging_catalog_groups.dart';

/// "What usually comes next", with the count behind each line. Nothing at all
/// where the records say too little.
class HomeNext extends ConsumerWidget {
  const HomeNext({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final outlook = ref.watch(symptomOutlookProvider);
    if (outlook.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.xxl),
      child: Column(
        key: const ValueKey('home-next'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionHeader(title: 'What usually comes next'),
          AppCard(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.md,
            ),
            child: Column(
              children: [
                for (final item in outlook)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: MergeSemantics(
                      child: Row(
                        children: [
                          AppSymbol(
                            logSymbols[symptomPick(item.symptom)?.id] ??
                                'symptoms',
                            size: 44,
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.symptom,
                                  style: AppTextStyles.body(
                                    fontSize: 16,
                                    height: 1.3,
                                    fontWeight: FontWeight.w600,
                                  ).copyWith(color: context.inkColor),
                                ),
                                Text(
                                  '${item.when}, in ${item.count}',
                                  style: AppTextStyles.footnote.copyWith(
                                    color: context.mutedColor,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
