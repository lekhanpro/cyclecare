import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/today_provider.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/date_helpers.dart';
import '../../../widgets/widgets.dart';
import '../application/cycle_tracker_controller.dart';
import '../domain/cycle_models.dart';
import '../domain/period_editing.dart';
import '../domain/record_summaries.dart';
import 'period_start_prompt.dart';

/// The symptoms and moods offered for one tap: the person's own most logged
/// of the last three months, then common ones.
class QuickChoices {
  const QuickChoices({required this.symptoms, required this.moods});

  final List<String> symptoms;
  final List<String> moods;

  static const _commonSymptoms = ['Cramps', 'Headache', 'Bloating', 'Fatigue'];
  static const _commonMoods = ['Calm', 'Happy', 'Irritable', 'Sad'];

  factory QuickChoices.of(List<DailyLog> logs, DateTime today) {
    // Today is left out, so a chip never jumps while it is being tapped.
    final recent = [
      for (final log in logs)
        if (calendarDaysBetween(log.date, today) case > 0 && <= 90) log,
    ];
    List<String> four(Iterable<String> own, List<String> common) =>
        {...own.take(4), ...common}.take(4).toList();
    return QuickChoices(
      symptoms: four(
        symptomDayCounts(recent).map((e) => e.symptom),
        _commonSymptoms,
      ),
      moods: four(moodDayCounts(recent).map((e) => e.mood), _commonMoods),
    );
  }
}

/// Bleeding, symptoms and mood for today. Every tap is saved at once and can
/// be undone, so there is no form to finish.
class HomeQuickLog extends ConsumerStatefulWidget {
  const HomeQuickLog({super.key, required this.data, this.showFlow = true});

  final CycleTrackerState data;

  /// Off in pregnancy, where bleeding is a reason to get help, not a period.
  final bool showFlow;

  @override
  ConsumerState<HomeQuickLog> createState() => _HomeQuickLogState();
}

class _HomeQuickLogState extends ConsumerState<HomeQuickLog> {
  /// What has been tapped but not yet stored, so a chip answers at once.
  DailyLog? _optimistic;
  int _saving = 0;
  late QuickChoices _choices;
  DateTime? _choicesFor;

  static const _flows = [
    FlowIntensity.spotting,
    FlowIntensity.light,
    FlowIntensity.medium,
    FlowIntensity.heavy,
    FlowIntensity.veryHeavy,
  ];

  @override
  void didUpdateWidget(HomeQuickLog old) {
    super.didUpdateWidget(old);
    // A second tap may still be on its way to storage.
    if (old.data != widget.data && _saving <= 1) _optimistic = null;
  }

  Future<void> _save(
    String message,
    DailyLog Function(DailyLog log) edit,
    DailyLog Function(DailyLog log) back,
  ) async {
    final today = ref.read(todayProvider);
    final controller = ref.read(cycleTrackerControllerProvider.notifier);
    _saving++;
    setState(() => _optimistic = edit(_log(today)));
    final LogSaveResult result;
    try {
      result = await controller.patchLog(today, edit);
    } catch (_) {
      if (!mounted) return;
      showAppToast(
        context,
        message: 'Could not save. Try again.',
        kind: ToastKind.error,
      );
      return;
    } finally {
      _saving--;
      if (mounted && _saving == 0) setState(() => _optimistic = null);
    }
    if (!mounted) return;
    final change = result.periodChange;
    showUndoToast(
      context,
      message: change != null && change.changed
          ? '$message. ${change.message}'
          : message,
      onUndo: () async {
        await controller.patchLog(today, back);
        if (change != null) await controller.undoPeriodChange(change);
      },
    );
    if (result.offer?.kind == PeriodOfferKind.start) await _offerStart(today);
  }

