import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../tracking/application/custom_tags_controller.dart';
import '../../tracking/application/cycle_tracker_controller.dart';
import '../../tracking/domain/cycle_models.dart';
import '../domain/journal_query.dart';

/// Journal: every logged day and period start as a searchable timeline.
///
/// Search runs on the device over notes, symptoms, tags, moods and medicine.
/// Private observations (intimacy, tests) are only searched when the person
/// turns that on for this search; the switch is never remembered.
class JournalScreen extends ConsumerStatefulWidget {
  const JournalScreen({super.key});

  @override
  ConsumerState<JournalScreen> createState() => _JournalScreenState();
}

class _JournalScreenState extends ConsumerState<JournalScreen> {
  final _search = TextEditingController();
  JournalFilter _filter = const JournalFilter();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _set(JournalFilter filter) => setState(() => _filter = filter);

  @override
  Widget build(BuildContext context) {
    final tracker = ref.watch(cycleTrackerControllerProvider);
    final tags = ref.watch(customTagsProvider);
    return GlassPageScaffold(
      title: 'Journal',
      children: [
        Text(
          'Your days, in your words.',
          style: AppTextStyles.heading(fontSize: 30),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Search notes, symptoms, moods and tags. Everything stays on this phone.',
          style: AppTextStyles.body(
            fontSize: 15,
            height: 1.45,
          ).copyWith(color: context.mutedColor),
        ),
        const SizedBox(height: AppSpacing.lg),
        _SearchField(
          controller: _search,
          onChanged: (text) => _set(_filter.copyWith(text: text)),
        ),
        const SizedBox(height: AppSpacing.md),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            SelectableChip(
              label: 'Notes',
              icon: AppIcons.notes,
              selected: _filter.hasNotes,
              onSelected: (v) => _set(_filter.copyWith(hasNotes: v)),
            ),
            SelectableChip(
              label: 'Period days',
              icon: AppIcons.period,
              selected: _filter.periodDays,
              onSelected: (v) => _set(_filter.copyWith(periodDays: v)),
            ),
            SelectableChip(
              label: 'Symptoms',
              icon: AppIcons.symptoms,
              selected: _filter.withSymptoms,
              onSelected: (v) => _set(_filter.copyWith(withSymptoms: v)),
            ),
            SelectableChip(
              label: 'Private details',
              icon: AppIcons.privacy,
              selected: _filter.includePrivate,
              onSelected: (v) => _set(_filter.copyWith(includePrivate: v)),
            ),
          ],
        ),
        const SectionGap(),
        tracker.when(
          loading: () => const SkeletonListRows(),
          error: (_, __) => ErrorRetryView(
            noteTitle: 'Could not open your journal',
            noteMessage: 'Your records are unchanged. Try again.',
            retryLabel: 'Try again',
            onRetry: () => ref.invalidate(cycleTrackerControllerProvider),
          ),
          data: (data) {
            final index = JournalIndex.build(
              logs: data.logs,
              periods: data.periods,
              customTags: tags,
            );
            if (index.entries.isEmpty) {
              return EmptyStateView(
                icon: AppIcons.journal,
                title: 'Nothing here yet',
                message:
                    'Days you log appear here as a timeline you can '
                    'search later.',
                actionLabel: 'Log today',
                actionIcon: AppIcons.plus,
                onAction: () => context.go(AppRoutes.log),
              );
            }
            final months = groupJournalByMonth(index.query(_filter));
            if (months.isEmpty) {
              return EmptyStateView(
                icon: AppIcons.search,
                title: 'No matching days',
                message: 'Try fewer words or clear a filter.',
                actionLabel: 'Clear search',
                onAction: () {
                  _search.clear();
                  _set(JournalFilter(includePrivate: _filter.includePrivate));
                },
              );
            }
            final total = months.fold<int>(0, (n, m) => n + m.matches.length);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  liveRegion: true,
                  child: Text(
                    _filter.isEmpty
                        ? '$total ${total == 1 ? 'day' : 'days'} recorded'
                        : '$total ${total == 1 ? 'match' : 'matches'}',
                    style: AppTextStyles.body(
                      fontSize: 13,
                    ).copyWith(color: context.mutedColor),
                  ),
                ),
                for (final month in months) ...[
                  ListSectionLabel(
                    label: DateFormat.yMMMM().format(month.month),
                  ),
                  GlassGroup(
                    dividerInset: AppSpacing.lg,
                    padding: EdgeInsets.zero,
                    children: [
                      for (final match in month.matches)
                        _EntryRow(
                          match: match,
                          onTap: () {
                            ref
                                .read(cycleTrackerControllerProvider.notifier)
                                .selectDate(match.entry.date);
                            context.go(AppRoutes.log);
                          },
                        ),
                    ],
                  ),
                ],
              ],
            );
          },
        ),
      ],
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.controller, required this.onChanged});
  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return GlassPanel(
      borderRadius: BorderRadius.circular(AppRadii.pill),
      padding: EdgeInsets.zero,
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: 'Search your journal',
          prefixIcon: const Icon(AppIcons.search, size: 20),
          suffixIcon: ValueListenableBuilder(
            valueListenable: controller,
            builder: (context, value, _) => value.text.isEmpty
                ? const SizedBox.shrink()
                : IconButton(
                    tooltip: 'Clear search',
                    icon: const Icon(AppIcons.close, size: 18),
                    onPressed: () {
                      controller.clear();
                      onChanged('');
                    },
                  ),
          ),
          filled: false,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md + 2,
          ),
        ),
      ),
    );
  }
}

