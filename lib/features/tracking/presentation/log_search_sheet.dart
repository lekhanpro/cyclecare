import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../health/application/urgent_advice_provider.dart';
import '../../health/presentation/urgent_advice_card.dart';
import '../application/custom_tags_controller.dart';
import '../application/cycle_tracker_controller.dart';
import '../application/log_autosave_controller.dart';
import '../application/log_preferences_controller.dart';
import '../domain/cycle_models.dart';
import '../domain/log_edit.dart';
import '../domain/logging_catalog.dart';
import '../domain/logging_catalog_groups.dart';
import 'log_fields.dart';
import 'log_tiles.dart';

/// Finds anything the Log can record. Options are recorded right here; the
/// id of a field is returned when a whole field was chosen instead.
Future<String?> showLogSearchSheet(BuildContext context, DateTime day) =>
    showAppSheet<String>(
      context: context,
      title: 'Find something to log',
      child: LogSearchPanel(day: day),
    );

class LogSearchPanel extends ConsumerStatefulWidget {
  const LogSearchPanel({super.key, required this.day});
  final DateTime day;

  @override
  ConsumerState<LogSearchPanel> createState() => _LogSearchPanelState();
}

class _LogSearchPanelState extends ConsumerState<LogSearchPanel> {
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _record(List<LogEdit> edits) {
    final issue = ref
        .read(logAutosaveProvider.notifier)
        .edit(widget.day, edits);
    if (issue != null) showLogIssue(context, issue);
  }

