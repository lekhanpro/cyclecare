import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/today_provider.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../health/presentation/urgent_advice_card.dart';
import '../../pregnancy/application/pregnancy_controller.dart';
import '../../tracking/application/log_autosave_controller.dart';
import '../../tracking/application/log_preferences_controller.dart';
import '../../tracking/domain/daily_log_validator.dart';
import '../../tracking/domain/log_symbols.g.dart';
import '../../tracking/domain/period_editing.dart';
import '../../tracking/presentation/log_fields.dart';
import '../../tracking/presentation/log_tiles.dart';
import '../../tracking/presentation/period_start_prompt.dart';
import '../application/quick_words_saver.dart';
import '../domain/quick_words_parser.dart';

/// "Tell CycleCare": a box for a sentence, and what it understood as pills,
/// each one removable, then one Save with undo. Drop it on any page.
class QuickWordsCard extends ConsumerStatefulWidget {
  const QuickWordsCard({
    super.key,
    this.autofocus = false,
    this.showTitle = true,
    this.day,
  });

  final bool autofocus;

  /// Off on a page whose title already says it.
  final bool showTitle;

  /// The day to record for unless the words name one. Null is today.
  final DateTime? day;

  @override
  ConsumerState<QuickWordsCard> createState() => _QuickWordsCardState();
}

class _QuickWordsCardState extends ConsumerState<QuickWordsCard> {
  final _text = TextEditingController();
  final _focus = FocusNode();

