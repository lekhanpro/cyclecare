import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/app_settings_provider.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/date_helpers.dart';
import '../../../core/utils/units.dart';
import '../../../widgets/widgets.dart';
import '../application/cycle_tracker_controller.dart';
import '../application/log_preferences_controller.dart';
import '../domain/cycle_models.dart';
import '../domain/logging_catalog.dart';
import '../domain/logging_catalog_groups.dart';
import '../domain/period_editing.dart';
import '../domain/record_summaries.dart';
import 'calendar_day_sheet.dart' show markedStatusProvider;
import 'log_fields.dart';
import 'open_log.dart';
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

/// The colour of a kind of record.
AppTone logGroupTone(String groupId) => switch (groupId) {
  'flow' => AppTone.rose,
  'mood' => AppTone.peach,
  'symptoms' => AppTone.violet,
  'pain' => AppTone.clay,
  'fertility' || 'body' || 'tests' => AppTone.teal,
  'rest' => AppTone.blue,
  'movement' => AppTone.honey,
  'intimacy' => AppTone.magenta,
  'medication' => AppTone.sage,
  _ => AppTone.neutral,
};

/// One thing recorded on a day, as a picture and a word.
class LoggedItem {
  const LoggedItem(this.groupId, this.label, this.icon);

  final String groupId;
  final String label;
  final IconData icon;
}

/// Everything recorded on [log], in the catalogue's order. With
/// [hidePrivate] those records become one item that only says they exist.
List<LoggedItem> loggedItems(
  DailyLog log, {
  Units units = const Units(),
  bool hidePrivate = false,
}) {
  final items = <LoggedItem>[];
  var private = false;
  for (final group in LoggingCatalog.groups) {
    for (final field in group.fields) {
      final value = field.binding.read(log);
      if (value == null) continue;
      if (hidePrivate && privateLogGroups.contains(group.id)) {
        private = true;
        continue;
      }
      if (field.options.isEmpty || field.kind == LogFieldKind.scale) {
        final number = field.kind == LogFieldKind.number;
        items.add(
          LoggedItem(
            group.id,
            number
                ? LogNumberSpec(field, units).withUnit(value as num)
                : field.kind == LogFieldKind.custom && value is List
                ? value.join(', ')
                : logFieldSummary(field, log, units: units) ?? field.label,
            AppIcons.named(field.icon),
          ),
        );
        continue;
      }
      for (final item in value is List ? value : [value]) {
        final option = field.options
            .where((o) => o.value == item || o.label == item)
            .firstOrNull;
        items.add(
          LoggedItem(group.id, switch (option?.label ?? '$item') {
            // "Negative" or "High" alone does not say of what.
            final label when _oneOfFew.contains(field.id) =>
              '${logFieldLabel(field)}: ${label.toLowerCase()}',
            'None' when field.id == 'flow' => 'No bleeding',
            final label => label,
          }, AppIcons.named(option?.icon ?? field.icon)),
        );
      }
    }
  }
  if (private) {
    items.add(const LoggedItem('personal', 'Private', AppIcons.locked));
  }
  return items;
}

const _oneOfFew = {
  'cervicalPosition', 'cervicalFirmness', 'cervicalOpening', //
  'sleepQuality', 'energy', 'appetite', 'protection', 'libido',
  'pregnancyTest', 'ovulationTest', 'medicineTaken',
};

/// What is recorded for [day], and the likely next things to record, each in
/// one tap. Every tap is saved at once and can be undone, so there is no form
/// to finish.
class HomeLogged extends ConsumerStatefulWidget {
  const HomeLogged({
    super.key,
    required this.data,
    required this.day,
    required this.bleed,
    this.showFlow = true,
  });

  final CycleTrackerState data;
  final DateTime day;

  /// The page margin the row of pictures runs through.
  final double bleed;

  /// Off in pregnancy, where bleeding is a reason to get help, not a period.
  final bool showFlow;

  @override
  ConsumerState<HomeLogged> createState() => _HomeLoggedState();
}

class _HomeLoggedState extends ConsumerState<HomeLogged> {
  /// What has been tapped but not yet stored, so a chip answers at once.
  DailyLog? _optimistic;
  int _saving = 0;
  late QuickChoices _choices;
  DateTime? _choicesFor;

  @override
  void didUpdateWidget(HomeLogged old) {
    super.didUpdateWidget(old);
    // A second tap may still be on its way to storage.
    if (old.day != widget.day || old.data != widget.data && _saving <= 1) {
      _optimistic = null;
    }
  }

  Future<void> _save(
    String message,
    DailyLog Function(DailyLog log) edit,
    DailyLog Function(DailyLog log) back,
  ) async {
    final day = widget.day;
    final controller = ref.read(cycleTrackerControllerProvider.notifier);
    _saving++;
    setState(() => _optimistic = edit(_log));
    final LogSaveResult result;
    try {
      result = await controller.patchLog(day, edit);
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
        await controller.patchLog(day, back);
        if (change != null) await controller.undoPeriodChange(change);
      },
    );
    if (result.offer?.kind == PeriodOfferKind.start) await _offerStart(day);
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
              'be worked out from this day.',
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