  Future<void> _addTag(String tag) async {
    final result = await ref.read(customTagsProvider.notifier).add(tag);
    if (!mounted) return;
    if (result == CustomTagAddResult.added ||
        result == CustomTagAddResult.existing) {
      _record([
        LogEdit.toggle(LoggingCatalog.field('customTags')!, tag, on: true),
      ]);
      setState(_query.clear);
    } else {
      showAppToast(
        context,
        message: result == CustomTagAddResult.limitReached
            ? 'Your tag list is full. Remove one first.'
            : 'Could not add that tag.',
        kind: ToastKind.warning,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final tracker = ref.watch(cycleTrackerControllerProvider).valueOrNull;
    final log = ref
        .watch(logAutosaveProvider)
        .view(widget.day, tracker?.logFor(widget.day));
    final hidden = ref.watch(logPrivacyProvider)
        ? privateLogGroups
        : const <String>{};
    final favourites = [
      for (final pick in ref.watch(logFavouritesProvider))
        if (!hidden.contains(logGroupOf(pick.field.id)?.id)) pick,
    ];
    final text = _query.text.trim();
    final hits = searchLogCatalogue(text, withoutGroups: hidden);
    final tags = hidden.contains('personal')
        ? const <String>[]
        : [
            for (final tag in ref.watch(customTagsProvider))
              if (text.isNotEmpty &&
                  tag.toLowerCase().contains(text.toLowerCase()))
                tag,
          ];
    final tagField = LoggingCatalog.field('customTags')!;
    final known =
        tags.any((tag) => tag.toLowerCase() == text.toLowerCase()) ||
        hits.any(
          (hit) => hit.option?.label.toLowerCase() == text.toLowerCase(),
        );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          label: 'Search',
          child: TextField(
            key: const ValueKey('log-search-field'),
            controller: _query,
            autofocus: true,
            textInputAction: TextInputAction.search,
            decoration: const InputDecoration(
              hintText: 'Headache, water, test…',
              prefixIcon: Icon(AppIcons.search, size: 18),
            ),
            onChanged: (_) => setState(() {}),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        // What was just recorded here may need help now, before the sheet is
        // closed and the log shows it beside the answer.
        if (shownUrgentAdvice(ref, log) != null) ...[
          UrgentAdviceSlot(log: log),
          const SizedBox(height: AppSpacing.md),
        ],
        if (text.isEmpty && favourites.isEmpty)
          Text(
            'Search symptoms, moods, tests and everything else. Star the ones '
            'you use to keep them at the top of your log.',
            style: logNoteStyle(context),
          ),
        if (text.isEmpty)
          for (final pick in favourites) _optionRow(pick, log)
        else ...[
          for (final hit in hits)
            if (hit.pick case final pick?)
              _optionRow(pick, log)
            else
              ListRow(
                key: ValueKey('log-hit-${hit.field.id}'),
                leading: switch (logFieldSymbol(hit.field)) {
                  final symbol? => AppSymbol(symbol, size: 38),
                  null => null,
                },
                icon: AppIcons.named(hit.field.icon),
                iconTileSize: 38,
                verticalPadding: AppSpacing.sm,
                title: logFieldLabel(hit.field),
                subtitle: 'In ${logGroupTitle(hit.group)}',
                onTap: () => Navigator.of(context).pop(hit.field.id),
              ),
          for (final tag in tags)
            _Result(
              title: tag,
              subtitle: 'Your tag',
              icon: AppIcons.tag,
              on: log.symptoms.contains(tag),
              onTap: () => _record([
                LogEdit.toggle(tagField, tag, on: !log.symptoms.contains(tag)),
              ]),
            ),
          if (!known && text.length > 1 && !hidden.contains('personal'))
            ListRow(
              key: const ValueKey('log-add-tag'),
              icon: AppIcons.plus,
              iconTileSize: 38,
              verticalPadding: AppSpacing.sm,
              title: 'Add “$text” as your own tag',
              showDivider: false,
              onTap: () => _addTag(text),
            ),
        ],
      ],
    );
  }

  /// The section, and the question where the section asks more than one.
  static String _where(LogPick pick) {
    final group = logGroupOf(pick.field.id)!;
    final section = logGroupTitle(group);
    return group.fields.length == 1 || group.id == 'symptoms'
        ? section
        : '$section, ${logFieldLabel(pick.field).toLowerCase()}';
  }

  Widget _optionRow(LogPick pick, DailyLog log) {
    final favourite = ref.watch(logFavouritesProvider).contains(pick);
    final on = logOptionSelected(pick.field, pick.option, log);
    return _Result(
      key: ValueKey('log-hit-${pick.id}'),
      title: pick.option.label,
      subtitle: _where(pick),
      symbol: logOptionSymbol(pick.field, pick.option),
      icon: AppIcons.tag,
      on: on,
      // A list of ticks: on or off, and nothing in between.
      onTap: () => _record(
        pick.field.kind == LogFieldKind.multi
            ? logSwitchEdits(pick, on: !on)
            : [logOptionEdit(pick.field, pick.option, log)],
      ),
      favourite: favourite,
      onFavourite: () => ref.read(logFavouritesProvider.notifier).toggle(pick),
    );
  }
}

class _Result extends StatelessWidget {
  const _Result({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    this.symbol,
    required this.on,
    required this.onTap,
    this.favourite = false,
    this.onFavourite,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final String? symbol;
  final bool on;
  final VoidCallback onTap;
  final bool favourite;
  final VoidCallback? onFavourite;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: MergeSemantics(
          child: Semantics(
            selected: on,
            child: ListRow(
              leading: symbol == null ? null : AppSymbol(symbol!, size: 38),
              icon: icon,
              iconTileSize: 38,
              verticalPadding: AppSpacing.sm,
              title: title,
              subtitle: subtitle,
              onTap: onTap,
              trailing: on
                  ? Icon(AppIcons.success, size: 20, color: context.accent.text)
                  : Icon(AppIcons.circle, size: 20, color: context.subtleColor),
            ),
          ),
        ),
      ),
      if (onFavourite != null)
        IconButton(
          tooltip: favourite
              ? 'Remove $title from the top'
              : 'Keep $title at the top',
          onPressed: onFavourite,
          icon: Icon(
            AppIcons.star,
            size: 20,
            color: favourite ? context.accent.text : context.subtleColor,
          ),
          isSelected: favourite,
        ),
    ],
  );
}
