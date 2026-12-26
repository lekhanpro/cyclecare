import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/today_provider.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/calendar_day.dart';
import '../../../widgets/widgets.dart';
import '../../tracking/domain/log_symbols.g.dart';
import '../../tracking/domain/tracking_options.dart';
import '../application/health_controller.dart';
import 'health_widgets.dart';

/// Opens the pain form. Returns the saved entry, or null when closed.
Future<PainEntry?> showPainSheet(BuildContext context) =>
    showAppSheet<PainEntry>(
      context: context,
      title: 'Log pain',
      child: const _PainSheet(),
    );

class _PainSheet extends ConsumerStatefulWidget {
  const _PainSheet();

  @override
  ConsumerState<_PainSheet> createState() => _PainSheetState();
}

class _PainSheetState extends ConsumerState<_PainSheet> {
  int _severity = 0;
  String? _interference;
  final _locations = <String>{}, _contexts = <String>{}, _relief = <String>{};
  final _notes = TextEditingController();
  late DateTime _date = ref.read(todayProvider);
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final today = ref.read(todayProvider);
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(today.year - 3),
      lastDate: today,
    );
    if (picked != null && mounted) setState(() => _date = calendarDay(picked));
  }

  Future<void> _save() async {
    List<String> chosen(List<String> options, Set<String> picked) =>
        options.where(picked.contains).toList();
    final entry = PainEntry(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      date: _date,
      severity: _severity,
      locations: chosen(diaryLocationOptions, _locations),
      contexts: chosen(painContextOptions, _contexts),
      relief: [
        for (final remedy in chosen(reliefOptions, _relief))
          ReliefUse(remedy: remedy, before: _severity),
      ],
      notes: _notes.text.trim(),
      painInterference: _interference,
    );
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(painEntriesProvider.notifier).add(entry);
      if (mounted) Navigator.of(context).pop(entry);
    } on StateError catch (error) {
      _fail(error.message);
    } catch (_) {
      _fail('Could not save this entry. What you entered is still here.');
    }
  }

  void _fail(String message) {
    if (!mounted) return;
    setState(() {
      _saving = false;
      _error = message;
    });
  }

  Widget _pills(
    List<String> options,
    Set<String> picked, {
    String? Function(String option)? symbol,
    AppTone tone = AppTone.clay,
  }) => Wrap(
    spacing: AppSpacing.sm,
    runSpacing: AppSpacing.xs,
    children: [
      for (final option in options)
        ItemPill(
          label: option,
          symbol: symbol?.call(option),
          tone: tone,
          selected: picked.contains(option),
          onTap: () => setState(
            () => picked.contains(option)
                ? picked.remove(option)
                : picked.add(option),
          ),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: AppSpacing.xl);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListRow(
          icon: AppIcons.calendar,
          title: _date == ref.watch(todayProvider)
              ? 'Today'
              : DateFormat('EEEE d MMMM').format(_date),
          value: 'Change',
          onTap: _pickDate,
          showDivider: false,
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            Expanded(
              child: HealthHeading(
                'How bad was it?',
                note: _severity == 0
                    ? '1 is mild, 10 is the worst'
                    : '$_severity of 10',
              ),
            ),
            // Its place is kept, so nothing below moves.
            SizedBox.square(
              dimension: 48,
              child: _severity == 0
                  ? null
                  : AppSymbol(painLevelSymbol(_severity), size: 48),
            ),
          ],
        ),
        SeveritySelector(
          value: _severity,
          accent: AppTone.clay.of(context).solid,
          onChanged: (value) => setState(() => _severity = value),
        ),
        gap,
        const HealthHeading('Where'),
        _pills(diaryLocationOptions, _locations, symbol: painPlaceSymbol),
        gap,
        const HealthHeading('Your usual activities'),
        ChoiceChips<String>(
          options: {for (final o in painInterferenceOptions) o: o},
          symbol: (o) => logSymbols['painInterference|$o'],
          tone: AppTone.clay,
          value: _interference,
          onChanged: (value) => setState(() => _interference = value),
        ),
        gap,
        const HealthHeading(
          'Did it come with any of these?',
          note: 'Private. Not in reports or exports unless you say so',
        ),
        _pills(painContextOptions, _contexts),
        gap,
        const HealthHeading(
          'What did you try?',
          note: 'Rate your pain again in 1 to 2 hours',
        ),
        _pills(
          reliefOptions,
          _relief,
          symbol: reliefSymbol,
          tone: AppTone.sage,
        ),
        gap,
        const HealthHeading('Notes'),
        TextField(
          controller: _notes,
          maxLines: 3,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            hintText: 'What it felt like, what you were doing',
          ),
        ),
        gap,
        if (_error != null) ...[
          InfoBanner(
            icon: AppIcons.error,
            tone: AppColors.error,
            message: _error!,
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        PrimaryButton(
          label: 'Save entry',
          icon: AppIcons.check,
          loading: _saving,
          onPressed: _severity == 0 || _saving ? null : _save,
        ),
      ],
    );
  }
}

/// Asks for the level after using something, one remedy at a time.
Future<void> showReliefRatingSheet(BuildContext context, PainEntry entry) =>
    showAppSheet<void>(
      context: context,
      title: 'What helped?',
      child: _ReliefRating(entryId: entry.id),
    );

class _ReliefRating extends ConsumerStatefulWidget {
  const _ReliefRating({required this.entryId});
  final String entryId;

  @override
  ConsumerState<_ReliefRating> createState() => _ReliefRatingState();
}

class _ReliefRatingState extends ConsumerState<_ReliefRating> {
  String? _error;

  Future<void> _rate(String remedy, int after) async {
    try {
      await ref
          .read(painEntriesProvider.notifier)
          .rateRelief(widget.entryId, remedy, after);
      if (mounted) setState(() => _error = null);
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not save. Please try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final entry = ref
        .watch(painEntriesProvider)
        .where((e) => e.id == widget.entryId)
        .firstOrNull;
    if (entry == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Pain was ${entry.severity} of 10 before. How was it 1 to 2 hours '
          'later?',
          style: healthBody(context),
        ),
        for (final use in entry.relief) ...[
          const SizedBox(height: AppSpacing.xl),
          Row(
            children: [
              if (reliefSymbol(use.remedy) case final symbol?) ...[
                AppSymbol(symbol, size: 40),
                const SizedBox(width: AppSpacing.md),
              ],
              Expanded(
                child: HealthHeading(
                  use.remedy,
                  note: use.after == null
                      ? null
                      : 'You said ${use.after} of 10',
                ),
              ),
            ],
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: ItemPill(
              label: 'No pain left',
              symbol: 'pain_none',
              tone: AppTone.sage,
              selected: use.after == 0,
              onTap: () => _rate(use.remedy, 0),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          SeveritySelector(
            value: use.after ?? 0,
            accent: AppTone.clay.of(context).solid,
            // Tapping the chosen level again reports 0, which here would mean
            // "no pain" rather than "cleared".
            onChanged: (value) => value == 0 ? null : _rate(use.remedy, value),
          ),
        ],
        if (_error != null) ...[
          const SizedBox(height: AppSpacing.md),
          InfoBanner(
            icon: AppIcons.error,
            tone: AppColors.error,
            message: _error!,
          ),
        ],
        const SizedBox(height: AppSpacing.xl),
        PrimaryButton(
          label: 'Done',
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}
