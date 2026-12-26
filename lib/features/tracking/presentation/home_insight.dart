import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/date_helpers.dart';
import '../../../widgets/widgets.dart';
import '../../health/application/urgent_advice_provider.dart';
import '../../health/presentation/urgent_advice_card.dart';
import '../application/cycle_tracker_controller.dart';
import '../application/life_stage_provider.dart';
import '../domain/cycle_deviations.dart';
import '../domain/cycle_samples.dart';
import 'calendar_screen.dart' show calendarEditRequestProvider;

/// The one thing worth saying today, or nothing at all.
///
/// Help comes first, then questions about the records that change every
/// estimate, then a long gap.
class HomeInsight extends ConsumerWidget {
  const HomeInsight({
    super.key,
    required this.data,
    this.pregnant = false,
    this.showAdvice = true,
    this.notes = true,
  });

  final CycleTrackerState data;
  final bool pregnant;

  /// Off while Home's log shows today, which carries today's advice under
  /// the picks that raise it.
  final bool showAdvice;

  /// Off where only advice belongs, such as the positive-test page.
  final bool notes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final card = _card(context, ref);
    return card == null
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.lg),
            child: card,
          );
  }

  Widget? _card(BuildContext context, WidgetRef ref) {
    final log = data.logFor(data.today);
    if (showAdvice && shownUrgentAdvice(ref, log, pregnant: pregnant) != null) {
      return UrgentAdviceSlot(log: log, pregnant: pregnant);
    }
    if (pregnant || !notes) return null;

    final policy = ref.watch(estimatePolicyProvider);
    final controller = ref.read(cycleTrackerControllerProvider.notifier);
    if (data.merges.merges.isNotEmpty && !data.merges.seen) {
      final count = data.merges.merges.length;
      return _Note(
        key: const ValueKey('home-merge-note'),
        symbol: 'period',
        title: count == 1
            ? 'Two period starts were joined'
            : '$count pairs of period starts were joined',
        message:
            'They were a few days apart, so they are now one period. Your '
            'originals are kept.',
        actions: [
          ('Keep it', controller.acknowledgePeriodMerges),
          ('Put them back', controller.undoPeriodMerges),
        ],
      );
    }

    final gap = data.prediction?.missedPeriodGaps.firstOrNull;
    if (gap != null && policy.period) {
      final format = DateFormat.yMMMd();
      return _Note(
        key: const ValueKey('home-missed-note'),
        symbol: 'goal_track_cycle',
        title: 'Did you miss logging a period?',
        message:
            'There are ${gap.days} days between ${format.format(gap.from)} '
            'and ${format.format(gap.to)}.',
        actions: [
          (
            'Add it',
            () async {
              ref.read(calendarEditRequestProvider.notifier).state =
                  addCalendarDays(gap.from, gap.days ~/ 2);
              context.go(AppRoutes.calendar);
            },
          ),
          (
            'It was that long',
            () => controller.confirmCycleLength(gap.eventId),
          ),
        ],
      );
    }

    if (policy.late) {
      final check = checkLongGap(
        CycleSamples(data.periods, through: data.today),
        data.today,
      );
      if (check.isDetected) {
        final days = calendarDaysBetween(
          data.periods
              .map((p) => p.startDate)
              .reduce((a, b) => a.isAfter(b) ? a : b),
          data.today,
        );
        return _Note(
          key: const ValueKey('home-gap-alert'),
          symbol: 'late_period',
          title: '$days days since your last recorded period',
          message:
              'If one is missing, add it. If not, a pregnancy test or a talk '
              'with a doctor is a good next step.',
          actions: [
            ('Your health', () async => context.push(AppRoutes.health)),
          ],
        );
      }
    }

    return null;
  }
}

class _Note extends StatelessWidget {
  const _Note({
    super.key,
    required this.symbol,
    required this.title,
    required this.message,
    required this.actions,
  });

  final String symbol;
  final String title;
  final String message;
  final List<(String, Future<void> Function())> actions;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.fromLTRB(
      AppSpacing.lg,
      AppSpacing.lg,
      AppSpacing.lg,
      AppSpacing.sm,
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppSymbol(symbol, size: 40),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: AppTextStyles.body(
                  fontSize: 16,
                  height: 1.35,
                  fontWeight: FontWeight.w600,
                ).copyWith(color: context.inkColor),
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                message,
                style: AppTextStyles.body(
                  fontSize: 14,
                  height: 1.45,
                ).copyWith(color: context.mutedColor),
              ),
              Wrap(
                spacing: AppSpacing.lg,
                children: [
                  for (final (label, run) in actions)
                    TextButton(
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(0, AppLayout.minTouchTarget),
                      ),
                      onPressed: run,
                      child: Text(label),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
