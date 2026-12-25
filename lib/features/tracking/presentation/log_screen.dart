import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_settings_provider.dart';
import '../../../core/providers/today_provider.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/date_helpers.dart';
import '../../../core/utils/units.dart';
import '../../../widgets/widgets.dart';
import '../../health/application/health_controller.dart';
import '../../health/domain/urgent_advice.dart';
import '../../health/presentation/bleeding_detail_sheet.dart';
import '../../health/presentation/get_help_sheet.dart';
import '../../health/presentation/premenstrual_screen.dart';
import '../../health/presentation/urgent_advice_card.dart';
import '../application/custom_tags_controller.dart';
import '../application/cycle_tracker_controller.dart';
import '../application/life_stage_provider.dart';
import '../application/log_autosave_controller.dart';
import '../application/log_layout_controller.dart';
import '../application/log_preferences_controller.dart';
import '../domain/cycle_models.dart';
import '../domain/life_stage.dart';
import '../domain/log_edit.dart';
import '../domain/logging_catalog.dart';
import '../domain/logging_catalog_groups.dart';
import '../domain/period_editing.dart';
import 'log_customise_sheet.dart';
import 'log_fields.dart';
import 'log_header.dart';
import 'log_picker.dart';
import 'log_search_sheet.dart';
import 'log_tiles.dart';
import 'period_start_prompt.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Daily log
//
// One day at a time, saved as it is tapped. The screen draws
// `LogAutosaveState.view`, which is the stored day plus the edits still on
// their way, and sends every change as a [LogEdit]. It never holds a copy of
// the day, so nothing recorded elsewhere can be overwritten from here.
//
// Not logged is never zero. An untouched field shows nothing and is not
// counted anywhere.
// ─────────────────────────────────────────────────────────────────────────────

class LogScreen extends ConsumerStatefulWidget {
  const LogScreen({super.key});

  @override
  ConsumerState<LogScreen> createState() => _LogScreenState();
}

class _LogScreenState extends ConsumerState<LogScreen> {
  final _scroll = ScrollController();
  final _sections = <String, GlobalKey>{};

  /// Sections the person opened or closed. The others follow [_isOpen].
  final _open = <String, bool>{};

  /// The family being browsed in Mood and in Symptoms.
  int? _moodFamily;
  int? _symptomFamily;

  /// Questions about bleeding, by day, until they are answered.
  final _offers = <DateTime, PeriodOffer>{};
  final _keptOpen = <DateTime>{};

  /// Why the last change to a field was refused, by field id.
  final _errors = <String, String>{};

  DateTime? _shownDay;
  bool _visible = false;