  DailyLog get _log =>
      _optimistic ??
      widget.data.logFor(widget.day) ??
      DailyLog(date: widget.day);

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
    final day = widget.day;
    final today = widget.data.today;
    if (_choicesFor != day) {
      _choices = QuickChoices.of(widget.data.logs, day);
      _choicesFor = day;
    }
    final title = isSameDate(day, today)
        ? 'Logged today'
        : 'Logged ${DateFormat.MMMEd().format(day)}';
    if (day.isAfter(today)) {
      return Text(
        'You can log this day once it comes.',
        key: const ValueKey('home-logged'),
        textAlign: TextAlign.center,
        style: AppTextStyles.callout.copyWith(color: context.mutedColor),
      );
    }
    final log = _log;
    final units = ref.watch(appSettingsSyncProvider.select((s) => s.units));
    final items = loggedItems(
      log,
      units: units,
      hidePrivate: ref.watch(logPrivacyProvider),
    );
    final bleeding = _pills('Bleeding', [
      for (final flow in _flows)
        ItemPill(
          key: ValueKey('quick-flow-${flow.name}'),
          label: flow.label,
          icon: AppIcons.flow,
          level: flow.intensity / 5,
          tone: AppTone.rose,
          exclusive: true,
          selected: log.flow == flow,
          onTap: () => _flow(log.flow == flow ? null : flow, log.flow),
        ),
    ]);
    final feeling = _pills('Symptoms and mood', [
      for (final symptom in _choices.symptoms)
        ItemPill(
          key: ValueKey('quick-$symptom'),
          label: symptom,
          icon: AppIcons.named(symptomPick(symptom)?.option.icon ?? 'symptoms'),
          tone: AppTone.violet,
          selected: log.symptoms.contains(symptom),
          onTap: () => _toggle(
            symptom,
            on: !log.symptoms.contains(symptom),
            read: (log) => log.symptoms,
            write: (log, items) => log.copyWith(symptoms: items),
          ),
        ),
      for (final mood in _choices.moods)
        ItemPill(
          key: ValueKey('quick-$mood'),
          label: mood,
          icon: AppIcons.named(
            LogPick.of('mood', mood)?.option.icon ?? 'moodHappy',
          ),
          tone: AppTone.peach,
          selected: log.moods.contains(mood),
          onTap: () => _toggle(
            mood,
            on: !log.moods.contains(mood),
            read: (log) => log.moods,
            write: (log, items) => log.copyWith(moods: items),
          ),
        ),
    ]);
    // Bleeding leads while a period is on or may come.
    final active = widget.data.activePeriod != null;
    final expected = ref.watch(markedStatusProvider)(day);
    final first =
        active ||
        expected == DayStatus.period ||
        expected == DayStatus.predictedPeriod;
    final sets = [
      if (widget.showFlow && first) bleeding,
      feeling,
      if (widget.showFlow && !first) bleeding,
    ];
    return Column(
      key: const ValueKey('home-logged'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(title: title),
        Rail(
          height: 56 + 7 + MediaQuery.textScalerOf(context).scale(13) * 2.6,
          bleed: widget.bleed,
          gap: AppSpacing.xs,
          semanticLabel: title,
          itemCount: items.length + 1,
          itemBuilder: (context, i) => i == 0
              // First, so it is in sight however much is recorded.
              ? ItemDisc(
                  key: const ValueKey('home-open-log'),
                  icon: AppIcons.plus,
                  label: 'Add',
                  semanticLabel: 'Open the log',
                  tone: AppTone.neutral,
                  onTap: () => openLog(context, ref, day: day),
                )
              : ItemDisc(
                  key: ValueKey('logged-${items[i - 1].label}'),
                  icon: items[i - 1].icon,
                  label: items[i - 1].label,
                  semanticLabel: '${items[i - 1].label}, logged',
                  tone: logGroupTone(items[i - 1].groupId),
                  selected: true,
                  onTap: () => openLog(
                    context,
                    ref,
                    day: day,
                    group: items[i - 1].groupId,
                  ),
                ),
        ),
        const SizedBox(height: AppSpacing.md),
        AppCard(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, set) in sets.indexed) ...[
                if (i > 0) const SizedBox(height: AppSpacing.md),
                set,
              ],
            ],
          ),
        ),
      ],
    );
  }

  static const _flows = [
    FlowIntensity.spotting,
    FlowIntensity.light,
    FlowIntensity.medium,
    FlowIntensity.heavy,
    FlowIntensity.veryHeavy,
  ];

  Widget _pills(String label, List<Widget> pills) => Semantics(
    container: true,
    explicitChildNodes: true,
    label: label,
    child: Wrap(spacing: AppSpacing.sm, runSpacing: 6, children: pills),
  );
}