  /// Entries the person took out, by [QuickEntry.id].
  final _removed = <String>{};
  bool _keepNote = false;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _text.addListener(_changed);
  }

  @override
  void dispose() {
    _text.removeListener(_changed);
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _changed() => setState(() => _error = null);

  QuickWordsResult _parse(DateTime today) => parseQuickWords(
    _text.text,
    today: today,
    // A link could name a day that has not come.
    from: (widget.day?.isAfter(today) ?? false) ? null : widget.day,
    hidePrivate: ref.watch(logPrivacyProvider),
    pregnant: ref.watch(pregnancyProvider).valueOrNull?.isActive ?? false,
  );

  QuickWordsResult _kept(QuickWordsResult result) => QuickWordsResult(
    day: result.day,
    dayWords: result.dayWords,
    dayProblem: result.dayProblem,
    entries: [
      for (final entry in result.entries)
        if (!_removed.contains(entry.id)) entry,
    ],
  );

  String? _note(QuickWordsResult result) =>
      _keepNote && result.unknown.isNotEmpty
      ? result.unknown.map((u) => u.words).join(', ')
      : null;

  Future<void> _save(QuickWordsResult result) async {
    final kept = _kept(result);
    final note = _note(result);
    setState(() {
      _saving = true;
      _error = null;
    });
    final saver = ref.read(quickWordsSaverProvider);
    final questions = ref.read(logAutosaveProvider.notifier);
    try {
      final saved = await saver.save(kept, note: note);
      if (!mounted) return;
      _text.clear();
      setState(() {
        _removed.clear();
        _keepNote = false;
        _saving = false;
      });
      final where = _dayName(saved.day, ref.read(todayProvider)).toLowerCase();
      showUndoToast(
        context,
        message:
            '${saved.count} ${saved.count == 1 ? 'entry' : 'entries'} saved '
            'for $where'
            '${saved.periodChange == null ? '' : '. Period updated'}',
        onUndo: () => saver.undo(saved),
      );
      // Asked as after a tap on the flow. Put away, it waits in the log.
      if (saved.offer?.kind == PeriodOfferKind.start) {
        final answer = await askPeriodStart(context, ref, saved.day);
        if (answer != null) questions.settleOffer(saved.day);
      }
    } on InvalidDailyLogException catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error =
            'Nothing was saved. ${e.issues.map((i) => i.message).join('. ')}.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Nothing was saved. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final result = _parse(ref.watch(todayProvider));
    final kept = _kept(result);
    final typed = _text.text.trim().isNotEmpty;
    final muted = logNoteStyle(context);
    final count = kept.entries.length + (_note(result) == null ? 0 : 1);

    return Semantics(
      // Each part is a stop of its own. Otherwise the texts and the box melt
      // into the card, which turns into something else with every word, and a
      // browser takes the keyboard away from a box that moves house.
      explicitChildNodes: true,
      child: AppCard(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.showTitle)
              Semantics(
                header: true,
                child: Text('Tell CycleCare', style: logTitleStyle(context)),
              ),
            Text(
              'Type or dictate how the day was. It is read on this phone.',
              style: muted,
            ),
            const SizedBox(height: AppSpacing.md),
            MergeSemantics(
              child: Semantics(
                label: 'How the day was, in your words',
                child: TextField(
                  key: const ValueKey('quick-words-field'),
                  controller: _text,
                  focusNode: _focus,
                  autofocus: widget.autofocus,
                  minLines: 2,
                  maxLines: 6,
                  maxLength: 2000,
                  textCapitalization: TextCapitalization.sentences,
                  keyboardType: TextInputType.multiline,
                  decoration: const InputDecoration(
                    hintText: 'Bad cramps, heavy flow, slept 6 hours',
                    counterText: '',
                  ),
                ),
              ),
            ),
            if (typed) ...[
              const SizedBox(height: AppSpacing.md),
              if (result.urgent != null) ...[
                UrgentAdviceCard(advice: result.urgent!),
                const SizedBox(height: AppSpacing.md),
              ],
              _DayLine(result: result),
              const SizedBox(height: AppSpacing.sm),
              if (result.entries.isNotEmpty) ...[
                Wrap(
                  spacing: 8,
                  runSpacing: 1,
                  children: [
                    for (final entry in result.entries)
                      _EntryPill(
                        key: ValueKey('quick-entry-${entry.id}'),
                        entry: entry,
                        kept: !_removed.contains(entry.id),
                        onTap: () => setState(() {
                          if (!_removed.remove(entry.id))
                            _removed.add(entry.id);
                        }),
                      ),
                  ],
                ),
                for (final line in _readAs(result))
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.xs),
                    child: Text(line, style: muted),
                  ),
              ],
              if (result.leftOut.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.sm),
                  child: Text(
                    'Not recorded, you said no: ${result.leftOut.join(', ')}.',
                    style: muted,
                  ),
                ),
              if (result.hiddenPrivate > 0)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.sm),
                  child: Text(
                    'Private sections are hidden, so ${result.hiddenPrivate} '
                    'left out.',
                    style: muted,
                  ),
                ),
              if (result.unknown.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.md),
                _NotUnderstood(
                  result: result,
                  keepNote: _keepNote,
                  onKeepNote: () => setState(() => _keepNote = !_keepNote),
                ),
              ],
              if (result.isEmpty) Text('Nothing to record yet.', style: muted),
              if (_error != null) ...[
                const SizedBox(height: AppSpacing.md),
                InfoBanner(
                  icon: AppIcons.error,
                  tone: AppColors.error,
                  message: _error!,
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              GlassButton(
                key: const ValueKey('quick-words-save'),
                label: count == 0
                    ? 'Save'
                    : 'Save $count ${count == 1 ? 'entry' : 'entries'}',
                icon: AppIcons.check,
                expand: true,
                state: _saving
                    ? GlassButtonState.loading
                    : GlassButtonState.idle,
                onPressed: count > 0 && result.dayProblem == null && !_saving
                    ? () => _save(result)
                    : null,
              ),
            ],
          ],
        ),
      ),
    );
  }

  List<String> _readAs(QuickWordsResult result) => [
    for (final entry in result.entries)
      if (entry.corrected)
        'Read "${entry.words}" as ${entry.label}.'
      else if (entry.detail != null)
        '${entry.label}: from ${entry.detail}.',
  ];
}