  LogAutosaveController get _autosave => ref.read(logAutosaveProvider.notifier);
  CycleTrackerController get _tracker =>
      ref.read(cycleTrackerControllerProvider.notifier);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The tab stays alive in the background. Leaving it saves at once, and
    // coming back starts at the top.
    final visible = TickerMode.valuesOf(context).enabled;
    if (visible == _visible) return;
    _visible = visible;
    if (!visible) {
      final autosave = _autosave;
      // Not during a build.
      Future.microtask(autosave.flush);
    } else if (_scroll.hasClients) {
      _scroll.jumpTo(0);
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _edit(DateTime day, List<LogEdit> edits) {
    final issue = _autosave.edit(day, edits);
    setState(() {
      for (final edit in edits) {
        _errors.remove(edit.field.id);
        if (edit.field.id == 'flow') {
          _offers.remove(day);
          _keptOpen.remove(day);
        }
      }
      if (issue != null &&
          (edits.first.field.kind == LogFieldKind.text ||
              edits.first.field.kind == LogFieldKind.textarea)) {
        _errors[edits.first.field.id] = logIssueText(issue);
      }
    });
    if (issue != null && _errors.isEmpty) showLogIssue(context, issue);
  }

  void _onBleeding(LogBleedingEvent event) {
    final change = event.change;
    if (change != null) showPeriodChangeToast(context, _tracker, change);
    final offer = event.offer;
    if (offer != null) setState(() => _offers[event.day] = offer);
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    ref.listen(logAutosaveProvider.select((s) => s.event), (_, event) {
      if (event != null) _onBleeding(event);
    });
    final state = ref.watch(cycleTrackerControllerProvider);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        bottom: false,
        child: state.when(
          skipError: true,
          loading: () => _page(const [
            SizedBox(height: AppSpacing.xxl),
            SkeletonListRows(count: 6, semanticLabel: 'Loading your log'),
          ]),
          error: (_, __) => _page([
            const SizedBox(height: AppSpacing.xxl),
            EmptyStateView(
              icon: AppIcons.warning,
              title: 'Could not open your log',
              message: 'Nothing was changed. Try again in a moment.',
              actionLabel: 'Try again',
              actionIcon: AppIcons.undo,
              onAction: () => ref.invalidate(cycleTrackerControllerProvider),
            ),
          ]),
          data: _day,
        ),
      ),
    );
  }

  double _side(double width) => width > AppLayout.maxContentWidth
      ? (width - AppLayout.maxContentWidth) / 2 + AppSpacing.xxl
      : width < AppLayout.narrowWidth
      ? AppSpacing.md
      : AppSpacing.lg;

  Widget _page(List<Widget> children) => LayoutBuilder(
    builder: (context, constraints) {
      final side = _side(constraints.maxWidth);
      return ListView(
        controller: _scroll,
        padding: EdgeInsets.fromLTRB(
          side,
          AppSpacing.xs,
          side,
          AppSpacing.xxl + MediaQuery.paddingOf(context).bottom,
        ),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        children: children,
      );
    },
  );

  Widget _day(CycleTrackerState data) {
    final today = ref.watch(todayProvider);
    // A day that has not happened has nothing to observe.
    final day = data.selectedDate.isAfter(today)
        ? today
        : dateOnly(data.selectedDate);
    if (_shownDay != day) {
      _shownDay = day;
      _errors.clear();
    }
    final autosave = ref.watch(logAutosaveProvider);
    final log = autosave.view(day, data.logFor(day));
    final policy = ref.watch(estimatePolicyProvider);
    final pregnant = policy.stage == LifeStage.pregnant;
    final suggestions = ref.watch(conditionSuggestionsProvider);
    final units = ref.watch(appSettingsSyncProvider.select((s) => s.units));
    final hidePrivate = ref.watch(logPrivacyProvider);
    final layout = ref.watch(logLayoutProvider);
    // Hidden sections still show on a day that records something in them:
    // hiding is presentation only and must never strand a value.
    final groups = layout.shownFor(
      (group) => logGroupCount(group, log) > 0,
      ref.watch(suggestedLogGroupsProvider),
    );
    final shown = [
      for (final group in groups)
        if (!hidePrivate || !privateLogGroups.contains(group.id)) group,
    ];
    final hiddenPrivate = groups.length - shown.length;
    final advice = urgentAdviceFor(log, pregnant: pregnant);
    // Beside whatever brought it up, so it is seen without scrolling.
    final adviceAfter = switch (advice?.reason) {
      null => null,
      UrgentReason.severePain => 'pain',
      UrgentReason.toxicShock => 'symptoms',
      _ => log.flow == null ? 'pain' : 'flow',
    };
    final adviceSlot = Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: UrgentAdviceSlot(log: log, pregnant: pregnant),
    );
    final adviceInPlace = shown.any((group) => group.id == adviceAfter);

    return Column(
      children: [
        LayoutBuilder(
          builder: (context, constraints) => Padding(
            padding: EdgeInsets.symmetric(
              horizontal: _side(constraints.maxWidth),
            ),
            child: LogHeader(
              day: day,
              today: today,
              cycleDay: pregnant ? null : _cycleDay(data, day),
              status: autosave.failed
                  ? LogSaveStatus.failed
                  : autosave.isPending(day)
                  ? LogSaveStatus.saving
                  : autosave.saved.contains(day)
                  ? LogSaveStatus.saved
                  : LogSaveStatus.idle,
              onPickDay: () => _pickDay(day),
              onUndo: autosave.canUndo(day)
                  ? () {
                      setState(() {
                        _errors.clear();
                        _offers.remove(day);
                      });
                      _autosave.undo(day);
                    }
                  : null,
              onSearch: () => _search(day),
              onMore: () => _more(day, hidePrivate, log.hasObservations),
            ),
          ),
        ),
        Expanded(
          child: _page([
            LogWeekStrip(
              selected: day,
              today: today,
              weekStart: ref.watch(
                appSettingsSyncProvider.select((s) => s.weekStart),
              ),
              statusFor: ref.watch(dayStatusProvider),
              hasLogFor: data.hasLogFor,
              onSelected: _selectDay,
            ),
            const SizedBox(height: AppSpacing.md),
            if (autosave.failed) ...[
              InfoBanner(
                icon: AppIcons.warning,
                title: 'Not saved yet',
                message: 'Your changes are still here.',
                actionLabel: 'Try again',
                onAction: _autosave.flush,
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            if (advice != null && !adviceInPlace) adviceSlot,
            for (final (index, group) in shown.indexed) ...[
              if (group.id == 'flow')
                _Section(
                  key: _sectionKey('flow'),
                  title: 'Flow',
                  child: _flow(
                    data,
                    day,
                    log,
                    pregnant,
                    suggestions.bleedingDetail,
                  ),
                )
              else
                _group(group, data, day, log, units, layout, index),
              if (advice != null && group.id == adviceAfter) adviceSlot,
              if (index == 0) _quick(data, day, log, hidePrivate),
            ],
            if (hiddenPrivate > 0)
              _FootRow(
                key: const ValueKey('log-private-hidden'),
                icon: AppIcons.eyeOff,
                label: hiddenPrivate == 1
                    ? '1 private section hidden'
                    : '$hiddenPrivate private sections hidden',
                action: 'Show',
                onTap: () => ref.read(logPrivacyProvider.notifier).set(false),
              ),
            _FootRow(
              key: const ValueKey('log-customise'),
              icon: AppIcons.sliders,
              label: switch (layout.hiddenKnown().length) {
                0 => 'Choose which sections show',
                1 => '1 section switched off',
                final count => '$count sections switched off',
              },
              action: 'Customise',
              onTap: () => showLogCustomiseSheet(context),
            ),
          ]),
        ),
      ],
    );
  }

  GlobalKey _sectionKey(String id) =>
      _sections[id] ??= GlobalKey(debugLabel: 'log-section-$id');

  /// The day of the cycle [day] falls in, counted from the last start.
  static int? _cycleDay(CycleTrackerState data, DateTime day) {
    DateTime? start;
    for (final period in data.periods) {
      final first = dateOnly(period.startDate);
      if (!first.isAfter(day) && (start == null || first.isAfter(start))) {
        start = first;
      }
    }
    if (start == null) return null;
    final count = calendarDaysBetween(start, day) + 1;
    // Past three months this is a gap in the record, not a cycle day.
    return count > 90 ? null : count;
  }

  // ── Flow and periods ───────────────────────────────────────────────────────

  Widget _flow(
    CycleTrackerState data,
    DateTime day,
    DailyLog log,
    bool pregnant,
    bool wantsDetail,
  ) {
    final period = data.periodFor(day);
    final bleeding =
        (log.flow?.intensity ?? 0) > FlowIntensity.spotting.intensity;
    final question = _periodQuestion(data, day, log, pregnant);
    final canEnd =
        period != null &&
        period.endDate == null &&
        !pregnant &&
        question == null &&
        day.isAfter(dateOnly(period.startDate));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LogFlowPicker(log: log, onEdit: (edits) => _edit(day, edits)),
        if (question != null)
          question
        else if (period != null || bleeding || wantsDetail)
          Padding(
            padding: const EdgeInsets.only(left: AppSpacing.sm),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (period != null)
                  Text(
                    'Period day '
                    '${calendarDaysBetween(period.startDate, day) + 1}',
                    style: AppTextStyles.body(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ).copyWith(color: PhaseColors.of(context).period.text),
                  ),
                Wrap(
                  spacing: AppSpacing.md,
                  children: [
                    if (canEnd)
                      LogLink(
                        key: const ValueKey('log-period-end'),
                        label: 'This was the last day',
                        onTap: () =>
                            _changePeriod(() => _tracker.endPeriod(day)),
                      ),
                    LogLink(
                      key: const ValueKey('log-bleeding-detail'),
                      label: 'Add bleeding detail',
                      onTap: () async {
                        await _autosave.flush();
                        if (mounted) {
                          await showBleedingDetailSheet(context, day: day);
                        }
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }

  /// What logging bleeding, or none, leaves unclear about the period. Only
  /// one thing is asked at a time, and "no" is remembered for the day.
  Widget? _periodQuestion(
    CycleTrackerState data,
    DateTime day,
    DailyLog log,
    bool pregnant,
  ) {
    if (pregnant) return null;
    final offer = _offers[day];
    if (offer != null) {
      final starts = offer.kind == PeriodOfferKind.start;
      return _Question(
        text: starts
            ? day == ref.read(todayProvider)
                  ? 'Did your period start today?'
                  : 'Did a period start this day?'
            : 'Take this day out of your period?',
        yes: starts ? 'Yes, it started' : 'Take it out',
        no: starts ? 'No' : 'Keep it',
        onYes: () async {
          setState(() => _offers.remove(day));
          if (starts) {
            await recordPeriodStart(context, ref, day);
          } else {
            await _changePeriod(() => _tracker.setPeriodDay(day, false));
          }
        },
        onNo: () => setState(() => _offers.remove(day)),
      );
    }
    if (log.flow != FlowIntensity.none || _keptOpen.contains(day)) return null;
    for (final period in data.periods) {
      if (period.endDate != null) continue;
      final last = period.lastRecordedDay;
      final gap = calendarDaysBetween(last, day);
      if (gap < 1 || gap > 3) continue;
      return _Question(
        text: 'Has your period ended?',
        yes: 'Yes, on ${shortDate(last)}',
        no: 'Not yet',
        onYes: () => _changePeriod(() => _tracker.endPeriod(last)),
        onNo: () => setState(() => _keptOpen.add(day)),
      );
    }
    return null;
  }

  Future<void> _changePeriod(Future<PeriodChange> Function() change) async {
    try {
      final result = await change();
      if (mounted) showPeriodChangeToast(context, _tracker, result);
    } catch (_) {
      if (!mounted) return;
      showAppToast(
        context,
        message: 'Could not save. Your records are unchanged.',
        kind: ToastKind.error,
      );
    }
  }

  // ── Quick picks ────────────────────────────────────────────────────────────

  /// "Same as yesterday", what the person starred, and what they record often
  /// that has no tiles of its own further down.
  Widget _quick(
    CycleTrackerState data,
    DateTime day,
    DailyLog log,
    bool hidePrivate,
  ) {
    final yesterday = data.logFor(addCalendarDays(day, -1));
    final same = sameAsYesterday(yesterday, log, includePrivate: !hidePrivate);
    final starred = ref.watch(logFavouritesProvider);
    bool visible(LogPick pick) =>
        !hidePrivate ||
        !privateLogGroups.contains(logGroupOf(pick.field.id)?.id);
    final picks = {
      for (final pick in starred)
        if (visible(pick)) pick,
    };
    for (final pick in usualPicks(
      data.logs,
      day: day,
      atLeast: 4,
      fields: [
        for (final id in const [
          'energy',
          'sleepQuality',
          'exerciseType',
          'careActions',
          'medicineTaken',
        ])
          LoggingCatalog.field(id)!,
      ],
    )) {
      if (picks.length >= starred.length + 3) break;
      // Of answers that exclude each other, only the likeliest.
      if (pick.field.kind != LogFieldKind.multi &&
          picks.any((other) => other.field == pick.field)) {
        continue;
      }
      picks.add(pick);
    }
    if (same.isEmpty && picks.isEmpty) return const SizedBox.shrink();
    final words = [
      for (final MapEntry(key: field) in same.entries)
        logFieldSummary(field, yesterday!)!,
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        children: [
          if (same.isNotEmpty)
            Pressable(
              key: const ValueKey('log-same-as-yesterday'),
              onTap: () => _edit(day, [
                for (final MapEntry(key: field, :value) in same.entries)
                  if (value is List)
                    for (final item in value)
                      LogEdit.toggle(field, item as String, on: true)
                  else
                    LogEdit.set(field, value),
              ]),
              semanticLabel:
                  'Same as ${calendarDaysBetween(day, ref.read(todayProvider)) == 0 ? 'yesterday' : 'the day before'}: ${words.join(', ')}',
              excludeChildSemantics: true,
              borderRadius: BorderRadius.circular(AppRadii.control),
              child: GlassPanel(
                material: GlassMaterial.thin,
                borderRadius: BorderRadius.circular(AppRadii.control),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg,
                  vertical: AppSpacing.md,
                ),
                child: Row(
                  children: [
                    Icon(AppIcons.repeat, size: 18, color: context.accent.text),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            calendarDaysBetween(day, ref.read(todayProvider)) ==
                                    0
                                ? 'Same as yesterday'
                                : 'Same as the day before',
                            style: AppTextStyles.body(
                              fontSize: 15,
                              height: 1.3,
                              fontWeight: FontWeight.w600,
                            ).copyWith(color: context.inkColor),
                          ),
                          Text(
                            words.join(', '),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: logNoteStyle(context),
                          ),
                        ],
                      ),
                    ),
                    Icon(AppIcons.plus, size: 18, color: context.accent.text),
                  ],
                ),
              ),
            ),
          for (final pick in picks)
            SelectableChip(
              key: ValueKey('log-quick-${pick.id}'),
              icon: AppIcons.named(pick.option.icon),
              label: logPickName(pick),
              selected: logOptionSelected(pick.field, pick.option, log),
              onSelected: (_) =>
                  _edit(day, [logOptionEdit(pick.field, pick.option, log)]),
            ),
        ],
      ),
    );
  }

  // ── Sections ───────────────────────────────────────────────────────────────

  bool _isOpen(LogGroup group, int index) =>
      _open[group.id] ??
      (index < 2 || group.id == 'mood' || group.id == 'symptoms');

  Widget _group(
    LogGroup group,
    CycleTrackerState data,
    DateTime day,
    DailyLog log,
    Units units,
    LogLayout layout,
    int index,
  ) {
    final open = _isOpen(group, index);
    final count = logGroupCount(group, log);
    return KeyedSubtree(
      key: _sectionKey(group.id),
      child: _Section(
        key: ValueKey('log-group-${group.id}'),
        title: logGroupTitle(group),
        icon: AppIcons.named(group.icon),
        tone: group.tone,
        summary: count == 0 ? null : logGroupSummary(group, log, units: units),
        note: layout.isHidden(group.id) ? 'Switched off, has an entry' : null,
        open: open,
        onToggle: () => setState(() => _open[group.id] = !open),
        child: open ? _panel(group, data, day, log, units) : null,
      ),
    );
  }

  Widget _panel(
    LogGroup group,
    CycleTrackerState data,
    DateTime day,
    DailyLog log,
    Units units,
  ) {
    void edit(List<LogEdit> edits) => _edit(day, edits);
    final suggestions = ref.watch(conditionSuggestionsProvider);
    if (group.id == 'mood') {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LogPicker(
            usual: firstMoods(data.logs, day),
            families: moodFamilies,
            log: log,
            onEdit: edit,
            family: _moodFamily,
            onFamily: (family) => setState(() => _moodFamily = family),
            moreLabel: 'More moods',
          ),
          if (suggestions.premenstrualCheckIn)
            _aligned(
              label: 'Premenstrual check-in',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const PremenstrualScreen(),
                ),
              ),
            ),
        ],
      );
    }
    if (group.id == 'symptoms') {
      return LogPicker(
        usual: firstSymptoms(data.logs, day, suggested: suggestions.symptoms),
        families: symptomFamilies,
        log: log,
        onEdit: edit,
        family: _symptomFamily,
        onFamily: (family) => setState(() => _symptomFamily = family),
        moreLabel: 'More symptoms',
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final field in group.fields)
          // Context is about a reading, so it waits for one.
          if (field.id != 'temperatureContext' ||
              log.temperatureCelsius != null ||
              field.binding.isLogged(log))
            Padding(
              key: ValueKey('log-field-${field.id}-${day.toIso8601String()}'),
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: switch (field.kind) {
                LogFieldKind.scale => LogScaleField(
                  field: field,
                  log: log,
                  onEdit: edit,
                ),
                LogFieldKind.single || LogFieldKind.multi => LogChoiceField(
                  field: field,
                  log: log,
                  onEdit: edit,
                ),
                LogFieldKind.number => LogNumberField(
                  field: field,
                  log: log,
                  units: units,
                  previous: _lastValue(field, data.logs, day),
                  onEdit: edit,
                ),
                LogFieldKind.text || LogFieldKind.textarea => LogTextField(
                  field: field,
                  log: log,
                  onEdit: edit,
                  error: _errors[field.id],
                ),
                LogFieldKind.custom => LogCustomTagsField(
                  field: field,
                  library: ref.watch(customTagsProvider),
                  log: log,
                  onEdit: edit,
                  onAddToLibrary: (tag) =>
                      ref.read(customTagsProvider.notifier).add(tag),
                  onRemoveFromLibrary: _removeTag,
                ),
                LogFieldKind.date => const SizedBox.shrink(),
              },
            ),
        if (group.id == 'pain')
          _aligned(
            label: 'When to get help with pain',
            onTap: () =>
                showGetHelpSheet(context, reason: UrgentReason.severePain),
          ),
      ],
    );
  }

  Widget _aligned({required String label, required VoidCallback onTap}) =>
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: LogLink(label: label, onTap: onTap),
      );

  /// The last value before [day]. Logs are newest first.
  static num? _lastValue(LogField field, List<DailyLog> logs, DateTime day) {
    for (final log in logs) {
      if (!log.date.isBefore(day)) continue;
      if (field.binding.read(log) case final num value) return value;
    }
    return null;
  }

  // ── Actions ────────────────────────────────────────────────────────────────

  void _selectDay(DateTime day) {
    unawaited(_autosave.flush());
    unawaited(_tracker.selectDate(day));
  }

  Future<void> _pickDay(DateTime day) async {
    final today = ref.read(todayProvider);
    final picked = await showDatePicker(
      context: context,
      initialDate: day,
      firstDate: DateTime(today.year - 60),
      lastDate: today,
      helpText: 'Which day?',
    );
    if (picked != null && mounted) _selectDay(picked);
  }

  Future<void> _search(DateTime day) async {
    final group = await showLogSearchSheet(context, day);
    if (group != null && mounted) _jumpTo(group);
  }

  /// Opens [groupId] and brings it into view.
  void _jumpTo(String groupId) {
    setState(() => _open[groupId] = true);
    // The list builds only what is near the screen, so walk to it if needed.
    void look(int tries) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_scroll.hasClients) return;
        final target = _sections[groupId]?.currentContext;
        if (target != null) {
          Scrollable.ensureVisible(
            target,
            alignment: 0.02,
            duration: Motion.of(context)(AppDurations.normal),
            curve: AppCurves.out,
          );
        } else if (tries > 0) {
          final position = _scroll.position;
          _scroll.jumpTo(
            (position.pixels + position.viewportDimension).clamp(
              0,
              position.maxScrollExtent,
            ),
          );
          look(tries - 1);
        }
      });
    }

    if (_scroll.hasClients) _scroll.jumpTo(0);
    look(20);
  }

  Future<void> _more(DateTime day, bool hidePrivate, bool hasEntry) async {
    final choice = await showAppSheet<VoidCallback>(
      context: context,
      title: 'Log options',
      child: Builder(
        builder: (sheet) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListRow(
              key: const ValueKey('log-menu-private'),
              icon: hidePrivate ? AppIcons.eye : AppIcons.eyeOff,
              title: hidePrivate
                  ? 'Show private sections'
                  : 'Hide private sections',
              subtitle: 'Fertility signs, intimacy, tests and notes',
              onTap: () => Navigator.of(sheet).pop(
                () => ref.read(logPrivacyProvider.notifier).set(!hidePrivate),
              ),
            ),
            ListRow(
              key: const ValueKey('log-menu-customise'),
              icon: AppIcons.sliders,
              title: 'Customise the log',
              subtitle: 'Order sections or switch them off',
              showDivider: hasEntry,
              onTap: () =>
                  Navigator.of(sheet).pop(() => showLogCustomiseSheet(context)),
            ),
            if (hasEntry)
              ListRow(
                key: const ValueKey('log-menu-delete'),
                icon: AppIcons.trash,
                title: 'Delete this day’s entry',
                danger: true,
                showDivider: false,
                onTap: () => Navigator.of(sheet).pop(() => _delete(day)),
              ),
          ],
        ),
      ),
    );
    if (mounted) choice?.call();
  }

  Future<void> _delete(DateTime day) async {
    try {
      await _autosave.flush();
      final stored = ref
          .read(cycleTrackerControllerProvider)
          .valueOrNull
          ?.logFor(day);
      if (stored == null) return;
      await _tracker.deleteLog(day);
      _autosave.clearUndo(day);
      if (!mounted) return;
      setState(() => _offers.remove(day));
      showUndoToast(
        context,
        message: 'Entry deleted',
        onUndo: () => _tracker.saveLog(stored),
      );
    } catch (_) {
      if (!mounted) return;
      showAppToast(
        context,
        message: 'Could not delete this entry. It is still here.',
        kind: ToastKind.error,
      );
    }
  }

  Future<void> _removeTag(String tag) async {
    await ref.read(customTagsProvider.notifier).remove(tag);
    if (!mounted) return;
    showUndoToast(
      context,
      message: '“$tag” removed. Days already logged keep it.',
      onUndo: () => ref.read(customTagsProvider.notifier).add(tag),
    );
  }
}

