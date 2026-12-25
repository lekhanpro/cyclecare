import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../domain/relief_evidence.dart';
import '../../pregnancy/application/pregnancy_controller.dart';
import '../../tracking/application/cycle_tracker_controller.dart';
import '../../tracking/domain/cycle_models.dart';
import '../application/health_controller.dart';
import '../domain/pain_history.dart';
import '../domain/urgent_advice.dart';
import 'health_widgets.dart';
import 'pain_sheet.dart';
import 'urgent_advice_card.dart';

/// Every day with pain recorded, wherever it was recorded.
class PainTab extends ConsumerStatefulWidget {
  const PainTab({super.key});

  @override
  ConsumerState<PainTab> createState() => _PainTabState();
}

class _PainTabState extends ConsumerState<PainTab> {
  static const _pageSize = 30;
  int _shown = _pageSize;

  /// Set when the entry just saved needs more than "saved".
  UrgentAdvice? _advice;

  Future<void> _log() async {
    final entry = await showPainSheet(context);
    if (entry == null || !mounted) return;
    showAppToast(context, message: 'Pain entry saved');
    // The same rules as the daily log, so pregnancy lowers the threshold.
    final pregnant =
        ref.read(pregnancyProvider).valueOrNull?.isActive ?? false;
    setState(
      () => _advice = urgentAdviceFor(
        DailyLog(date: entry.date, painLevel: entry.severity),
        pregnant: pregnant,
      ),
    );
  }

  Future<void> _delete(PainEntry entry) async {
    final confirmed = await confirmAction(
      context,
      title: 'Delete this diary entry?',
      message:
          'The entry for ${DateFormat.yMMMMd().format(entry.date)} will be '
          'removed. The daily log for that day stays.',
    );
    if (!confirmed || !mounted) return;
    try {
      await ref.read(painEntriesProvider.notifier).remove(entry.id);
      if (mounted) {
        showAppToast(context, message: 'Entry deleted', kind: ToastKind.info);
      }
    } catch (_) {
      if (mounted) {
        showAppToast(
          context,
          message: 'Could not delete the entry. It is still in your diary.',
          kind: ToastKind.error,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final history = ref.watch(painHistoryProvider);
    final periods =
        ref.watch(cycleTrackerControllerProvider).valueOrNull?.periods ??
        const [];
    // "No pain" days count in the summary but would bury the days that hurt.
    final painful = history.where((day) => day.level != 0).toList();
    final relief = summariseRelief(ref.watch(painEntriesProvider));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_advice != null) ...[
          UrgentAdviceCard(
            advice: _advice!,
            onDismiss: () => setState(() => _advice = null),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        if (history.isEmpty)
          EmptyState(
            icon: AppIcons.pain,
            title: 'No pain recorded',
            message:
                'Log it while you remember. Pain from your daily log shows '
                'here too.',
            actionLabel: 'Log pain',
            onAction: _log,
          )
        else ...[
          _Summary(
            summary: PainSummary(history),
            byDay: painByCycleDay(history, periods, lastDay: 35),
          ),
          const SizedBox(height: AppSpacing.lg),
          PrimaryButton(
            label: 'Log pain',
            icon: AppIcons.plus,
            onPressed: _log,
          ),
        ],
        const SectionGap(),
        const SectionHeader(title: 'What helped'),
        _Relief(summaries: relief),
        if (painful.isNotEmpty) ...[
          const SectionGap(),
          const SectionHeader(
            title: 'By day',
            subtitle: 'Days with pain, newest first',
          ),
          for (final day in painful.take(_shown))
            _PainDayCard(day: day, onDelete: _delete),
          if (painful.length > _shown)
            PrimaryButton(
              label: 'Show earlier days',
              outlined: true,
              onPressed: () => setState(() => _shown += _pageSize),
            ),
        ],
      ],
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.summary, required this.byDay});
  final PainSummary summary;
  final List<PainByCycleDay> byDay;

  @override
  Widget build(BuildContext context) {
    final average = summary.average;
    final lines = [
      if (average != null)
        'Pain on ${summary.painDays} of ${summary.assessedDays} days with a '
            'level. Average ${average.toStringAsFixed(1)} of 10, highest '
            '${summary.worst}.'
      else if (summary.assessedDays > 0)
        'No pain on ${summary.assessedDays} days with a level.',
      if (summary.interferenceAssessed > 0)
        'It affected activities on ${summary.interfered} of '
            '${summary.interferenceAssessed} days you answered.',
      if (summary.missedDays > 0)
        'Missed work or school on ${summary.missedDays} '
            '${summary.missedDays == 1 ? 'day' : 'days'}.',
      if (summary.topLocation != null)
        'Most often: ${summary.topLocation!.toLowerCase()}.',
    ];
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final line in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: Text(line, style: healthBody(context)),
            ),
          if (byDay.length >= 3) ...[
            const SizedBox(height: AppSpacing.md),
            PainByCycleDayChart(days: byDay),
          ],
        ],
      ),
    );
  }
}

