import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../tracking/application/custom_tags_controller.dart';
import '../../tracking/application/cycle_tracker_controller.dart';
import '../../tracking/application/log_preferences_controller.dart';
import '../../tracking/domain/cycle_models.dart';
import '../../tracking/domain/logging_catalog_groups.dart';
import '../../tracking/presentation/open_log.dart';
import '../domain/journal_query.dart';
import '../domain/record_symbols.dart';
import 'symbol_fact.dart';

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
    // Notes and the person's own tags are a private section, as are tests
    // and intimacy: while private sections are hidden none of them is shown
    // or searched here.
    final hidePrivate = ref.watch(logPrivacyProvider);
    final filter = hidePrivate
        ? _filter.copyWith(includePrivate: false)
        : _filter;
    // Nothing to search, so nothing to search with.
    final empty = switch (tracker.valueOrNull) {
      final data? => data.logs.isEmpty && data.periods.isEmpty,
      null => false,
    };
    return GlassPageScaffold(
      title: 'Journal',
      children: [
        if (!empty) ...[
          _SearchField(
            controller: _search,
            onChanged: (text) => _set(_filter.copyWith(text: text)),
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              ItemPill(
                label: 'Notes',
                symbol: 'journal',
                tone: AppTone.neutral,
                selected: _filter.hasNotes,
                onTap: () =>
                    _set(_filter.copyWith(hasNotes: !_filter.hasNotes)),
              ),
              ItemPill(
                label: 'Period days',
                symbol: 'period',
                tone: AppTone.rose,
                selected: _filter.periodDays,
                onTap: () =>
                    _set(_filter.copyWith(periodDays: !_filter.periodDays)),
              ),
              ItemPill(
                label: 'Symptoms',
                symbol: 'symptoms',
                tone: AppTone.violet,
                selected: _filter.withSymptoms,
                onTap: () =>
                    _set(_filter.copyWith(withSymptoms: !_filter.withSymptoms)),
              ),
              if (!hidePrivate)
                ItemPill(
                  label: 'Private details',
                  symbol: 'privacy_lock',
                  tone: AppTone.magenta,
                  selected: _filter.includePrivate,
                  onTap: () => _set(
                    _filter.copyWith(includePrivate: !_filter.includePrivate),
                  ),
                ),
            ],
          ),
        ],
        const SectionGap(),
        // One child for each month, so years of days are built as they are
        // reached.
        ...tracker.when(
          loading: () => const [SkeletonListRows()],
          error: (_, __) => [
            ErrorRetryView(
              noteTitle: 'Could not open your journal',
              noteMessage: 'Your records are unchanged. Try again.',
              retryLabel: 'Try again',
              onRetry: () => ref.invalidate(cycleTrackerControllerProvider),
            ),
          ],
          data: (data) {
            final index = JournalIndex.build(
              logs: hidePrivate
                  ? [
                      for (final log in data.logs)
                        visibleLog(log, hidePrivate: true).copyWith(notes: ''),
                    ]
                  : data.logs,
              periods: hidePrivate
                  ? [for (final p in data.periods) p.copyWith(notes: '')]
                  : data.periods,
              customTags: tags,
            );
            if (index.entries.isEmpty) {
              return [
                EmptyStateView(
                  artwork: const AppSymbol('journal', size: 112),
                  title: 'Nothing here yet',
                  message:
                      'Days you log appear here as a timeline you can '
                      'search later.',
                  actionLabel: 'Log today',
                  actionIcon: AppIcons.plus,
                  onAction: () => openLog(context, ref),
                ),
              ];
            }
            final months = groupJournalByMonth(index.query(filter));
            if (months.isEmpty) {
              return [
                EmptyStateView(
                  icon: AppIcons.search,
                  title: 'No matching days',
                  message: 'Try fewer words or clear a filter.',
                  actionLabel: 'Clear search',
                  onAction: () {
                    _search.clear();
                    _set(JournalFilter(includePrivate: _filter.includePrivate));
                  },
                ),
              ];
            }
            final total = months.fold<int>(0, (n, m) => n + m.matches.length);
            return [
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
              for (final month in months)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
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
                            onTap: () =>
                                openLog(context, ref, day: match.entry.date),
                          ),
                      ],
                    ),
                  ],
                ),
            ];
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
    final chips = <(String?, String)>[
      if (entry.isPeriodStart) ('period', 'Period started'),
      if (flow != null && flow != FlowIntensity.none)
        (flowSymbol(flow), '${flow.label} flow'),
      for (final mood in entry.moods.take(2)) (moodSymbol(mood), mood),
      for (final symptom in entry.symptoms.take(3))
        (symptomSymbol(symptom), symptom),
      for (final tag in entry.customTags.take(2)) (null, tag),
    ];
    final note = (log?.notes.trim().isNotEmpty ?? false)
        ? log!.notes.trim()
        : (entry.isPeriodStart ? entry.period?.notes.trim() ?? '' : '');
    final day = entry.date;
    final large = MediaQuery.textScalerOf(context).scale(10) > 13;
    final weekday = Text(
      DateFormat.E().format(day).toUpperCase(),
      style: AppTextStyles.body(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.6,
      ).copyWith(color: context.mutedColor),
    );
    final number = Text(
      '${day.day}',
      style: AppTextStyles.heading(fontSize: 24).copyWith(
        color: entry.isPeriodDay ? AppColors.period : context.inkColor,
      ),
    );
    return Pressable(
      onTap: onTap,
      semanticLabel:
          '${DateFormat.yMMMMEEEEd().format(day)}. ${chips.map((c) => c.$2).join(', ')}. $note',
      semanticHint: 'Opens this day in the log',
      excludeChildSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.md,
        ),
        child: Row(
          children: [
            if (!large) ...[
              SizedBox(width: 44, child: Column(children: [weekday, number])),
              const SizedBox(width: AppSpacing.md),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Large text needs the width, so the date goes on top.
                  if (large)
                    Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          number,
                          const SizedBox(width: AppSpacing.sm),
                          weekday,
                        ],
                      ),
                    ),
                  if (chips.isNotEmpty)
                    Wrap(
                      spacing: AppSpacing.md,
                      runSpacing: AppSpacing.sm,
                      children: [
                        for (final (symbol, label) in chips)
                          SymbolFact(symbol: symbol, label: label),
                      ],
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
            Icon(AppIcons.forward, size: 16, color: context.mutedColor),
          ],
        ),
      ),
    );
  }
}
