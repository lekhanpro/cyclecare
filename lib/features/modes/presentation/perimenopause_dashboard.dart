import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/today_provider.dart';
import '../../../core/services/haptics.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/calendar_day.dart';
import '../../../widgets/widgets.dart';
import '../../pregnancy/presentation/care_widgets.dart';
import '../../tracking/application/cycle_tracker_controller.dart';
import '../../tracking/application/life_stage_provider.dart';
import '../../tracking/domain/life_stage.dart';
import '../application/hot_flush_controller.dart';
import '../domain/perimenopause_guidance.dart';

/// Perimenopause: a one-tap hot flush log, sleep, and what the cycles show.
class PerimenopauseDashboard extends ConsumerWidget {
  const PerimenopauseDashboard({super.key, required this.data});

  final CycleTrackerState data;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final hormonal =
        ref.watch(estimatePolicyProvider).pause == EstimatePause.hormonal;
    final bleeding = bleedingDays(
      periods: data.periods,
      logs: data.logs,
      today: today,
    );
    final months = monthsSinceBleeding(bleeding, today);
    final late = hormonal ? null : bleedingAfterTwelveMonths(bleeding, today);
    final changes = hormonal
        ? const <String>[]
        : cycleChangeObservations(periods: data.periods, today: today);
    final earlyNote = earlyChangeNote(
      data.preferences.profileBirthYear,
      today,
    );
    final recent = [
      for (final log in data.logs)
        if (calendarDaysBetween(log.date, today) case >= 0 && < 14) log,
    ];
    final sleep = [
      for (final log in recent)
        if (log.sleepHours != null) log.sleepHours!,
    ];
    final sweats = recent
        .where((l) => l.symptoms.contains('Night sweats'))
        .length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (late != null) ...[
          InfoBanner(
            icon: AppIcons.medicalInfo,
            tone: AppColors.warning,
            title: 'See a doctor about this bleeding',
            message:
                'You recorded bleeding on ${DateFormat.yMMMd().format(late)}, '
                'after 12 months or more without any. It is often harmless, '
                'but it needs checking, even if it was light or happened once.',
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        const _FlushCard(),
        const SectionGap(),
        CareCard(
          title: switch (months) {
            null => 'Months without a period',
            0 => 'Less than a month since your last bleed',
            1 => '1 month since your last bleed',
            _ => '$months months since your last bleed',
          },
          lines: [
            if (months == null)
              'Log a period to start counting.'
            else if (hormonal)
              'Hormonal contraception can stop bleeding, so this count does '
                  'not show where you are.'
            else if (months < 12)
              'Menopause is usually when there has been no period for 12 '
                  'months. You can still get pregnant before then.'
            else
              'It has been 12 months or more. Any bleeding from now on, even '
                  'light or once, needs a doctor.',
          ],
        ),
        const SectionGap(),
        CareCard(
          title: 'What your cycles show',
          lines: [
            if (hormonal)
              'Bleeds on hormonal contraception are not cycles, so they are '
                  'not compared here.'
            else if (changes.isEmpty)
              'Three complete cycles are needed before anything can be said.'
            else ...[
              ...changes,
              'Changes like these are common in perimenopause and can have '
                  'other causes.',
            ],
            if (earlyNote != null) earlyNote,
          ],
        ),
        const SectionGap(),
        CareCard(
          title: 'Sleep, last 14 days',
          lines: [
            if (sleep.isEmpty)
              'No sleep logged yet.'
            else
              'About '
                  '${(sleep.reduce((a, b) => a + b) / sleep.length).toStringAsFixed(1)} '
                  'hours a night, from ${sleep.length} '
                  '${sleep.length == 1 ? 'night' : 'nights'}.',
            if (sweats > 0)
              'Night sweats on $sweats ${sweats == 1 ? 'day' : 'days'}.',
          ],
          children: [
            const SizedBox(height: AppSpacing.md),
            OutlinedButton(
              onPressed: () => openTodayLog(context, ref),
              child: const Text('Log sleep and symptoms'),
            ),
          ],
        ),
        const SectionGap(),
        const SourceLinks(sources: perimenopauseSources),
      ],
    );
  }
}

class _FlushCard extends ConsumerWidget {
  const _FlushCard();

  static const _days = 14;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final flushes =
        ref.watch(hotFlushesProvider).valueOrNull ?? const <HotFlush>[];
    final counts = flushesPerDay(flushes, today, _days);
    final total = counts.fold(0, (a, b) => a + b);
    final strong = flushes
        .where(
          (f) =>
              f.severity == FlushSeverity.strong &&
              calendarDaysBetween(f.at, today) < _days,
        )
        .length;
    return AppCard(
      emphasis: CardEmphasis.floating,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              'Hot flush?',
              style: AppTextStyles.heading(
                fontSize: 28,
                height: 1.15,
              ).copyWith(color: context.inkColor),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Tap how strong it is. The time is saved for you.',
            style: careBody(context),
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final severity in FlushSeverity.values)
                FilledButton.tonal(
                  key: ValueKey('flush-${severity.name}'),
                  onPressed: () => _add(context, ref, severity),
                  child: Text(severity.label),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'Today: ${counts.last}. Last $_days days: $total'
            '${strong > 0 ? ', $strong strong' : ''}.',
            style: careBody(context),
          ),
          if (total > 0) ...[
            const SizedBox(height: AppSpacing.md),
            Semantics(
              image: true,
              label:
                  'Hot flushes a day, last $_days days, oldest first: '
                  '${counts.join(', ')}',
              excludeSemantics: true,
              child: _FlushBars(counts: counts),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _add(
    BuildContext context,
    WidgetRef ref,
    FlushSeverity severity,
  ) async {
    final notifier = ref.read(hotFlushesProvider.notifier);
    HotFlush? added;
    final ok = await trySave(
      context,
      () async => added = await notifier.add(severity),
    );
    if (!ok || !context.mounted) return;
    Haptics.tap();
    showAppToast(
      context,
      message: '${severity.label} hot flush saved',
      kind: ToastKind.info,
      action: SnackBarAction(
        label: 'Undo',
        onPressed: () => notifier.remove(added!.id),
      ),
    );
  }
}

class _FlushBars extends StatelessWidget {
  const _FlushBars({required this.counts});

  final List<int> counts;

  @override
  Widget build(BuildContext context) {
    final most = counts.reduce((a, b) => a > b ? a : b);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Most in a day: $most', style: careBody(context, size: 12)),
        const SizedBox(height: AppSpacing.xs),
        SizedBox(
          height: 64,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final count in counts)
                Expanded(
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    height: count == 0 ? 2 : 8 + 56 * count / most,
                    decoration: BoxDecoration(
                      color: count == 0
                          ? context.lineColor
                          : context.accent.fill,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(4),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                '${counts.length} days ago',
                style: careBody(context, size: 12),
              ),
            ),
            Flexible(child: Text('Today', style: careBody(context, size: 12))),
          ],
        ),
      ],
    );
  }
}
