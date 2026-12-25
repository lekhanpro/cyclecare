import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/date_helpers.dart';
import '../../../widgets/widgets.dart';
import '../../health/domain/urgent_advice.dart';
import '../../health/presentation/urgent_advice_card.dart';
import '../application/cycle_tracker_controller.dart';
import '../application/life_stage_provider.dart';
import '../domain/cycle_deviations.dart';
import '../domain/cycle_samples.dart';
import 'calendar_screen.dart' show calendarEditRequestProvider;

/// Something the person tends to log around this point in the cycle.
class TimedPattern {
  const TimedPattern({
    required this.symptom,
    required this.cycles,
    required this.outOf,
  });

  final String symptom;
  final int cycles;
  final int outOf;
}

/// Past cycles looked back over, and how many must agree. Three is few, and the
/// sentence on screen gives the counts so nobody has to take our word for it.
const _patternCycles = 6;
const _patternMinimum = 3;

/// The symptom logged within two days of today's cycle day in the most past
/// cycles, when that is at least three of them and at least half. A cycle in
/// which nothing was logged on those days counts neither way: a blank day is
/// not a day without symptoms.
TimedPattern? patternForToday(CycleTrackerState data) {
  final today = data.today;
  final starts =
      {
          for (final period in data.periods)
            if (!period.startDate.isAfter(today)) calendarDay(period.startDate),
        }.toList()
        ..sort((a, b) => b.compareTo(a));
  if (starts.length < _patternMinimum + 1) return null;
  final offset = calendarDaysBetween(starts.first, today);
  final counts = <String, int>{};
  var watched = 0;
  for (var i = 1; i < starts.length && i <= _patternCycles; i++) {
    final seen = <String>{};
    var logged = false;
    for (var d = -2; d <= 2; d++) {
      if (offset + d < 0) continue;
      final day = addCalendarDays(starts[i], offset + d);
      if (!day.isBefore(starts[i - 1])) continue;
      final symptoms = data.logFor(day)?.symptoms ?? const [];
      logged |= symptoms.isNotEmpty;
      seen.addAll(symptoms.where((s) => s != 'None'));
    }
    if (logged) watched++;
    for (final symptom in seen) {
      counts[symptom] = (counts[symptom] ?? 0) + 1;
    }
  }
  if (counts.isEmpty) return null;
  final best = counts.entries.reduce((a, b) => b.value > a.value ? b : a);
  if (best.value < _patternMinimum || best.value * 2 < watched) return null;
  return TimedPattern(symptom: best.key, cycles: best.value, outOf: watched);
}

/// The one thing worth saying today, or nothing at all.
///
/// Help comes first, then questions about the records that change every
/// estimate, then a long gap, then a pattern.
class HomeInsight extends ConsumerWidget {
  const HomeInsight({super.key, required this.data, this.pregnant = false});

  final CycleTrackerState data;
  final bool pregnant;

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
    final advice = log == null ? null : urgentAdviceFor(log, pregnant: pregnant);
    if (advice != null &&
        !ref
            .watch(dismissedAdviceProvider)
            .contains(DismissedAdviceNotifier.id(log!.date, advice.reason))) {
      return UrgentAdviceSlot(log: log, pregnant: pregnant);
    }
    if (pregnant) return null;

    final policy = ref.watch(estimatePolicyProvider);
    final controller = ref.read(cycleTrackerControllerProvider.notifier);
    if (data.merges.merges.isNotEmpty && !data.merges.seen) {
      final count = data.merges.merges.length;
      return _Note(
        key: const ValueKey('home-merge-note'),
        icon: AppIcons.period,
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
        icon: AppIcons.calendar,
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
          icon: AppIcons.medicalInfo,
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

    final pattern = patternForToday(data);
    if (pattern != null && !(log?.symptoms.contains(pattern.symptom) ?? false)) {
      return _Note(
        key: const ValueKey('home-pattern-note'),
        icon: AppIcons.insights,
        title: '${pattern.symptom} around now',
        message:
            'You logged it at this point in ${pattern.cycles} of the '
            '${pattern.outOf} past cycles you have notes for.',
        actions: [
          ('See your patterns', () async => context.go(AppRoutes.insights)),
        ],
      );
    }
    return null;
  }
}

class _Note extends StatelessWidget {
  const _Note({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    required this.actions,
  });

  final IconData icon;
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
        ExcludeSemantics(
          child: Icon(icon, size: 22, color: context.accent.text),
        ),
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
