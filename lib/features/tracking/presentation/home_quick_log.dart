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
    return Column(
      key: const ValueKey('home-quick-log'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Heading(
          title: 'How is today?',
          actionLabel: 'More',
          onAction: () {
            ref.read(cycleTrackerControllerProvider.notifier).selectDate(today);
            context.go(AppRoutes.log);
          },
        ),
        if (widget.showFlow) ...[
          _FlowRow(value: flow, onChanged: (next) => _flow(next, flow)),
          const SizedBox(height: AppSpacing.md),
        ],
        Semantics(
          container: true,
          explicitChildNodes: true,
          label: 'Symptoms and mood',
          child: Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final symptom in _choices.symptoms)
                SelectableChip(
                  key: ValueKey('quick-$symptom'),
                  label: symptom,
                  selected: log.symptoms.contains(symptom),
                  onSelected: (on) => _toggle(
                    symptom,
                    on: on,
                    read: (log) => log.symptoms,
                    write: (log, items) => log.copyWith(symptoms: items),
                  ),
                ),
              for (final mood in _choices.moods)
                SelectableChip(
                  key: ValueKey('quick-$mood'),
                  label: mood,
                  icon: AppIcons.moodHappy,
                  selected: log.moods.contains(mood),
                  onSelected: (on) => _toggle(
                    mood,
                    on: on,
                    read: (log) => log.moods,
                    write: (log, items) => log.copyWith(moods: items),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Five drops, filled by how much. Tapping the chosen one takes it back.
class _FlowRow extends StatelessWidget {
  const _FlowRow({required this.value, required this.onChanged});

  final FlowIntensity? value;
  final ValueChanged<FlowIntensity?> onChanged;

  static const _flows = [
    FlowIntensity.spotting,
    FlowIntensity.light,
    FlowIntensity.medium,
    FlowIntensity.heavy,
    FlowIntensity.veryHeavy,
  ];

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    label: 'Bleeding today',
    child: GlassPanel(
      material: GlassMaterial.regular,
      borderRadius: BorderRadius.circular(AppRadii.card),
      padding: const EdgeInsets.symmetric(
        horizontal: 6,
        vertical: AppSpacing.xs,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final scale = MediaQuery.textScalerOf(context).scale(13) / 13;
          final columns = (constraints.maxWidth / (60 * scale)).floor().clamp(
            1,
            5,
          );
          final width = (constraints.maxWidth / columns).floorToDouble();
          return Wrap(
            children: [
              for (final flow in _flows)
                SizedBox(
                  width: width,
                  child: _FlowDrop(
                    flow: flow,
                    selected: value == flow,
                    onTap: () => onChanged(value == flow ? null : flow),
                  ),
                ),
            ],
          );
        },
      ),
    ),
  );
}

class _FlowDrop extends StatelessWidget {
  const _FlowDrop({
    required this.flow,
    required this.selected,
    required this.onTap,
  });

  final FlowIntensity flow;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final rose = PhaseColors.of(context).period;
    final radius = BorderRadius.circular(AppRadii.card - AppSpacing.xs);
    return SpringPressable(
      key: ValueKey('quick-flow-${flow.name}'),
      onTap: onTap,
      growth: 4,
      haptic: false,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      semanticLabel: flow.label,
      excludeChildSemantics: true,
      borderRadius: radius,
      child: AnimatedContainer(
        duration: Motion.of(context)(AppDurations.fast),
        constraints: const BoxConstraints(minHeight: 66),
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        decoration: BoxDecoration(
          color: selected ? rose.surface : rose.surface.withValues(alpha: 0),
          borderRadius: radius,
          border: Border.all(
            width: AppStrokes.selected,
            color: selected ? rose.fill : rose.fill.withValues(alpha: 0),
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            LevelIcon(
              icon: AppIcons.flow,
              level: flow.intensity / 5,
              size: 25,
              color: rose.fill,
            ),
            const SizedBox(height: 3),
            Text(
              flow.label,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.visible,
              style: AppTextStyles.body(
                fontSize: 12.5,
                height: 1.2,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ).copyWith(color: selected ? rose.text : context.inkColor),
            ),
          ],
        ),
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