String _dayName(DateTime day, DateTime today) {
  final back = today.difference(day).inDays;
  if (back == 0) return 'Today';
  if (back == 1) return 'Yesterday';
  return DateFormat('EEEE d MMMM').format(day);
}

class _DayLine extends ConsumerWidget {
  const _DayLine({required this.result});
  final QuickWordsResult result;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final problem = result.dayProblem;
    if (problem != null) {
      return InfoBanner(
        icon: AppIcons.calendar,
        tone: AppColors.warning,
        message: problem,
      );
    }
    final today = ref.watch(todayProvider);
    final name = _dayName(result.day, today);
    final full = name == 'Today' || name == 'Yesterday'
        ? '${name.toLowerCase()}, ${DateFormat('EEEE d MMMM').format(result.day)}'
        : name;
    return Row(
      children: [
        Icon(AppIcons.calendar, size: 18, color: context.mutedColor),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Text(
            'For $full',
            key: const ValueKey('quick-words-day'),
            style: AppTextStyles.body(
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ).copyWith(color: context.inkColor),
          ),
        ),
      ],
    );
  }
}

/// The picture for an entry: the option's own, or the thing a number is about.
String? quickEntrySymbol(QuickEntry entry) {
  final option = entry.option;
  if (option != null) return logOptionSymbol(entry.field, option);
  return switch (entry.field.id) {
    'painLevel' => logSymbols['painLevel|${entry.value}'],
    'sleepHours' => 'sleep',
    'waterMl' => 'water',
    'temperatureCelsius' => 'temperature',
    'weightKg' => 'weight',
    'exerciseMinutes' => 'running',
    'medicineName' => 'medicine_taken',
    'medicineDose' => 'medicine',
    _ => null,
  };
}

class _EntryPill extends StatelessWidget {
  const _EntryPill({
    super.key,
    required this.entry,
    required this.kept,
    required this.onTap,
  });

  final QuickEntry entry;
  final bool kept;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final strength = entry.level == null
        ? ''
        : ', ${switch (entry.level) {
            1 => 'light',
            2 => 'medium',
            _ => 'strong',
          }}';
    // "Heavy" alone could be anything; flow says what it is.
    final label = entry.field.id == 'flow' && entry.label != 'Spotting'
        ? '${entry.label} flow'
        : entry.label;
    return ItemPill(
      label: label,
      symbol: quickEntrySymbol(entry),
      icon: AppIcons.tag,
      tone: logFieldTone(entry.field),
      selected: kept,
      strength: entry.level ?? 0,
      semanticLabel:
          '$label$strength'
          '${entry.detail == null ? '' : ', from ${entry.detail}'}',
      semanticHint: kept
          ? 'Will be saved. Double tap to leave it out'
          : 'Left out. Double tap to put it back',
      onTap: onTap,
    );
  }
}

class _NotUnderstood extends StatelessWidget {
  const _NotUnderstood({
    required this.result,
    required this.keepNote,
    required this.onKeepNote,
  });

  final QuickWordsResult result;
  final bool keepNote;
  final VoidCallback onKeepNote;

  @override
  Widget build(BuildContext context) {
    final muted = logNoteStyle(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            'Not understood',
            style: AppTextStyles.body(
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ).copyWith(color: context.inkColor),
          ),
        ),
        for (final item in result.unknown)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '"${item.words}"',
                    style: AppTextStyles.body(
                      fontSize: 14,
                    ).copyWith(color: context.inkColor),
                  ),
                  if (item.reason != null)
                    TextSpan(text: '  ${item.reason}.', style: muted),
                ],
              ),
            ),
          ),
        const SizedBox(height: AppSpacing.sm),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: ItemPill(
            key: const ValueKey('quick-words-keep-note'),
            label: 'Keep as a note',
            icon: AppIcons.notes,
            symbol: 'journal',
            tone: AppTone.peach,
            selected: keepNote,
            semanticHint: keepNote
                ? 'These words will be added to the day’s note'
                : 'Double tap to add these words to the day’s note',
            onTap: onKeepNote,
          ),
        ),
      ],
    );
  }
}
