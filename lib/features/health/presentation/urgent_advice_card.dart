import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../pregnancy/application/pregnancy_controller.dart';
import '../../tracking/domain/cycle_models.dart';
import '../domain/urgent_advice.dart';
import 'get_help_sheet.dart';

/// Advice cards the person closed, as "day:reason", so a card is shown once
/// for a day and not again after a restart.
final dismissedAdviceProvider =
    NotifierProvider<DismissedAdviceNotifier, Set<String>>(
      DismissedAdviceNotifier.new,
    );

class DismissedAdviceNotifier extends Notifier<Set<String>> {
  static const storageKey = 'cc.health.advice_dismissed';

  static String id(DateTime day, UrgentReason reason) =>
      '${DateFormat('yyyy-MM-dd').format(day)}:${reason.name}';

  Future<void> _loading = Future.value();

  @override
  Set<String> build() {
    _loading = _load();
    return const {};
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    state = {...prefs.getStringList(storageKey) ?? const [], ...state};
  }

  Future<void> dismiss(DateTime day, UrgentReason reason) async {
    state = {...state, id(day, reason)};
    await _loading; // Merges what was stored into state first.
    // The list only has to outlive the days people edit, not grow forever.
    final kept = state.toList()..sort();
    await (await SharedPreferences.getInstance()).setStringList(
      storageKey,
      kept.length > 60 ? kept.sublist(kept.length - 60) : kept,
    );
  }
}

/// Shows the advice for [log], or nothing. Drop it on any screen that shows a
/// saved day.
class UrgentAdviceSlot extends ConsumerWidget {
  const UrgentAdviceSlot({super.key, required this.log, this.pregnant = false});

  final DailyLog? log;
  final bool pregnant;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final log = this.log;
    // Read here, not left to callers: the sheets that show this slot did not
    // pass it, so bleeding in pregnancy went without advice.
    final pregnant = this.pregnant ||
        (ref.watch(pregnancyProvider).valueOrNull?.isActive ?? false);
    final advice = log == null
        ? null
        : urgentAdviceFor(log, pregnant: pregnant);
    if (advice == null ||
        ref
            .watch(dismissedAdviceProvider)
            .contains(DismissedAdviceNotifier.id(log!.date, advice.reason))) {
      return const SizedBox.shrink();
    }
    return UrgentAdviceCard(
      advice: advice,
      onDismiss: () => ref
          .read(dismissedAdviceProvider.notifier)
          .dismiss(log.date, advice.reason),
    );
  }
}

/// The advice with its one action, and a close button when it can be closed.
class UrgentAdviceCard extends StatelessWidget {
  const UrgentAdviceCard({super.key, required this.advice, this.onDismiss});

  final UrgentAdvice advice;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) => AppCard(
    borderColor: AppColors.error.withValues(alpha: 0.5),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        UrgentAdviceText(advice: advice),
        const SizedBox(height: AppSpacing.lg),
        PrimaryButton(
          label: 'Get help',
          icon: AppIcons.help,
          onPressed: () => showGetHelpSheet(context, reason: advice.reason),
        ),
        if (onDismiss != null) ...[
          const SizedBox(height: AppSpacing.sm),
          PrimaryButton(label: 'Close', outlined: true, onPressed: onDismiss),
        ],
      ],
    ),
  );
}