class _EntryRow extends StatelessWidget {
  const _EntryRow({required this.match, required this.onTap});
  final JournalMatch match;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final entry = match.entry;
    final log = entry.log;
    final flow = log?.flow;
    final chips = <String>[
      if (entry.isPeriodStart) 'Period started',
      if (flow != null && flow != FlowIntensity.none) '${flow.label} flow',
      ...entry.moods.take(2),
      ...entry.symptoms.take(3),
      ...entry.customTags.take(2),
    ];
    final note = (log?.notes.trim().isNotEmpty ?? false)
        ? log!.notes.trim()
        : (entry.isPeriodStart ? entry.period?.notes.trim() ?? '' : '');
    final day = entry.date;
    return Pressable(
      onTap: onTap,
      semanticLabel:
          '${DateFormat.yMMMMEEEEd().format(day)}. ${chips.join(', ')}. $note',
      semanticHint: 'Opens this day in the log',
      excludeChildSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 44,
              child: Column(
                children: [
                  Text(
                    DateFormat.E().format(day).toUpperCase(),
                    style: AppTextStyles.body(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.6,
                    ).copyWith(color: context.mutedColor),
                  ),
                  Text(
                    '${day.day}',
                    style: AppTextStyles.heading(fontSize: 24).copyWith(
                      color: entry.isPeriodDay
                          ? AppColors.period
                          : context.inkColor,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (chips.isNotEmpty)
                    Text(
                      chips.join('  ·  '),
                      style: AppTextStyles.body(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ).copyWith(color: context.inkColor),
                    ),
                  if (note.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.xxs),
                    Text(
                      note,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.body(
                        fontSize: 14,
                        height: 1.45,
                      ).copyWith(color: context.mutedColor),
                    ),
                  ],
                  if (chips.isEmpty && note.isEmpty)
                    Text(
                      'Logged',
                      style: AppTextStyles.body(
                        fontSize: 14,
                      ).copyWith(color: context.mutedColor),
                    ),
                  if (match.matchedFields.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Found in ${match.matchedFields.map((f) => f.label.toLowerCase()).join(', ')}',
                      style: AppTextStyles.body(
                        fontSize: 12,
                      ).copyWith(color: context.accent.text),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Icon(AppIcons.forward, size: 18, color: context.subtleColor),
          ],
        ),
      ),
    );
  }
}
