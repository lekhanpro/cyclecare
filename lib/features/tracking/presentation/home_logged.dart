import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/app_settings_provider.dart';
import '../../../core/services/haptics.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/date_helpers.dart';
import '../../../core/utils/units.dart';
import '../../../widgets/widgets.dart';
import '../../health/application/urgent_advice_provider.dart';
import '../../health/domain/urgent_advice.dart';
import '../../health/presentation/urgent_advice_card.dart';
import '../../quick_words/quick_words.dart';
import '../application/cycle_tracker_controller.dart';
import '../application/log_preferences_controller.dart';
import '../domain/cycle_models.dart';
import '../domain/log_edit.dart';
import '../domain/log_symbols.g.dart';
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

  factory QuickChoices.of(
    List<DailyLog> logs,
    DateTime today, {
    bool hidePrivate = false,
  }) {
    // Today is left out, so a chip never jumps while it is being tapped.
    final recent = visibleLogs([
      for (final log in logs)
        if (calendarDaysBetween(log.date, today) case > 0 && <= 90) log,
    ], hidePrivate: hidePrivate);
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
AppTone _toneOf(String groupId) => switch (groupId) {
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
  const LoggedItem(this.groupId, this.fieldId, this.label, this.symbol);

  final String groupId;
  final String fieldId;
  final String label;

  /// An `AppSymbol` name.
  final String symbol;
}

/// The symbol of a record that is not one of a few options: a number, or the
/// person's own words.
String _fieldSymbol(LogField field) => switch (field.id) {
  'temperatureCelsius' => 'temperature',
  'weightKg' || 'heightCm' => 'weight',
  'sleepHours' => 'sleep',
  'waterMl' => 'water',
  'exerciseMinutes' => 'gentle_movement',
  'testNote' || 'notes' => 'journal',
  'medicineName' || 'medicineDose' => 'medicine',
  _ => 'log',
};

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
        items.add(
          LoggedItem(
            group.id,
            field.id,
            field.kind == LogFieldKind.number
                // "7.5 h" alone does not say of what.
                ? switch (field.id) {
                        'sleepHours' => 'Sleep ',
                        'exerciseMinutes' => 'Exercise ',
                        _ => '',
                      } +
                      LogNumberSpec(field, units).withUnit(value as num)
                : field.kind == LogFieldKind.custom && value is List
                ? value.join(', ')
                : logFieldSummary(field, log, units: units) ?? field.label,
            logSymbols['${field.id}|$value'] ?? _fieldSymbol(field),
          ),
        );
        continue;
      }
      for (final item in value is List ? value : [value]) {
        final option = field.options
            .where((o) => o.value == item || o.label == item)
            .firstOrNull;
        final label = option?.label ?? '$item';
        items.add(
          LoggedItem(
            group.id,
            field.id,
            switch (label) {
              // "Negative" or "High" alone does not say of what.
              _ when _oneOfFew.contains(field.id) =>
                '${logFieldLabel(field)}: ${label.toLowerCase()}',
              'None' when field.id == 'flow' => 'No bleeding',
              _ => label,
            },
            logSymbols['${field.id}|$label'] ?? _fieldSymbol(field),
          ),
        );
      }
    }
  }
  if (private) {
    items.add(const LoggedItem('personal', '', 'Private', 'privacy_lock'));
  }
  return items;
}

const _oneOfFew = {
  'cervicalPosition', 'cervicalFirmness', 'cervicalOpening', //
  'sleepQuality', 'energy', 'appetite', 'protection', 'libido',
  'pregnancyTest', 'ovulationTest', 'medicineTaken',
};

/// The day's log on one card: the likeliest things to record, each in one tap
/// and ticked once it is, then whatever else the day holds. Every tap is saved
/// at once and can be undone, so there is no form to finish.
class HomeLogged extends ConsumerStatefulWidget {
  const HomeLogged({
    super.key,
    required this.data,
    required this.day,
    this.showFlow = true,
  });

  final CycleTrackerState data;
  final DateTime day;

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
  bool? _choicesPrivate;

  /// Around the advice for the chosen day, so it can be brought into view.
  final _adviceKey = GlobalKey(debugLabel: 'home-advice');