  /// Bleeding came at a time that may or may not be a new period.
  Future<void> _offerStart(DateTime day) async {
    final yes = await showAppSheet<bool>(
      context: context,
      title: 'Is this a period?',
      child: Builder(
        builder: (sheet) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Your bleeding is saved. If this is a period, your dates will '
              'be worked out from today.',
              style: AppTextStyles.body(
                fontSize: 15,
                height: 1.45,
              ).copyWith(color: sheet.mutedColor),
            ),
            const SizedBox(height: AppSpacing.xl),
            PrimaryButton(
              label: 'Yes, a period',
              onPressed: () => Navigator.of(sheet).pop(true),
            ),
            const SizedBox(height: AppSpacing.sm),
            PrimaryButton(
              label: 'No, just bleeding',
              outlined: true,
              onPressed: () => Navigator.of(sheet).pop(false),
            ),
          ],
        ),
      ),
    );
    if (yes == true && mounted) await recordPeriodStart(context, ref, day);
  }

  DailyLog _log(DateTime today) =>
      _optimistic ?? widget.data.logFor(today) ?? DailyLog(date: today);

  void _flow(FlowIntensity? next, FlowIntensity? before) => _save(
    next == null ? 'Bleeding removed' : '${next.label} bleeding saved',
    (log) => log.copyWith(flow: next),
    (log) => log.copyWith(flow: before),
  );

  void _toggle(
    String label, {
    required bool on,
    required List<String> Function(DailyLog) read,
    required DailyLog Function(DailyLog, List<String>) write,
  }) {
    DailyLog set(DailyLog log, bool wanted) => write(log, [
      for (final item in read(log))
        if (item != label) item,
      if (wanted) label,
    ]);
    _save(
      on ? '$label saved' : '$label removed',
      (log) => set(log, on),
      (log) => set(log, !on),
    );
  }

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(todayProvider);
    if (_choicesFor != today) {
      _choices = QuickChoices.of(widget.data.logs, today);
      _choicesFor = today;
    }
    final log = _log(today);
    final flow = log.flow;
    final rose = PhaseColors.of(context).period.fill;
    return AppCard(
      key: const ValueKey('home-quick-log'),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.lg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Heading(
            title: 'How is today?',
            actionLabel: 'More',
            onAction: () {
              ref
                  .read(cycleTrackerControllerProvider.notifier)
                  .selectDate(today);
              context.go(AppRoutes.log);
            },
          ),
          if (widget.showFlow) ...[
            const SizedBox(height: AppSpacing.xs),
            ChoiceChipGroup<FlowIntensity>(
              columns: 5,
              single: true,
              semanticLabel: 'Bleeding today',
              choices: [
                for (final value in _flows)
                  Choice(
                    value,
                    value.label,
                    icon: AppIcons.flow,
                    level: value.intensity / 5,
                    tone: rose,
                  ),
              ],
              selected: {if (_flows.contains(flow)) flow!},
              onChanged: (next) => _flow(next.firstOrNull, flow),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          _Chips(
            label: 'Symptoms',
            options: _choices.symptoms,
            selected: log.symptoms,
            onChanged: (label, on) => _toggle(
              label,
              on: on,
              read: (log) => log.symptoms,
              write: (log, items) => log.copyWith(symptoms: items),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          _Chips(
            label: 'Mood',
            options: _choices.moods,
            selected: log.moods,
            onChanged: (label, on) => _toggle(
              label,
              on: on,
              read: (log) => log.moods,
              write: (log, items) => log.copyWith(moods: items),
            ),
          ),
        ],
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading({
    required this.title,
    required this.actionLabel,
    required this.onAction,
  });

  final String title;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Semantics(
          header: true,
          child: Text(
            title,
            style: AppTextStyles.headline.copyWith(color: context.inkColor),
          ),
        ),
      ),
      TextButton(
        key: const ValueKey('home-open-log'),
        onPressed: onAction,
        child: Text(actionLabel, semanticsLabel: 'More to log today'),
      ),
    ],
  );
}

class _Chips extends StatelessWidget {
  const _Chips({
    required this.label,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  final String label;
  final List<String> options;
  final List<String> selected;
  final void Function(String label, bool on) onChanged;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    label: label,
    child: Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [
        for (final option in options)
          SelectableChip(
            key: ValueKey('quick-$option'),
            label: option,
            selected: selected.contains(option),
            onSelected: (on) => onChanged(option, on),
          ),
      ],
    ),
  );
}