// ─── Pieces ──────────────────────────────────────────────────────────────────

/// One section. Flow has no header button because it is always open; the
/// others fold, and say what they hold while folded.
class _Section extends StatelessWidget {
  const _Section({
    super.key,
    required this.title,
    this.icon,
    this.tone,
    this.summary,
    this.note,
    this.open = true,
    this.onToggle,
    this.child,
  });

  final String title;
  final IconData? icon;
  final String? tone;

  /// What is recorded. Null when nothing is.
  final String? summary;
  final String? note;
  final bool open;
  final VoidCallback? onToggle;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final icon = this.icon;
    final summary = this.summary;
    final tint = logToneFor(context, tone);
    final heading = Text(
      title,
      style: AppTextStyles.body(
        fontSize: 16,
        height: 1.3,
        letterSpacing: -0.2,
        fontWeight: FontWeight.w700,
      ).copyWith(color: context.inkColor),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: GlassPanel(
        padding: EdgeInsets.zero,
        borderRadius: BorderRadius.circular(AppRadii.card),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (onToggle == null)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 2),
                child: Semantics(header: true, child: heading),
              )
            else
              Semantics(
                expanded: open,
                header: true,
                child: Pressable(
                  onTap: onToggle,
                  scale: 0.99,
                  semanticLabel: title,
                  semanticValue: [
                    summary ?? 'Nothing recorded',
                    ?note,
                  ].join(', '),
                  excludeChildSemantics: true,
                  borderRadius: BorderRadius.circular(AppRadii.card),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        if (icon != null) ...[
                          Icon(icon, size: 20, color: tint.foreground),
                          const SizedBox(width: AppSpacing.md),
                        ],
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              heading,
                              if (summary != null && !open)
                                Text(
                                  summary,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextStyles.body(
                                    fontSize: 13,
                                    height: 1.35,
                                    fontWeight: FontWeight.w600,
                                  ).copyWith(color: context.accent.text),
                                ),
                              if (note != null)
                                Text(note!, style: logNoteStyle(context)),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        AnimatedRotation(
                          turns: open ? 0.5 : 0,
                          duration: Motion.of(context)(AppDurations.normal),
                          curve: AppCurves.out,
                          child: Icon(
                            AppIcons.down,
                            size: 15,
                            color: context.mutedColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            AnimatedSize(
              duration: Motion.of(context)(AppDurations.normal),
              curve: AppCurves.out,
              alignment: Alignment.topCenter,
              child: child == null
                  ? const SizedBox(width: double.infinity)
                  : Padding(
                      padding: onToggle == null
                          ? const EdgeInsets.fromLTRB(6, 0, 6, 6)
                          : const EdgeInsets.fromLTRB(14, 0, 14, 8),
                      child: child,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A question answered in place, with two plain buttons.
class _Question extends StatelessWidget {
  const _Question({
    required this.text,
    required this.yes,
    required this.no,
    required this.onYes,
    required this.onNo,
  });

  final String text;
  final String yes;
  final String no;
  final VoidCallback onYes;
  final VoidCallback onNo;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    liveRegion: true,
    explicitChildNodes: true,
    child: Padding(
      key: const ValueKey('log-period-question'),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.sm,
        AppSpacing.sm,
        AppSpacing.sm,
        AppSpacing.xs,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            text,
            style: AppTextStyles.body(
              fontSize: 15,
              height: 1.35,
              fontWeight: FontWeight.w600,
            ).copyWith(color: context.inkColor),
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              GlassButton(
                label: yes,
                kind: GlassButtonKind.tonal,
                onPressed: onYes,
              ),
              TextButton(onPressed: onNo, child: Text(no)),
            ],
          ),
        ],
      ),
    ),
  );
}

/// A quiet line under the sections: what is not shown, and how to get it back.
class _FootRow extends StatelessWidget {
  const _FootRow({
    super.key,
    required this.icon,
    required this.label,
    required this.action,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    semanticLabel: '$label. $action',
    excludeChildSemantics: true,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppLayout.minTouchTarget),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
        child: Builder(
          builder: (context) {
            final words = Text(label, style: logNoteStyle(context));
            final link = Text(
              action,
              style: AppTextStyles.body(
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ).copyWith(color: context.accent.text),
            );
            // With large text the action goes under the words, so neither is
            // squeezed to a letter a line.
            final large =
                MediaQuery.textScalerOf(context).scale(14) > 14 * 1.4;
            return Row(
              children: [
                Icon(icon, size: 16, color: context.mutedColor),
                const SizedBox(width: AppSpacing.sm),
                if (large)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.xs,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [words, link],
                      ),
                    ),
                  )
                else ...[
                  Expanded(child: words),
                  const SizedBox(width: AppSpacing.sm),
                  link,
                ],
              ],
            );
          },
        ),
      ),
    ),
  );
}