  /// The advice last shown, by day and reason, so only new advice moves the
  /// page.
  String? _advised;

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
    if (result.offer?.kind == PeriodOfferKind.start) {
      await askPeriodStart(context, ref, day);
    }
  }

  DailyLog get _log =>
      _optimistic ??
      widget.data.logFor(widget.day) ??
      DailyLog(date: widget.day);

  void _flow(FlowIntensity? next) => _write(
    next == null ? 'Bleeding removed' : '${next.label} bleeding saved',
    LogEdit.set(LoggingCatalog.field('flow')!, next),
  );

  /// Both ways go through [LogEdit], as in the log: the undo is worked out
  /// from the day as stored when the tap is written, so it brings back
  /// everything the tap took away, a symptom's strength included.
  void _toggle(LogField field, String label, {required bool on}) => _write(
    on ? '$label saved' : '$label removed',
    LogEdit.toggle(field, label, on: on),
  );

  /// Saves [edit] with an undo that takes back only what it changed, and
  /// leaves a later change to the same thing alone.
  void _write(String message, LogEdit edit) {
    var back = const <LogEdit>[];
    _save(
      message,
      (log) {
        back = edit.inverse(log);
        return edit.apply(log);
      },
      (log) => back.fold(log, (log, edit) => edit.apply(log)),
    );
  }

  static LogField _symptomField(String label) =>
      symptomPick(label)?.field ?? LoggingCatalog.field('customTags')!;

  @override
  Widget build(BuildContext context) {
    final day = widget.day;
    final today = widget.data.today;
    final hidePrivate = ref.watch(logPrivacyProvider);
    if (_choicesFor != day || _choicesPrivate != hidePrivate) {
      _choices = QuickChoices.of(
        widget.data.logs,
        day,
        hidePrivate: hidePrivate,
      );
      _choicesFor = day;
      _choicesPrivate = hidePrivate;
    }
    if (day.isAfter(today)) {
      return Text(
        'You can log this day once it comes.',
        key: const ValueKey('home-logged'),
        textAlign: TextAlign.center,
        style: AppTextStyles.callout.copyWith(color: context.mutedColor),
      );
    }
    final isToday = isSameDate(day, today);
    final log = _log;
    final advice = shownUrgentAdvice(ref, log);
    _announce(day, advice);
    // Bleeding is offered while a period is on or may come. On other days "Log
    // period" and the log itself are the way to it.
    final bleeds =
        widget.showFlow &&
        (_flows.contains(log.flow) ||
            (isToday && widget.data.activePeriod != null) ||
            switch (ref.watch(markedStatusProvider)(day)) {
              DayStatus.period || DayStatus.predictedPeriod => true,
              _ => false,
            });
    final rest = [
      for (final item in loggedItems(
        log,
        units: ref.watch(appSettingsSyncProvider.select((s) => s.units)),
        hidePrivate: ref.watch(logPrivacyProvider),
      ))
        if (!_inSight(item, bleeds: bleeds, today: isToday)) item,
    ];
    final groups = [
      if (bleeds)
        _group('Flow', [
          for (final flow in _flows)
            _QuickPick(
              id: 'flow-${flow.name}',
              label: flow.label,
              symbol: logSymbols['flow|${flow.label}']!,
              tone: AppTone.rose,
              selected: log.flow == flow,
              onTap: () => _flow(log.flow == flow ? null : flow),
            ),
        ]),
      _group('Symptoms', [
        for (final symptom in _choices.symptoms)
          _QuickPick(
            id: symptom,
            label: symptom,
            symbol: logSymbols[symptomPick(symptom)?.id] ?? 'symptoms',
            tone: AppTone.violet,
            selected: log.symptoms.contains(symptom),
            onTap: () => _toggle(
              _symptomField(symptom),
              symptom,
              on: !log.symptoms.contains(symptom),
            ),
          ),
      ]),
      _group('Mood', [
        for (final mood in _choices.moods)
          _QuickPick(
            id: mood,
            label: mood,
            symbol: logSymbols['mood|$mood'] ?? 'mood',
            tone: AppTone.peach,
            selected: log.moods.contains(mood),
            onTap: () => _toggle(
              LoggingCatalog.field('mood')!,
              mood,
              on: !log.moods.contains(mood),
            ),
          ),
      ]),
      if (rest.isNotEmpty)
        _Group(
          label: 'Also logged',
          child: Wrap(
            spacing: AppSpacing.sm,
            runSpacing: 6,
            children: [
              for (final item in rest)
                ItemPill(
                  key: ValueKey('logged-${item.label}'),
                  label: item.label,
                  symbol: item.symbol,
                  tone: _toneOf(item.groupId),
                  semanticHint: 'Opens the log',
                  onTap: () =>
                      openLog(context, ref, day: day, section: item.groupId),
                ),
            ],
          ),
        ),
    ];
    return Column(
      key: const ValueKey('home-logged'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          title: isToday
              ? 'Today’s log'
              : 'Log for ${DateFormat.MMMEd().format(day)}',
          actionLabel: 'Open log',
          onAction: () => openLog(context, ref, day: day),
          // The action's own height is gap enough until the words need more.
          padding: EdgeInsets.only(
            bottom: MediaQuery.textScalerOf(context).scale(10) > 13 ? 10 : 0,
          ),
        ),
        AppCard(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, group) in groups.indexed) ...[
                if (i > 0) const SizedBox(height: AppSpacing.lg),
                group,
              ],
              // The words are read as today unless they name a day, so the
              // way in is with today's log.
              if (isToday) ...[
                const SizedBox(height: AppSpacing.md),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xs,
                  ),
                  child: ListRow(
                    key: const ValueKey('home-say'),
                    title: 'Say it in a sentence',
                    subtitle: 'Type or dictate how today was',
                    symbol: 'quick_words',
                    showChevron: true,
                    showDivider: false,
                    verticalPadding: AppSpacing.xs,
                    onTap: () => context.push(QuickWordsScreen.route),
                  ),
                ),
              ],
            ],
          ),
        ),
        // Advice for what this day holds, right under the picks that raise
        // it, whichever day the strip is on.
        if (advice != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.md),
            child: KeyedSubtree(
              key: _adviceKey,
              child: UrgentAdviceSlot(log: log),
            ),
          ),
      ],
    );
  }

  /// Brings advice into view the moment a tap calls for it. Not when the
  /// page opens on a day that already has some, which would move the page
  /// before it is read.
  void _announce(DateTime day, UrgentAdvice? advice) {
    final id = advice == null
        ? null
        : '${day.toIso8601String()}:${advice.reason.name}';
    final isNew = id != null && id != _advised && _saving > 0;
    _advised = id;
    if (!isNew) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _adviceKey.currentContext;
      if (!mounted || target == null) return;
      final box = target.findRenderObject();
      if (box is! RenderBox || !box.hasSize) return;
      final position = Scrollable.maybeOf(target)?.position;
      if (position == null) return;
      final viewport = RenderAbstractViewport.of(box);
      final top = viewport.getOffsetToReveal(box, 0).offset;
      final bottom =
          viewport.getOffsetToReveal(box, 1).offset +
          MediaQuery.paddingOf(context).bottom +
          AppSpacing.xxxl;
      // The whole card when it fits, and its top always.
      final goal = math
          .min(top - AppSpacing.lg, math.max(bottom, position.pixels))
          .clamp(position.minScrollExtent, position.maxScrollExtent);
      if ((goal - position.pixels).abs() < 1) return;
      final motion = Motion.of(context);
      if (motion.reduced) {
        position.jumpTo(goal);
      } else {
        unawaited(
          position.animateTo(
            goal,
            duration: const Duration(milliseconds: 320),
            curve: Curves.easeOutCubic,
          ),
        );
      }
    });
  }

  /// Whether the card already shows [item]: ticked, or as today's water.
  bool _inSight(LoggedItem item, {required bool bleeds, required bool today}) =>
      switch (item.fieldId) {
        'flow' => bleeds && item.label != 'No bleeding',
        'mood' => _choices.moods.contains(item.label),
        'waterMl' => today,
        _ =>
          item.groupId == 'symptoms' && _choices.symptoms.contains(item.label),
      };

  static const _flows = [
    FlowIntensity.spotting,
    FlowIntensity.light,
    FlowIntensity.medium,
    FlowIntensity.heavy,
    FlowIntensity.veryHeavy,
  ];

  Widget _group(String label, List<_QuickPick> picks) => _Group(
    label: label,
    child: LayoutBuilder(
      builder: (context, constraints) {
        // ItemDisc makes room for larger text itself, up to this.
        final scale = (MediaQuery.textScalerOf(context).scale(13) / 13).clamp(
          1.0,
          1.6,
        );
        final across = scale > 1.3 ? 2 : picks.length;
        final slot = (constraints.maxWidth / across * 100).floor() / 100;
        return Wrap(
          runSpacing: AppSpacing.md,
          children: [
            for (final pick in picks)
              SizedBox(
                width: slot,
                child: ItemDisc(
                  key: ValueKey('quick-${pick.id}'),
                  label: pick.label,
                  symbol: pick.symbol,
                  tone: pick.tone,
                  selected: pick.selected,
                  diameter: 52,
                  width: slot / scale,
                  onTap: () {
                    Haptics.selection();
                    pick.onTap();
                  },
                ),
              ),
          ],
        );
      },
    ),
  );
}

/// One thing to record in a tap.
class _QuickPick {
  const _QuickPick({
    required this.id,
    required this.label,
    required this.symbol,
    required this.tone,
    required this.selected,
    required this.onTap,
  });

  final String id;
  final String label;
  final String symbol;
  final AppTone tone;
  final bool selected;
  final VoidCallback onTap;
}

class _Group extends StatelessWidget {
  const _Group({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(start: AppSpacing.xs),
          child: Semantics(
            header: true,
            child: Text(
              label,
              style: AppTextStyles.body(
                fontSize: 14,
                height: 1.3,
                fontWeight: FontWeight.w600,
              ).copyWith(color: context.mutedColor),
            ),
          ),
        ),
        const SizedBox(height: 10),
        child,
      ],
    ),
  );
}