/// Average level for each cycle day. Days without a record stay empty rather
/// than drawn as zero.
class PainByCycleDayChart extends StatelessWidget {
  const PainByCycleDayChart({super.key, required this.days});
  final List<PainByCycleDay> days;

  @override
  Widget build(BuildContext context) {
    final last = days.last.cycleDay < 28 ? 28 : days.last.cycleDay;
    final worst = days.reduce((a, b) => a.average >= b.average ? a : b);
    final byDay = {for (final d in days) d.cycleDay: d};
    return Semantics(
      container: true,
      excludeSemantics: true,
      label:
          'Average pain by cycle day, ${days.length} days with records. '
          'Highest on day ${worst.cycleDay}, '
          '${worst.average.toStringAsFixed(1)} of 10.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Average pain by cycle day', style: healthNote(context)),
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            height: 88,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var day = 1; day <= last; day++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 1),
                      child: Container(
                        // A recorded "no pain" keeps a visible base line.
                        height: byDay[day] == null
                            ? 0
                            : 3 + 85 * byDay[day]!.average / 10,
                        decoration: BoxDecoration(
                          color: context.accent.fill,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(3),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Divider(height: 1, color: context.lineColor),
          const SizedBox(height: AppSpacing.xs),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(child: Text('Day 1', style: healthNote(context))),
              Flexible(child: Text('Day $last', style: healthNote(context))),
            ],
          ),
        ],
      ),
    );
  }
}

class _Relief extends StatelessWidget {
  const _Relief({required this.summaries});
  final List<ReliefSummary> summaries;

  @override
  Widget build(BuildContext context) {
    if (summaries.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'When you log pain, choose what you tried and rate it again '
            'later. Your counts appear here.',
            style: healthBody(context, muted: true),
          ),
          const SizedBox(height: AppSpacing.md),
          for (final item in reliefEvidence)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: Text(item, style: healthBody(context)),
            ),
          Text(
            'Based on: ${reliefEvidenceSources.map((s) => s.publisher).toSet().join(', ')}.',
            style: healthNote(context),
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final summary in summaries)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Text(
              '${summary.sentence}.'
              '${summary.unrated > 0 && summary.rated > 0 ? ' ${summary.unrated} not rated.' : ''}',
              style: healthBody(context),
            ),
          ),
        Text(
          'Pain also eases on its own, so this shows what happened, not what '
          'caused it.',
          style: healthNote(context),
        ),
      ],
    );
  }
}

class _PainDayCard extends StatelessWidget {
  const _PainDayCard({required this.day, required this.onDelete});
  final PainDay day;
  final ValueChanged<PainEntry> onDelete;

  @override
  Widget build(BuildContext context) {
    final level = day.level;
    final details = [
      if (day.locations.isNotEmpty) day.locations.join(', '),
      if (day.interference != null) day.interference!,
      ...day.contexts,
      for (final entry in day.entries)
        if (entry.notes.isNotEmpty) entry.notes,
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: AppCard(
        padding: AppInsets.compactCard,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MergeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    DateFormat('EEEE d MMMM').format(day.date),
                    style: healthBody(
                      context,
                    ).copyWith(fontWeight: FontWeight.w700),
                  ),
                  Text(
                    '${level == null ? 'No level' : '$level of 10'} · '
                    '${day.sourceLabel}',
                    style: healthNote(context),
                  ),
                  for (final line in details)
                    Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.xs),
                      child: Text(line, style: healthBody(context)),
                    ),
                ],
              ),
            ),
            for (final entry in day.entries)
              Wrap(
                spacing: AppSpacing.sm,
                children: [
                  if (entry.relief.isNotEmpty)
                    TextButton.icon(
                      onPressed: () => showReliefRatingSheet(context, entry),
                      icon: const Icon(AppIcons.wellbeing, size: 18),
                      label: Text(
                        entry.relief.any((use) => use.after == null)
                            ? 'Rate what you tried'
                            : 'What helped',
                      ),
                    ),
                  TextButton.icon(
                    onPressed: () => onDelete(entry),
                    icon: const Icon(AppIcons.trash, size: 18),
                    label: Text('Delete ${entry.severity}/10 entry'),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
