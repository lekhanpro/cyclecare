import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/services/haptics.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/date_helpers.dart';
import '../../../widgets/widgets.dart';
import '../application/cycle_tracker_controller.dart';
import '../application/custom_tags_controller.dart';
import '../domain/cycle_models.dart';
import '../domain/daily_log_validator.dart';
import '../domain/logging_catalog.dart';
import 'log_tiles.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Daily log
//
// The screen that determines whether this app gets used past week one. A log
// form is a chore, so the design fights that on four fronts:
//
//  • Date context first. The day being edited is named, navigable by arrow,
//    and shown in a week strip that marks which days already hold an entry.
//    Editing the wrong day is the one mistake this form can't undo for you.
//  • Frequency order. Flow, mood, symptoms and pain are always open, in the
//    order people reach for them. Discharge signs, body metrics and medication
//    collapse behind a summary line — most users touch four sections, not
//    eight, but the ones who want cervical firmness would leave if it were
//    missing.
//  • Progressive disclosure inside the big groups too. Mood and symptoms show
//    the common handful and keep the rest one tap away, so the first screen is
//    a decision rather than an inventory. Anything already selected stays
//    visible whether the group is expanded or not.
//  • Nothing is required, and nothing is lost. Every field is optional and
//    saving never validates, because a form that scolds someone for a partial
//    entry gets one attempt. Leaving a day with unsaved edits asks first.
//
// Discrete taps over sliders throughout: a slider demands precision the user
// does not have about their own body, and it fails badly one-handed.
// ─────────────────────────────────────────────────────────────────────────────

/// Font size used to probe the current text scale. Layouts that cannot survive
/// large type swap to a stacked variant instead of clipping.
const double _textScaleProbe = 14;

double _textScaleOf(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(_textScaleProbe) / _textScaleProbe;

/// Calendar-safe day arithmetic. Adding `Duration(days: 1)` skips or repeats a
/// day across a daylight-saving boundary.
DateTime _shiftDays(DateTime date, int days) =>
    DateTime(date.year, date.month, date.day + days);

LogGroup _catalogGroup(String id) =>
    LoggingCatalog.groups.firstWhere((group) => group.id == id);

List<LogOption> _implementedOptions(LogField field) =>
    field.options.where((option) => option.implemented).toList(growable: false);

IconData _catalogIcon(String name) =>
    AppIcons.byName[name] ?? AppIcons.circle;

Color _catalogTone(BuildContext context, LogGroup group) {
  final phases = PhaseColors.of(context);
  return switch (group.tone) {
    'sage' => phases.fertile.fill,
    'violet' => phases.ovulation.fill,
    'peach' => phases.luteal().fill,
    _ => context.accentColor,
  };
}

class LogScreen extends ConsumerStatefulWidget {
  const LogScreen({super.key});

  @override
  ConsumerState<LogScreen> createState() => _LogScreenState();
}

class _LogScreenState extends ConsumerState<LogScreen> {
  // Null means not logged. Explicit none, zero and false remain values.
  FlowIntensity? _flow;
  String? _mood;
  String? _discharge;
  String? _cervicalMucus;
  String? _cervicalPosition;
  String? _cervicalFirmness;
  String? _cervicalOpening;

  /// Kept as a list rather than a set so imported order and duplicates survive
  /// unrelated edits. A user toggle changes only the matching values.
  final _symptoms = <String>[];

  int? _painLevel;
  double? _sleepHours;
  int? _waterMl;
  bool? _medicineTaken;

  /// The latest stored log for this date. Saves patch only edited fields onto
  /// this object, preserving planned, imported and currently unrendered data.
  DailyLog? _loadedLog;

  final _temperatureController = TextEditingController();
  final _weightController = TextEditingController();
  final _medicineController = TextEditingController();
  final _notesController = TextEditingController();
  final _editedFields = <String>{};

  String? _temperatureError;
  String? _weightError;
  String? _medicineError;
  String? _notesError;

  DateTime? _loadedDate;
  bool _dirty = false;
  bool _saving = false;
  bool _deleting = false;
  bool _showAllMoods = false;

  /// True while the discard prompt is on screen. A back gesture can fire more
  /// than once before the dialog settles, and two stacked prompts would leave
  /// one of them orphaned behind the other.
  bool _confirmingExit = false;

  /// True while a write is in flight. Gates save, delete, and the app bar
  /// action so a second tap can't queue a duplicate operation.
  bool get _busy => _saving || _deleting;

  DateTime get _firstSelectableDate => _shiftDays(DateTime.now(), -365 * 5);

  DateTime get _lastSelectableDate => _shiftDays(DateTime.now(), 30);

  @override
  void dispose() {
    _temperatureController.dispose();
    _weightController.dispose();
    _medicineController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _editField(String fieldId, VoidCallback change) {
    setState(() {
      change();
      _editedFields.add(fieldId);
      _dirty = true;
    });
  }

  void _textFieldChanged(String fieldId) {
    final field = LoggingCatalog.field(fieldId)!;
    setState(() {
      _editedFields.add(fieldId);
      _dirty = true;
      switch (fieldId) {
        case 'temperatureCelsius':
          _temperatureError =
              _decimalError(_temperatureController.text, field);
        case 'weightKg':
          _weightError = _decimalError(_weightController.text, field);
        case 'medicineName':
          _medicineError = _lengthError(
            _medicineController.text,
            DailyLogValidator.medicineNameMaxLength,
          );
        case 'notes':
          _notesError = _lengthError(
            _notesController.text,
            DailyLogValidator.notesMaxLength,
          );
      }
    });
  }

  String? _lengthError(String value, int maxLength) => value.length > maxLength
      ? 'Shorten this to $maxLength characters or fewer.'
      : null;

  String? _decimalError(String raw, LogField field) {
    final text = raw.trim();
    if (text.isEmpty) return null;
    final value = double.tryParse(text.replaceAll(',', '.'));
    if (value == null || !value.isFinite) {
      return 'Enter one number, for example ${field.id == 'temperatureCelsius' ? '36.6' : '60.5'}.';
    }
    if (value < field.min! || value > field.max!) {
      return 'Enter a value from ${field.min} to ${field.max} ${field.unit}.';
    }
    return null;
  }

  double? _decimalValue(TextEditingController controller) {
    final text = controller.text.trim();
    return text.isEmpty ? null : double.parse(text.replaceAll(',', '.'));
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(cycleTrackerControllerProvider);
    final customTags = ref.watch(customTagsProvider);

    // Hydration happens before the Scaffold so the save bar and the app bar
    // see the same dirty state as the form itself, whatever order Flutter
    // builds them in.
    final data = state.valueOrNull;
    if (data != null) _hydrateFromLog(data);
    final selectedDate = data?.selectedDate;
    final existing = data != null && data.logFor(data.selectedDate) != null;

    return PopScope(
      // Leaving is only interrupted while there is something to lose. Once the
      // prompt has been answered the form is clean again, so a second back
      // gesture behaves exactly the way it does everywhere else in the app.
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _confirmDiscardAndLeave();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Daily log'),
          actions: [
            if (existing && selectedDate != null)
              IconButton(
                tooltip: 'Delete this entry',
                onPressed: _busy ? null : () => _deleteLog(selectedDate),
                icon: const Icon(Icons.delete_outline_rounded),
              ),
          ],
        ),
        body: state.when(
          loading: () => Center(
            child: Semantics(
              label: 'Loading your log',
              liveRegion: true,
              child: const CircularProgressIndicator(),
            ),
          ),
          // Deliberately not the exception text: it names nothing the user can
          // act on. The retry is the actionable part.
          error: (_, __) => EmptyState(
            icon: Icons.error_outline_rounded,
            title: 'Could not open your log',
            message: 'Nothing was changed. Try again in a moment.',
            actionLabel: 'Try again',
            onAction: () => ref.invalidate(cycleTrackerControllerProvider),
          ),
          data: (value) => _form(context, value, customTags),
        ),
        // Docked rather than floating: in this slot the bar is always
        // reachable, never covers the last field, and rides above the keyboard
        // and the shell's navigation bar without any manual inset arithmetic.
        bottomNavigationBar: data == null || selectedDate == null
            ? null
            : _SaveBar(
                dirty: _dirty,
                enabled: _dirty && !_busy,
                saving: _saving,
                existing: existing,
                onSave: () => _save(selectedDate),
              ),
      ),
    );
  }

  /// The one discard prompt. Switching days and leaving the screen risk the
  /// same work, so they ask the same question in the same words.
  Future<bool> _confirmDiscard() => confirmAction(
        context,
        title: 'Leave without saving?',
        message: 'Your changes to this day have not been saved yet.',
        confirmLabel: 'Discard changes',
        cancelLabel: 'Keep editing',
      );

  /// Runs when a back gesture was refused because the form holds unsaved work.
  ///
  /// Discarding restores the stored values instead of only clearing the dirty
  /// flag: the prompt says "discard changes", so the edits have to actually go,
  /// otherwise the next back press would leave with them still on screen and
  /// the save button greyed out over them.
  Future<void> _confirmDiscardAndLeave() async {
    if (_confirmingExit) return;

    // A write already in flight is not the user's to abandon — it finishes,
    // and the dirty flag clears on its own a moment later.
    if (_saving) {
      showAppToast(
        context,
        message: 'Still saving — one moment.',
        kind: ToastKind.info,
      );
      return;
    }

    _confirmingExit = true;
    final discard = await _confirmDiscard();
    _confirmingExit = false;
    if (!discard || !mounted) return;

    setState(() {
      // Forces a re-hydrate on the next build, which resets every field.
      _loadedDate = null;
      // Cleared here too, so the guard lifts even if the data is momentarily
      // unavailable and hydration has nothing to read.
      _dirty = false;
    });

    // PopScope publishes the lifted guard when it rebuilds, so wait for that
    // frame before asking to leave again.
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;

    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
      return;
    }

    // Nothing to pop: the log is the current tab rather than a pushed route,
    // so the screen stays put and has to say what just happened. The guard is
    // down either way, so a second back press does whatever it normally would.
    showAppToast(context, message: 'Changes discarded', kind: ToastKind.info);
  }

  Widget _form(
    BuildContext context,
    CycleTrackerState data,
    List<String> customTags,
  ) {
    final phases = PhaseColors.of(context);
    final periodTone = phases.period.fill;
    final selected = data.selectedDate;
    final previous = _shiftDays(selected, -1);
    final next = _shiftDays(selected, 1);

    final flowGroup = _catalogGroup('flow');
    final moodGroup = _catalogGroup('mood');
    final symptomsGroup = _catalogGroup('symptoms');
    final painGroup = _catalogGroup('pain');
    final fertilityGroup = _catalogGroup('fertility');
    final bodyGroup = _catalogGroup('body');
    final restGroup = _catalogGroup('rest');
    final medicationGroup = _catalogGroup('medication');
    final personalGroup = _catalogGroup('personal');

    final flowField = LoggingCatalog.field('flow')!;
    final moodField = LoggingCatalog.field('mood')!;
    final painField = LoggingCatalog.field('painLevel')!;
    final temperatureField = LoggingCatalog.field('temperatureCelsius')!;
    final weightField = LoggingCatalog.field('weightKg')!;
    final sleepField = LoggingCatalog.field('sleepHours')!;
    final waterField = LoggingCatalog.field('waterMl')!;
    final medicineTakenField = LoggingCatalog.field('medicineTaken')!;
    final medicineNameField = LoggingCatalog.field('medicineName')!;
    final notesField = LoggingCatalog.field('notes')!;
    final customTagsField = LoggingCatalog.field('customTags')!;

    return LayoutBuilder(
      builder: (context, constraints) {
        final gutter = AppLayout.pageGutterFor(constraints.maxWidth);

        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppLayout.maxContentWidth,
            ),
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                gutter,
                AppSpacing.sm,
                gutter,
                AppSpacing.xl,
              ),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              children: [
                Reveal(
                  child: _DateHeader(
                    date: selected,
                    hasEntry: data.logFor(selected) != null,
                    dayStatus: data.statusFor(selected),
                    onPick: () => _pickDate(selected),
                    onPrevious: previous.isBefore(_firstSelectableDate)
                        ? null
                        : () => _selectDate(previous),
                    onNext: next.isAfter(_lastSelectableDate)
                        ? null
                        : () => _selectDate(next),
                    statusFor: data.statusFor,
                    hasLogFor: data.hasLogFor,
                    onSelected: _selectDate,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // ── Always open, in the order people reach for them ────────
                Reveal(
                  index: 1,
                  child: _CollapsibleSection(
                    key: const ValueKey('log-group-flow'),
                    initiallyExpanded: true,
                    title: flowGroup.title,
                    subtitle: 'Optional. Choose the closest match for today.',
                    icon: _catalogIcon(flowGroup.icon),
                    accent: periodTone,
                    summary: _flow?.label,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        LogTileGrid(
                          columns: _implementedOptions(flowField).length,
                          children: [
                            for (final option
                                in _implementedOptions(flowField))
                              LogTile(
                                icon: _catalogIcon(option.icon),
                                label: option.label,
                                selected: _flow == option.value,
                                accent: periodTone,
                                onTap: () => _editField(
                                  flowField.id,
                                  () => _flow = _flow == option.value
                                      ? null
                                      : option.value as FlowIntensity,
                                ),
                              ),
                          ],
                        ),
                        if (_unsupportedOption(flowField, _flow)
                            case final value?) ...[
                          const SizedBox(height: AppSpacing.md),
                          _RetainedValue(
                            fieldLabel: flowField.label,
                            value: value,
                            onRemove: () =>
                                _editField(flowField.id, () => _flow = null),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),

                Reveal(
                  index: 2,
                  child: _CollapsibleSection(
                    key: const ValueKey('log-group-mood'),
                    initiallyExpanded: true,
                    title: moodGroup.title,
                    subtitle: moodField.note ?? 'Choose one, or leave it blank.',
                    icon: _catalogIcon(moodGroup.icon),
                    accent: _catalogTone(context, moodGroup),
                    summary: _mood,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _tiles(_moodChips(moodField)),
                        if (_unsupportedOption(moodField, _mood)
                            case final value?) ...[
                          const SizedBox(height: AppSpacing.md),
                          _RetainedValue(
                            fieldLabel: moodField.label,
                            value: value,
                            onRemove: () =>
                                _editField(moodField.id, () => _mood = null),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),

                Reveal(
                  index: 3,
                  child: _CollapsibleSection(
                    key: const ValueKey('log-group-symptoms'),
                    initiallyExpanded: true,
                    title: symptomsGroup.title,
                    subtitle: symptomsGroup.description ??
                        'Choose anything you noticed today.',
                    icon: _catalogIcon(symptomsGroup.icon),
                    accent: _catalogTone(context, symptomsGroup),
                    summary: _symptoms.isEmpty
                        ? null
                        : '${_symptoms.length} selected',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final field
                            in symptomsGroup.fields.where(
                              (field) => field.implemented,
                            )) ...[
                          _SymptomPartition(
                            field: field,
                            selected: _symptoms,
                            onChanged: _toggleSymptom,
                          ),
                          if (field != symptomsGroup.fields.last)
                            const SizedBox(height: AppSpacing.lg),
                        ],
                      ],
                    ),
                  ),
                ),

                Reveal(
                  index: 4,
                  child: _CollapsibleSection(
                    key: const ValueKey('log-group-pain'),
                    initiallyExpanded: true,
                    title: painGroup.title,
                    subtitle: painGroup.description ?? 'Optional.',
                    icon: _catalogIcon(painGroup.icon),
                    accent: periodTone,
                    summary: switch (_painLevel) {
                      null => null,
                      0 => '0 · no pain',
                      final level => '$level out of ${painField.max}',
                    },
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _FieldHeading(
                          label: painField.label,
                          detail: painField.note,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        _ChipGrid(
                          children: [
                            for (final option
                                in _implementedOptions(painField))
                              SelectableChip(
                                label: option.label,
                                icon: _catalogIcon(option.icon),
                                accent: periodTone,
                                selected: _painLevel == option.value,
                                onSelected: (selected) => _editField(
                                  painField.id,
                                  () => _painLevel = selected
                                      ? option.value as int
                                      : null,
                                ),
                              ),
                          ],
                        ),
                        if (_unsupportedOption(painField, _painLevel)
                            case final value?) ...[
                          const SizedBox(height: AppSpacing.md),
                          _RetainedValue(
                            fieldLabel: painField.label,
                            value: value,
                            onRemove: () => _editField(
                              painField.id,
                              () => _painLevel = null,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),

                // ── Opt-in. Collapsed so the common path stays short ───────
                Reveal(
                  index: 5,
                  child: _CollapsibleSection(
                    key: const ValueKey('log-group-fertility'),
                    title: fertilityGroup.title,
                    subtitle: fertilityGroup.description ??
                        'Discharge and cervical signs, if you track them.',
                    icon: _catalogIcon(fertilityGroup.icon),
                    accent: _catalogTone(context, fertilityGroup),
                    summary: _fertilitySummary(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _ChoiceWrap(
                          field: LoggingCatalog.field('discharge')!,
                          selected: _discharge,
                          onSelected: (value) => _editField(
                            'discharge',
                            () => _discharge = value as String?,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        _ChoiceWrap(
                          field: LoggingCatalog.field('cervicalMucus')!,
                          selected: _cervicalMucus,
                          onSelected: (value) => _editField(
                            'cervicalMucus',
                            () => _cervicalMucus = value as String?,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        _ChoiceWrap(
                          field: LoggingCatalog.field('cervicalPosition')!,
                          selected: _cervicalPosition,
                          onSelected: (value) => _editField(
                            'cervicalPosition',
                            () => _cervicalPosition = value as String?,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        _ChoiceWrap(
                          field: LoggingCatalog.field('cervicalFirmness')!,
                          selected: _cervicalFirmness,
                          onSelected: (value) => _editField(
                            'cervicalFirmness',
                            () => _cervicalFirmness = value as String?,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        _ChoiceWrap(
                          field: LoggingCatalog.field('cervicalOpening')!,
                          selected: _cervicalOpening,
                          onSelected: (value) => _editField(
                            'cervicalOpening',
                            () => _cervicalOpening = value as String?,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                Reveal(
                  index: 6,
                  child: _CollapsibleSection(
                    key: const ValueKey('log-group-body'),
                    title: bodyGroup.title,
                    subtitle: 'Optional measurements, recorded in your units.',
                    icon: _catalogIcon(bodyGroup.icon),
                    accent: _catalogTone(context, bodyGroup),
                    summary: _bodySummary(),
                    child: _FieldPair(
                      first: _NumberField(
                        controller: _temperatureController,
                        field: temperatureField,
                        errorText: _temperatureError,
                        onChanged: () =>
                            _textFieldChanged(temperatureField.id),
                      ),
                      second: _NumberField(
                        controller: _weightController,
                        field: weightField,
                        errorText: _weightError,
                        onChanged: () => _textFieldChanged(weightField.id),
                      ),
                    ),
                  ),
                ),

                Reveal(
                  index: 7,
                  child: _CollapsibleSection(
                    key: const ValueKey('log-group-rest'),
                    title: restGroup.title,
                    subtitle: 'Optional sleep and hydration observations.',
                    icon: _catalogIcon(restGroup.icon),
                    accent: _catalogTone(context, restGroup),
                    summary: _restSummary(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _StepperRow(
                          label: sleepField.label,
                          value: _sleepHours == null
                              ? '—'
                              : '${_formatNumber(_sleepHours!)} ${sleepField.unit}',
                          semanticValue: _sleepHours == null
                              ? 'Not recorded'
                              : '${_formatNumber(_sleepHours!)} hours',
                          onDecrease: _sleepHours == null ||
                                  _sleepHours! <= sleepField.min!
                              ? null
                              : () => _editField(sleepField.id, () {
                                    _sleepHours = ((_sleepHours! -
                                                sleepField.step!.toDouble())
                                            .clamp(
                                      sleepField.min!.toDouble(),
                                      sleepField.max!.toDouble(),
                                    ) as num)
                                        .toDouble();
                                  }),
                          onIncrease: _sleepHours != null &&
                                  _sleepHours! >= sleepField.max!
                              ? null
                              : () => _editField(sleepField.id, () {
                                    _sleepHours = (((_sleepHours ?? 0) +
                                                sleepField.step!.toDouble())
                                            .clamp(
                                      sleepField.min!.toDouble(),
                                      sleepField.max!.toDouble(),
                                    ) as num)
                                        .toDouble();
                                  }),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        _NullableFieldActions(
                          field: sleepField,
                          hasValue: _sleepHours != null,
                          isZero: _sleepHours == 0,
                          onRecordZero: () => _editField(
                            sleepField.id,
                            () => _sleepHours = 0,
                          ),
                          onClear: () => _editField(
                            sleepField.id,
                            () => _sleepHours = null,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        _StepperRow(
                          label: waterField.label,
                          value: _waterMl == null
                              ? '—'
                              : '$_waterMl ${waterField.unit}',
                          semanticValue: _waterMl == null
                              ? 'Not recorded'
                              : '$_waterMl millilitres',
                          onDecrease: _waterMl == null ||
                                  _waterMl! <= waterField.min!
                              ? null
                              : () => _editField(waterField.id, () {
                                    _waterMl = ((_waterMl! -
                                                waterField.step!.toInt())
                                            .clamp(
                                      waterField.min!.toInt(),
                                      waterField.max!.toInt(),
                                    ) as num)
                                        .toInt();
                                  }),
                          onIncrease: _waterMl != null &&
                                  _waterMl! >= waterField.max!
                              ? null
                              : () => _editField(waterField.id, () {
                                    _waterMl = (((_waterMl ?? 0) +
                                                waterField.step!.toInt())
                                            .clamp(
                                      waterField.min!.toInt(),
                                      waterField.max!.toInt(),
                                    ) as num)
                                        .toInt();
                                  }),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        _NullableFieldActions(
                          field: waterField,
                          hasValue: _waterMl != null,
                          isZero: _waterMl == 0,
                          onRecordZero: () => _editField(
                            waterField.id,
                            () => _waterMl = 0,
                          ),
                          onClear: () => _editField(
                            waterField.id,
                            () => _waterMl = null,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                Reveal(
                  index: 8,
                  child: _CollapsibleSection(
                    key: const ValueKey('log-group-medication'),
                    title: medicationGroup.title,
                    subtitle: 'Only what you want to record today.',
                    icon: _catalogIcon(medicationGroup.icon),
                    accent: _catalogTone(context, medicationGroup),
                    summary: _medicineSummary(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _ChoiceWrap(
                          field: medicineTakenField,
                          selected: _medicineTaken,
                          onSelected: (value) => _editField(
                            medicineTakenField.id,
                            () => _medicineTaken = value as bool?,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        TextField(
                          controller: _medicineController,
                          onChanged: (_) =>
                              _textFieldChanged(medicineNameField.id),
                          textCapitalization: TextCapitalization.sentences,
                          maxLength:
                              DailyLogValidator.medicineNameMaxLength,
                          maxLengthEnforcement: MaxLengthEnforcement.none,
                          decoration: InputDecoration(
                            labelText: medicineNameField.label,
                            hintText: medicineNameField.placeholder,
                            errorText: _medicineError,
                            errorMaxLines: 3,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                Reveal(
                  index: 9,
                  child: _CollapsibleSection(
                    key: const ValueKey('log-group-personal'),
                    title: personalGroup.title,
                    subtitle: 'Private notes and symptom names in your words.',
                    icon: _catalogIcon(personalGroup.icon),
                    accent: _catalogTone(context, personalGroup),
                    summary: _personalSummary(),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _FieldHeading(label: notesField.label),
                        const SizedBox(height: AppSpacing.sm),
                        TextField(
                          controller: _notesController,
                          minLines: 3,
                          maxLines: 6,
                          maxLength: DailyLogValidator.notesMaxLength,
                          maxLengthEnforcement: MaxLengthEnforcement.none,
                          onChanged: (_) => _textFieldChanged(notesField.id),
                          keyboardType: TextInputType.multiline,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: InputDecoration(
                            hintText: notesField.placeholder,
                            errorText: _notesError,
                            errorMaxLines: 3,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                        _FieldHeading(
                          label: customTagsField.label,
                          detail: 'Custom names stay separate from the '
                              'built-in catalogue.',
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        _customTagsControl(customTags),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ─── Option grids ──────────────────────────────────────────────────────────

  /// Mood chips: the common six, plus whatever is already chosen, plus the
  /// disclosure control. A selection is never hidden behind "See all".
  /// Tiles in the grid; the "See all" / "Add your own" actions under it.
  Widget _tiles(List<Widget> items) {
    final actions = items.where((w) => w is! LogTile).toList();
    return LogTileGrid(
      trailing: actions.isEmpty
          ? null
          : Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: actions,
            ),
      children: items.whereType<LogTile>().toList(),
    );
  }

  List<Widget> _moodChips(LogField field) {
    final options = _implementedOptions(field);
    final preview = field.preview ?? options.length;
    final chips = <Widget>[];
    var hidden = 0;

    for (var index = 0; index < options.length; index++) {
      final option = options[index];
      final isSelected = _mood == option.value;
      if (_showAllMoods || index < preview || isSelected) {
        chips.add(
          LogTile(
            icon: _catalogIcon(option.icon),
            label: option.label,
            selected: isSelected,
            onTap: () => _editField(
              field.id,
              () => _mood = isSelected ? null : option.value as String,
            ),
          ),
        );
      } else {
        hidden++;
      }
    }

    if (hidden > 0 || _showAllMoods) {
      chips.add(
        _ActionChip(
          label: _showAllMoods ? 'Show fewer' : 'See all ($hidden)',
          semanticLabel: _showAllMoods
              ? 'Show fewer mood options'
              : 'See all mood options, $hidden more',
          icon: _showAllMoods ? AppIcons.up : AppIcons.down,
          onTap: () => setState(() => _showAllMoods = !_showAllMoods),
        ),
      );
    }

    return chips;
  }

  Widget _customTagsControl(List<String> customTags) {
    final implementedSymptoms = <String>{
      for (final field in _catalogGroup('symptoms').fields)
        for (final option in _implementedOptions(field)) option.value as String,
    };
    final tiles = <Widget>[];
    final representedStoredValues = <String>{};
    final seenDefinitions = <String>{};

    for (final tag in customTags) {
      final normalized = tag.toLowerCase();
      if (!seenDefinitions.add(normalized) ||
          CustomTagsNotifier.conflictsWithCatalogue(tag)) {
        continue;
      }

      String? storedValue;
      for (final value in _symptoms) {
        if (!implementedSymptoms.contains(value) &&
            value.toLowerCase() == normalized) {
          storedValue = value;
          break;
        }
      }
      if (storedValue != null) representedStoredValues.add(storedValue);
      final selected = storedValue != null;
      final displayedValue = storedValue ?? tag;
      tiles.add(
        LogTile(
          icon: AppIcons.tag,
          label: displayedValue,
          selected: selected,
          onTap: () => _toggleSymptom(displayedValue, !selected),
        ),
      );
    }

    var hasRetainedValue = false;
    final shownRetainedValues = <String>{};
    for (final value in _symptoms) {
      if (implementedSymptoms.contains(value) ||
          representedStoredValues.contains(value) ||
          !shownRetainedValues.add(value)) {
        continue;
      }
      hasRetainedValue = true;
      tiles.add(
        LogTile(
          icon: AppIcons.warning,
          label: value,
          selected: true,
          onTap: () => _toggleSymptom(value, false),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (hasRetainedValue) ...[
          Text(
            'Saved custom, imported or older values remain selected until '
            'you remove them.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: context.mutedColor,
                  fontWeight: FontWeight.w600,
                ),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        LogTileGrid(
          children: tiles,
          trailing: _ActionChip(
            label: 'Add your own',
            semanticLabel: 'Add your own symptom',
            icon: AppIcons.plus,
            onTap: _addCustomTag,
          ),
        ),
      ],
    );
  }

  void _toggleSymptom(String symptom, bool selected) {
    _editField('symptoms', () {
      if (selected) {
        if (!_symptoms.contains(symptom)) _symptoms.add(symptom);
      } else {
        _symptoms.removeWhere((value) => value == symptom);
      }
    });
  }

  String? _unsupportedOption(LogField field, Object? value) {
    if (value == null ||
        _implementedOptions(field).any((option) => option.value == value)) {
      return null;
    }
    return value is FlowIntensity ? value.label : value.toString();
  }

  String _formatNumber(num value) => value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toString();

  // ─── Summaries for the collapsed sections ─────────────────────────────────

  String? _fertilitySummary() {
    final parts = [
      if (_discharge != null) 'Discharge: $_discharge',
      if (_cervicalMucus != null) 'Mucus: $_cervicalMucus',
      if (_cervicalPosition != null) 'Position: $_cervicalPosition',
      if (_cervicalFirmness != null) 'Firmness: $_cervicalFirmness',
      if (_cervicalOpening != null) 'Opening: $_cervicalOpening',
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  String? _bodySummary() {
    final parts = [
      if (_temperatureController.text.trim().isNotEmpty)
        '${_temperatureController.text.trim()} °C',
      if (_weightController.text.trim().isNotEmpty)
        '${_weightController.text.trim()} kg',
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  String? _restSummary() {
    final parts = [
      if (_sleepHours != null) '${_formatNumber(_sleepHours!)} h sleep',
      if (_waterMl != null) '$_waterMl ml water',
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  String? _medicineSummary() {
    final parts = <String>[
      if (_medicineTaken case final taken?) taken ? 'Taken' : 'Not taken',
      if (_medicineController.text.trim().isNotEmpty)
        _medicineController.text.trim(),
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  String? _personalSummary() {
    final implementedSymptoms = <String>{
      for (final field in _catalogGroup('symptoms').fields)
        for (final option in _implementedOptions(field)) option.value as String,
    };
    final customCount = _symptoms
        .where((value) => !implementedSymptoms.contains(value))
        .toSet()
        .length;
    final parts = [
      if (_notesController.text.trim().isNotEmpty) 'Note added',
      if (customCount > 0)
        '$customCount custom ${customCount == 1 ? 'value' : 'values'}',
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  /// Loads the stored log for the selected date into the form.
  ///
  /// A clean form follows same-date provider updates. A dirty form keeps its
  /// visible draft while adopting the latest stored object as the save base,
  /// so unrelated incoming fields are not overwritten.
  void _hydrateFromLog(CycleTrackerState data) {
    final selected = dateOnly(data.selectedDate);
    final log = data.logFor(selected);
    if (_loadedDate == selected) {
      if (_dirty) {
        _loadedLog = log;
        return;
      }
      if (identical(_loadedLog, log)) return;
    }

    _loadedDate = selected;
    _loadedLog = log;
    _dirty = false;
    _editedFields.clear();
    _showAllMoods = false;
    _temperatureError = null;
    _weightError = null;
    _medicineError = null;
    _notesError = null;

    _flow = log?.flow;
    _mood = log?.mood;
    _symptoms
      ..clear()
      ..addAll(log?.symptoms ?? const []);
    _painLevel = log?.painLevel;
    _discharge = log?.discharge;
    _cervicalMucus = log?.cervicalMucus;
    _cervicalPosition = log?.cervicalPosition;
    _cervicalFirmness = log?.cervicalFirmness;
    _cervicalOpening = log?.cervicalOpening;
    _temperatureController.text =
        log?.temperatureCelsius?.toString() ?? '';
    _weightController.text = log?.weightKg?.toString() ?? '';
    _sleepHours = log?.sleepHours;
    _waterMl = log?.waterMl;
    _medicineTaken = log?.medicineTaken;
    _medicineController.text = log?.medicineName ?? '';
    _notesController.text = log?.notes ?? '';
  }

  Future<void> _addCustomTag() async {
    final controller = TextEditingController();
    String? errorText;
    var submitting = false;

    final tag = await showAppSheet<String>(
      context: context,
      title: 'Add your own symptom',
      child: StatefulBuilder(
        builder: (sheetContext, setSheetState) {
          Future<void> submit() async {
            if (submitting) return;
            setSheetState(() {
              submitting = true;
              errorText = null;
            });
            final result = await ref
                .read(customTagsProvider.notifier)
                .add(controller.text);
            if (!sheetContext.mounted) return;
            if (result == CustomTagAddResult.added) {
              Navigator.of(sheetContext).pop(controller.text.trim());
              return;
            }
            setSheetState(() {
              submitting = false;
              errorText = switch (result) {
                CustomTagAddResult.empty => 'Enter a symptom name.',
                CustomTagAddResult.catalogueDuplicate =>
                  'That name is reserved for a built-in catalogue option. '
                      'Use a different name.',
                CustomTagAddResult.existing =>
                  'That custom tag already exists. Select it in Personal.',
                CustomTagAddResult.limitReached =>
                  'You can save up to 40 custom tags.',
                CustomTagAddResult.persistenceFailed =>
                  'Could not save this tag. Check device storage and try again.',
                CustomTagAddResult.added => null,
              };
            });
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Add a name that is not already in the built-in catalogue. '
                'It stays on this device for future logs.',
                style: Theme.of(sheetContext).textTheme.bodyMedium?.copyWith(
                      color: sheetContext.mutedColor,
                      fontWeight: FontWeight.w600,
                    ),
              ),
              const SizedBox(height: AppSpacing.lg),
              TextField(
                controller: controller,
                autofocus: true,
                textCapitalization: TextCapitalization.sentences,
                enabled: !submitting,
                decoration: InputDecoration(
                  labelText: 'Symptom name',
                  hintText: 'e.g. Jaw tension',
                  errorText: errorText,
                  errorMaxLines: 3,
                ),
                onChanged: (_) {
                  if (errorText != null) {
                    setSheetState(() => errorText = null);
                  }
                },
                onSubmitted: (_) => submit(),
              ),
              const SizedBox(height: AppSpacing.lg),
              PrimaryButton(
                label: 'Add symptom',
                icon: AppIcons.plus,
                loading: submitting,
                onPressed: submitting ? null : submit,
              ),
            ],
          );
        },
      ),
    );

    controller.dispose();
    if (tag == null || !mounted) return;
    // Persistence succeeded before the sheet returned, so this cannot select
    // a rejected or unsaved definition.
    _toggleSymptom(tag, true);
  }

  Future<void> _pickDate(DateTime selectedDate) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: selectedDate,
      firstDate: _firstSelectableDate,
      lastDate: _lastSelectableDate,
      helpText: 'Pick a day to log',
    );
    if (picked == null || !mounted) return;
    await _selectDate(picked);
  }

  /// Moves the form to another day, confirming first if the current one has
  /// edits that were never saved.
  Future<void> _selectDate(DateTime date) async {
    final target = dateOnly(date);
    if (target == _loadedDate) return;
    if (target.isBefore(_firstSelectableDate) ||
        target.isAfter(_lastSelectableDate)) {
      return;
    }

    if (_dirty) {
      final discard = await _confirmDiscard();
      if (!discard || !mounted) return;
    }

    // Clearing the guard forces a re-hydrate for the newly selected day.
    setState(() => _loadedDate = null);
    await ref.read(cycleTrackerControllerProvider.notifier).selectDate(target);
  }

  bool _validateEditedInputs() {
    final temperatureError = _editedFields.contains('temperatureCelsius')
        ? _decimalError(
            _temperatureController.text,
            LoggingCatalog.field('temperatureCelsius')!,
          )
        : null;
    final weightError = _editedFields.contains('weightKg')
        ? _decimalError(
            _weightController.text,
            LoggingCatalog.field('weightKg')!,
          )
        : null;
    final medicineError = _editedFields.contains('medicineName')
        ? _lengthError(
            _medicineController.text,
            DailyLogValidator.medicineNameMaxLength,
          )
        : null;
    final notesError = _editedFields.contains('notes')
        ? _lengthError(
            _notesController.text,
            DailyLogValidator.notesMaxLength,
          )
        : null;

    setState(() {
      _temperatureError = temperatureError;
      _weightError = weightError;
      _medicineError = medicineError;
      _notesError = notesError;
    });
    return temperatureError == null &&
        weightError == null &&
        medicineError == null &&
        notesError == null;
  }

  DailyLog _draftFor(DateTime selectedDate) {
    var draft = (_loadedLog ?? DailyLog(date: selectedDate))
        .copyWith(date: selectedDate);

    DailyLog write(String fieldId, Object? value) =>
        LoggingCatalog.field(fieldId)!.binding.write(draft, value);

    if (_editedFields.contains('flow')) draft = write('flow', _flow);
    if (_editedFields.contains('mood')) draft = write('mood', _mood);
    if (_editedFields.contains('symptoms')) {
      draft = draft.copyWith(symptoms: List<String>.of(_symptoms));
    }
    if (_editedFields.contains('painLevel')) {
      draft = write('painLevel', _painLevel);
    }
    if (_editedFields.contains('discharge')) {
      draft = write('discharge', _discharge);
    }
    if (_editedFields.contains('cervicalMucus')) {
      draft = write('cervicalMucus', _cervicalMucus);
    }
    if (_editedFields.contains('cervicalPosition')) {
      draft = write('cervicalPosition', _cervicalPosition);
    }
    if (_editedFields.contains('cervicalFirmness')) {
      draft = write('cervicalFirmness', _cervicalFirmness);
    }
    if (_editedFields.contains('cervicalOpening')) {
      draft = write('cervicalOpening', _cervicalOpening);
    }
    if (_editedFields.contains('temperatureCelsius')) {
      draft = write(
        'temperatureCelsius',
        _decimalValue(_temperatureController),
      );
    }
    if (_editedFields.contains('weightKg')) {
      draft = write('weightKg', _decimalValue(_weightController));
    }
    if (_editedFields.contains('sleepHours')) {
      draft = write('sleepHours', _sleepHours);
    }
    if (_editedFields.contains('waterMl')) {
      draft = write('waterMl', _waterMl);
    }
    if (_editedFields.contains('medicineTaken')) {
      draft = write('medicineTaken', _medicineTaken);
    }
    if (_editedFields.contains('medicineName')) {
      draft = write('medicineName', _medicineController.text);
    }
    if (_editedFields.contains('notes')) {
      draft = write('notes', _notesController.text);
    }
    return draft;
  }

  Future<void> _save(DateTime selectedDate) async {
    if (_busy) return;
    if (!_validateEditedInputs()) {
      showAppToast(
        context,
        message: 'Check the highlighted fields. Nothing was saved.',
        kind: ToastKind.error,
      );
      return;
    }

    final draft = _draftFor(selectedDate);
    setState(() => _saving = true);

    try {
      await ref.read(cycleTrackerControllerProvider.notifier).saveLog(draft);

      if (!mounted) return;
      setState(() {
        _saving = false;
        _dirty = false;
        _editedFields.clear();
        _loadedLog = draft;
      });
      showAppToast(context, message: 'Log saved');
    } on InvalidDailyLogException catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      final issue = error.issues.first;
      final label = LoggingCatalog.field(issue.field)?.label ?? issue.field;
      showAppToast(
        context,
        message: '$label ${issue.message}. Nothing was saved.',
        kind: ToastKind.error,
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      showAppToast(
        context,
        message: 'Could not save this entry. Nothing was lost — try again.',
        kind: ToastKind.error,
        action: SnackBarAction(
          label: 'Retry',
          onPressed: () => _save(selectedDate),
        ),
      );
    }
  }

  Future<void> _deleteLog(DateTime selectedDate) async {
    if (_busy) return;

    final confirmed = await confirmAction(
      context,
      title: 'Delete this entry?',
      message: 'Everything recorded for '
          '${DateFormat.MMMMd().format(selectedDate)} will be removed.',
    );
    if (!confirmed || !mounted) return;

    setState(() => _deleting = true);
    try {
      await ref
          .read(cycleTrackerControllerProvider.notifier)
          .deleteLog(selectedDate);
      if (!mounted) return;
      setState(() {
        _deleting = false;
        _loadedDate = null;
      });
      showAppToast(context, message: 'Entry deleted', kind: ToastKind.info);
    } catch (_) {
      if (!mounted) return;
      setState(() => _deleting = false);
      showAppToast(
        context,
        message: 'Could not delete this entry. Try again in a moment.',
        kind: ToastKind.error,
      );
    }
  }
}

// ─── Date context ────────────────────────────────────────────────────────────

/// The day being edited: named, steppable, pickable, and — where the type size
/// allows it — surrounded by its week.
class _DateHeader extends StatelessWidget {
  const _DateHeader({
    required this.date,
    required this.hasEntry,
    required this.dayStatus,
    required this.onPick,
    required this.onPrevious,
    required this.onNext,
    required this.statusFor,
    required this.hasLogFor,
    required this.onSelected,
  });

  final DateTime date;
  final bool hasEntry;

  /// Where this day sits in the cycle, so the form is answered in context
  /// rather than in a vacuum.
  final DayStatus dayStatus;

  final VoidCallback onPick;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final DayStatus Function(DateTime day) statusFor;
  final bool Function(DateTime day) hasLogFor;
  final ValueChanged<DateTime> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final today = DateTime.now();
    final relative = isSameDate(date, today)
        ? 'Today'
        : isSameDate(date, _shiftDays(today, -1))
            ? 'Yesterday'
            : isSameDate(date, _shiftDays(today, 1))
                ? 'Tomorrow'
                : DateFormat('EEEE').format(date);
    final fullDate = DateFormat.yMMMMd().format(date);
    final entryLabel = hasEntry ? 'Entry saved' : 'No entry yet';
    final cycle = _cycleBadge(context, dayStatus);
    final spokenStatus =
        cycle == null ? entryLabel : '$entryLabel, ${cycle.label}';

    // The strip is a shortcut, not the only way in. At very large type it
    // cannot stay legible inside a 52dp column, so it steps aside and the
    // arrows plus the picker carry the same job.
    final showStrip = _textScaleOf(context) <= 1.3;

    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Previous day',
                onPressed: onPrevious,
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              Expanded(
                child: Pressable(
                  onTap: onPick,
                  semanticLabel: '$relative, $fullDate',
                  semanticValue: spokenStatus,
                  semanticHint: 'Change the day you are logging',
                  excludeChildSemantics: true,
                  scale: 0.98,
                  borderRadius: BorderRadius.circular(AppRadii.control),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: AppSpacing.xs,
                    ),
                    child: Column(
                      children: [
                        Text(
                          relative,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w900,
                            color: context.inkColor,
                          ),
                        ),
                        Text(
                          fullDate,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: context.mutedColor,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        // Wrapped rather than a row: at large type the two
                        // pills stack instead of squeezing each other into
                        // ellipses.
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.xs,
                          children: [
                            _StatusPill(
                              icon: hasEntry
                                  ? Icons.check_circle_rounded
                                  : Icons.edit_calendar_rounded,
                              label: entryLabel,
                              tone: hasEntry
                                  ? AppColors.success
                                  : context.mutedColor,
                            ),
                            if (cycle != null)
                              _StatusPill(
                                icon: cycle.icon,
                                label: cycle.label,
                                tone: cycle.tone,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Next day',
                onPressed: onNext,
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
          if (showStrip) ...[
            Divider(height: AppSpacing.lg, color: context.lineColor),
            WeekStrip(
              selectedDate: date,
              statusFor: statusFor,
              hasLogFor: hasLogFor,
              onSelected: onSelected,
            ),
          ],
        ],
      ),
    );
  }
}

/// Where the selected day sits in the cycle, as a label, a glyph and a hue.
///
/// Null on an ordinary day: a pill that says "nothing in particular" is noise.
/// The phase hues come from [PhaseColors] so this badge reads the same as the
/// calendar the user already learned, and the glyph carries the same meaning
/// for anyone who can't use the colour.
({String label, IconData icon, Color tone})? _cycleBadge(
  BuildContext context,
  DayStatus status,
) {
  final phases = PhaseColors.of(context);

  return switch (status) {
    DayStatus.period => (
        label: 'Period day',
        icon: Icons.water_drop_rounded,
        tone: phases.period.fill,
      ),
    DayStatus.predictedPeriod => (
        label: 'Period expected',
        icon: Icons.water_drop_outlined,
        tone: phases.predicted.fill,
      ),
    DayStatus.fertile => (
        label: 'Fertile window',
        icon: Icons.spa_rounded,
        tone: phases.fertile.fill,
      ),
    DayStatus.ovulation => (
        label: 'Ovulation',
        icon: Icons.auto_awesome_rounded,
        tone: phases.ovulation.fill,
      ),
    // "Before period" rather than the clinical acronym: it says the same thing
    // without diagnosing anyone.
    DayStatus.pms => (
        label: 'Before period',
        icon: Icons.nights_stay_rounded,
        tone: phases.luteal().fill,
      ),
    DayStatus.normal => null,
  };
}

/// Small tinted label. The tone only accents the glyph and the fill — the text
/// stays at full contrast so the pill is legible with the colour ignored.
class _StatusPill extends StatelessWidget {
  const _StatusPill({
    required this.icon,
    required this.label,
    required this.tone,
  });

  final IconData icon;
  final String label;
  final Color tone;

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    final glyph = dark
        ? Color.lerp(tone, Colors.white, 0.24)!
        : Color.lerp(tone, AppColors.ink, 0.30)!;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: tone.withOpacity(dark ? 0.22 : 0.11),
        borderRadius: BorderRadius.circular(AppRadii.pill),
        border: Border.all(
          color: tone.withOpacity(dark ? 0.42 : 0.30),
          width: AppStrokes.hairline,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: glyph),
          const SizedBox(width: AppSpacing.xs),
          // Flexible so a long label wraps inside the pill instead of pushing
          // past it at large text sizes.
          Flexible(
            child: Text(
              label,
              maxLines: 2,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: context.inkColor,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Section chrome ──────────────────────────────────────────────────────────

/// Shared heading: icon tile, title, and one supporting line. Used open and
/// collapsed so every group on the screen reads the same way.
class _SectionHeading extends StatelessWidget {
  const _SectionHeading({
    required this.icon,
    required this.title,
    this.detail,
    this.accent,
    this.emphasizeDetail = false,
    this.isHeader = false,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final String? detail;
  final Color? accent;

  /// Set when [detail] is real content rather than a prompt, so it reads as
  /// data through weight and colour rather than colour alone.
  final bool emphasizeDetail;

  final bool isHeader;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final titleText = Text(
      title,
      style: theme.textTheme.titleMedium?.copyWith(
        fontWeight: FontWeight.w900,
        color: context.inkColor,
      ),
    );

    return Row(
      children: [
        _IconTile(icon: icon, tone: accent ?? context.accentColor),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (isHeader)
                Semantics(header: true, child: titleText)
              else
                titleText,
              if (detail != null) ...[
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  detail!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight:
                        emphasizeDetail ? FontWeight.w800 : FontWeight.w600,
                    color:
                        emphasizeDetail ? context.inkColor : context.mutedColor,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

class _IconTile extends StatelessWidget {
  const _IconTile({required this.icon, required this.tone});

  final IconData icon;
  final Color tone;

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    // The raw phase fills are pretty but several are too light to read as a
    // glyph. Pulled toward the surrounding text colour, the way PhaseColors
    // derives its own text role.
    final glyph = dark
        ? Color.lerp(tone, Colors.white, 0.24)!
        : Color.lerp(tone, AppColors.ink, 0.30)!;

    return Container(
      width: AppSpacing.huge,
      height: AppSpacing.huge,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: tone.withOpacity(dark ? 0.24 : 0.13),
        borderRadius: BorderRadius.circular(AppRadii.control),
      ),
      child: Icon(icon, size: 20, color: glyph),
    );
  }
}

/// Section that starts closed and shows a summary of its contents when it has
/// any, so the user can see what's inside without opening it.
class _CollapsibleSection extends StatefulWidget {
  const _CollapsibleSection({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.child,
    this.accent,
    this.summary,
    this.initiallyExpanded = false,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Widget child;
  final Color? accent;
  final bool initiallyExpanded;

  /// Rendered in place of [subtitle] when the section holds data.
  final String? summary;

  @override
  State<_CollapsibleSection> createState() => _CollapsibleSectionState();
}

class _CollapsibleSectionState extends State<_CollapsibleSection> {
  late bool _open;

  @override
  void initState() {
    super.initState();
    _open = widget.initiallyExpanded;
  }

  @override
  Widget build(BuildContext context) {
    final motion = Motion.of(context);
    final hasData = widget.summary != null;

    return AppCard(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      padding: AppInsets.compactCard,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MergeSemantics(
            child: Semantics(
              header: true,
              child: Pressable(
                onTap: () {
                  Haptics.selection();
                  setState(() => _open = !_open);
                },
                haptic: false,
                semanticLabel: widget.title,
                semanticValue: [
                  _open ? 'Expanded' : 'Collapsed',
                  if (widget.summary != null) widget.summary!,
                ].join(', '),
                semanticHint: _open ? 'Collapse section' : 'Expand section',
                excludeChildSemantics: true,
                scale: 0.99,
                borderRadius: BorderRadius.circular(AppRadii.control),
                child: _SectionHeading(
                  icon: widget.icon,
                  title: widget.title,
                  accent: widget.accent,
                  detail: widget.summary ?? widget.subtitle,
                  emphasizeDetail: hasData,
                  // Rotates rather than swapping icons, so the control reads
                  // as one object turning instead of two states flickering.
                  trailing: AnimatedRotation(
                    turns: _open ? 0.5 : 0,
                    duration: motion(AppDurations.normal),
                    curve: AppCurves.out,
                    child: Icon(
                      Icons.expand_more_rounded,
                      color: context.mutedColor,
                    ),
                  ),
                ),
              ),
            ),
          ),
          AnimatedSize(
            duration: motion(AppDurations.normal),
            curve: AppCurves.out,
            alignment: Alignment.topCenter,
            child: AnimatedSwitcher(
              duration: motion(AppDurations.normal),
              switchInCurve: AppCurves.fade,
              switchOutCurve: AppCurves.fade,
              transitionBuilder: (child, animation) =>
                  FadeTransition(opacity: animation, child: child),
              child: _open
                  ? Padding(
                      key: const ValueKey('expanded'),
                      padding: const EdgeInsets.only(top: AppSpacing.lg),
                      child: widget.child,
                    )
                  : const SizedBox(
                      key: ValueKey('collapsed'),
                      width: double.infinity,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Option controls ─────────────────────────────────────────────────────────

/// One wrapping grid of chips, sized to whatever it holds. The animation is
/// what makes "See all" feel like a reveal instead of a page jump.
class _ChipGrid extends StatelessWidget {
  const _ChipGrid({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final motion = Motion.of(context);

    return AnimatedSize(
      duration: motion(AppDurations.fast),
      curve: AppCurves.out,
      alignment: Alignment.topCenter,
      child: Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        children: children,
      ),
    );
  }
}

class _FieldHeading extends StatelessWidget {
  const _FieldHeading({required this.label, this.detail, this.icon});

  final String label;
  final String? detail;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Semantics(
      header: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null) ...[
            ExcludeSemantics(
              child: Icon(icon, size: 18, color: context.mutedColor),
            ),
            const SizedBox(width: AppSpacing.sm),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: text.labelLarge?.copyWith(
                    color: context.inkColor,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (detail != null) ...[
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    detail!,
                    style: text.bodySmall?.copyWith(
                      color: context.mutedColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SymptomPartition extends StatelessWidget {
  const _SymptomPartition({
    required this.field,
    required this.selected,
    required this.onChanged,
  });

  final LogField field;
  final List<String> selected;
  final void Function(String value, bool selected) onChanged;

  @override
  Widget build(BuildContext context) {
    final options = _implementedOptions(field);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _FieldHeading(
          label: field.label,
          icon: _catalogIcon(field.icon),
        ),
        const SizedBox(height: AppSpacing.sm),
        LogTileGrid(
          children: [
            for (final option in options)
              LogTile(
                icon: _catalogIcon(option.icon),
                label: option.label,
                selected: selected.contains(option.value),
                onTap: () => onChanged(
                  option.value as String,
                  !selected.contains(option.value),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _ChoiceWrap extends StatelessWidget {
  const _ChoiceWrap({
    required this.field,
    required this.selected,
    required this.onSelected,
  });

  final LogField field;
  final Object? selected;
  final ValueChanged<Object?> onSelected;

  @override
  Widget build(BuildContext context) {
    final options = _implementedOptions(field);
    final supported = options.any((option) => option.value == selected);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _FieldHeading(
          label: field.label,
          detail: field.note,
          icon: _catalogIcon(field.icon),
        ),
        const SizedBox(height: AppSpacing.sm),
        _ChipGrid(
          children: [
            for (final option in options)
              SelectableChip(
                label: option.label,
                icon: _catalogIcon(option.icon),
                selected: selected == option.value,
                onSelected: (isSelected) =>
                    onSelected(isSelected ? option.value : null),
              ),
          ],
        ),
        if (selected != null && !supported) ...[
          const SizedBox(height: AppSpacing.md),
          _RetainedValue(
            fieldLabel: field.label,
            value: selected.toString(),
            onRemove: () => onSelected(null),
          ),
        ],
      ],
    );
  }
}

class _RetainedValue extends StatelessWidget {
  const _RetainedValue({
    required this.fieldLabel,
    required this.value,
    required this.onRemove,
  });

  final String fieldLabel;
  final String value;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      label: '$fieldLabel saved value $value',
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: context.accentColor.withOpacity(context.isDark ? 0.16 : 0.07),
          borderRadius: BorderRadius.circular(AppRadii.control),
          border: Border.all(color: context.lineColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Saved value: $value',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: context.inkColor,
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              'This imported or older option is not currently available. It '
              'will stay unchanged unless you remove or replace it.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: context.mutedColor,
                  ),
            ),
            const SizedBox(height: AppSpacing.sm),
            _ActionChip(
              label: 'Remove saved value',
              semanticLabel: 'Remove saved $fieldLabel value $value',
              icon: AppIcons.close,
              onTap: onRemove,
            ),
          ],
        ),
      ),
    );
  }
}

class _NullableFieldActions extends StatelessWidget {
  const _NullableFieldActions({
    required this.field,
    required this.hasValue,
    required this.isZero,
    required this.onRecordZero,
    required this.onClear,
  });

  final LogField field;
  final bool hasValue;
  final bool isZero;
  final VoidCallback onRecordZero;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (field.hint != null) ...[
          Text(
            field.hint!,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: context.mutedColor,
                ),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            SelectableChip(
              label: 'Record 0 ${field.unit}',
              icon: AppIcons.circle,
              selected: isZero,
              onSelected: (selected) =>
                  selected ? onRecordZero() : onClear(),
            ),
            if (hasValue)
              _ActionChip(
                label: 'Clear',
                semanticLabel: 'Clear ${field.label}; leave it not recorded',
                icon: AppIcons.close,
                onTap: onClear,
              ),
          ],
        ),
      ],
    );
  }
}

/// Chip-shaped secondary action — "See all", "Show fewer", "Add your own".
///
/// Shares [SelectableChip]'s geometry so it lines up in the same grid, and
/// lives inside the wrap rather than in the section header: at 200% text it
/// reflows with the options instead of fighting the title for width.
class _ActionChip extends StatelessWidget {
  const _ActionChip({
    required this.label,
    required this.icon,
    required this.onTap,
    this.semanticLabel,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final tone = context.accentColor;
    final radius = BorderRadius.circular(AppRadii.pill);

    return Pressable(
      onTap: onTap,
      semanticLabel: semanticLabel ?? label,
      excludeChildSemantics: true,
      scale: 0.98,
      borderRadius: radius,
      child: Container(
        constraints: const BoxConstraints(minHeight: AppLayout.minTouchTarget),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          borderRadius: radius,
          border: Border.all(
            color: tone.withOpacity(0.55),
            width: AppStrokes.selected,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: tone),
            const SizedBox(width: AppSpacing.sm),
            Flexible(
              child: Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context)
                    .textTheme
                    .labelLarge
                    ?.copyWith(color: tone),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Metric controls ─────────────────────────────────────────────────────────

/// Two fields side by side, stacked when the width or the type size makes a
/// row unreadable rather than merely tight.
class _FieldPair extends StatelessWidget {
  const _FieldPair({required this.first, required this.second});

  final Widget first;
  final Widget second;

  @override
  Widget build(BuildContext context) {
    final largeText = _textScaleOf(context) > 1.2;

    return LayoutBuilder(
      builder: (context, constraints) {
        if (largeText || constraints.maxWidth < 260) {
          return Column(
            children: [
              first,
              const SizedBox(height: AppSpacing.md),
              second,
            ],
          );
        }
        return Row(
          children: [
            Expanded(child: first),
            const SizedBox(width: AppSpacing.md),
            Expanded(child: second),
          ],
        );
      },
    );
  }
}

class _StepperRow extends StatelessWidget {
  const _StepperRow({
    required this.label,
    required this.value,
    required this.semanticValue,
    required this.onIncrease,
    this.onDecrease,
    this.caption,
  });

  static const double _valueWidth = AppSpacing.huge * 2;

  final String label;
  final String value;

  /// Spelled-out reading for assistive tech: "6.5 hours", not "6.5h".
  final String semanticValue;

  final String? caption;
  final VoidCallback? onIncrease;
  final VoidCallback? onDecrease;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final largeText = _textScaleOf(context) > 1.2;

    final labelBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w800,
            color: context.inkColor,
          ),
        ),
        if (caption != null)
          Text(
            caption!,
            style: theme.textTheme.bodySmall?.copyWith(
              color: context.mutedColor,
            ),
          ),
      ],
    );

    final valueText = Text(
      value,
      textAlign: TextAlign.center,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: theme.textTheme.titleSmall?.copyWith(
        fontWeight: FontWeight.w900,
        color: context.inkColor,
      ),
    );

    final decrease = _StepButton(
      icon: Icons.remove_rounded,
      semanticLabel: 'Decrease $label',
      onTap: onDecrease,
    );
    final increase = _StepButton(
      icon: Icons.add_rounded,
      semanticLabel: 'Increase $label',
      onTap: onIncrease,
    );

    return Semantics(
      container: true,
      label: label,
      value: semanticValue,
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (largeText || constraints.maxWidth < 260) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                labelBlock,
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    decrease,
                    Expanded(child: valueText),
                    increase,
                  ],
                ),
              ],
            );
          }

          // Flat row on purpose: every child is either flexible or a fixed
          // width, so nothing can overflow at 320dp.
          return Row(
            children: [
              Expanded(child: labelBlock),
              decrease,
              SizedBox(width: _valueWidth, child: valueText),
              increase,
            ],
          );
        },
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({
    required this.icon,
    required this.semanticLabel,
    required this.onTap,
  });

  final IconData icon;
  final String semanticLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;

    return Pressable(
      onTap: enabled
          ? () {
              Haptics.selection();
              onTap!();
            }
          : null,
      haptic: false,
      enabled: enabled,
      semanticLabel: semanticLabel,
      excludeChildSemantics: true,
      scale: 0.98,
      borderRadius: BorderRadius.circular(AppRadii.pill),
      child: Center(
        child: Container(
          width: AppSpacing.huge,
          height: AppSpacing.huge,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: enabled
                ? context.accentColor.withOpacity(context.isDark ? 0.22 : 0.11)
                : context.lineColor.withOpacity(0.4),
            shape: BoxShape.circle,
          ),
          child: Icon(
            icon,
            size: 20,
            color: enabled ? context.accentColor : context.subtleColor,
          ),
        ),
      ),
    );
  }
}

class _DecimalTextInputFormatter extends TextInputFormatter {
  const _DecimalTextInputFormatter();

  static final _valid = RegExp(r'^\d*(?:[\.,]\d*)?$');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) =>
      newValue.text.isEmpty || _valid.hasMatch(newValue.text)
          ? newValue
          : oldValue;
}

class _NumberField extends StatelessWidget {
  const _NumberField({
    required this.controller,
    required this.field,
    required this.onChanged,
    this.errorText,
  });

  final TextEditingController controller;
  final LogField field;
  final String? errorText;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      onChanged: (_) => onChanged(),
      inputFormatters: const [_DecimalTextInputFormatter()],
      decoration: InputDecoration(
        labelText: '${field.label} (${field.unit})',
        helperText: field.hint,
        errorText: errorText,
        errorMaxLines: 3,
      ),
    );
  }
}

// ─── Save ────────────────────────────────────────────────────────────────────

/// Persistent save affordance. On a form this long, a button at the bottom of
/// the scroll is a button most people never reach.
class _SaveBar extends StatelessWidget {
  const _SaveBar({
    required this.dirty,
    required this.enabled,
    required this.saving,
    required this.existing,
    required this.onSave,
  });

  /// Whether anything is waiting to be committed. Separate from [enabled],
  /// which also accounts for a write already being in flight.
  final bool dirty;

  final bool enabled;
  final bool saving;
  final bool existing;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final motion = Motion.of(context);
    // Dropped outright at very large type: the button matters more than the
    // commentary, and it has to stay on screen.
    final showNote = (dirty || saving) && _textScaleOf(context) <= 1.5;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.cardColor,
        border: Border(
          top: BorderSide(
            color: context.lineColor.withOpacity(context.isDark ? 0.82 : 0.72),
            width: AppStrokes.hairline,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(context.isDark ? 0.32 : 0.05),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final gutter = AppLayout.pageGutterFor(constraints.maxWidth);

            return Padding(
              padding: EdgeInsets.fromLTRB(
                gutter,
                AppSpacing.md,
                gutter,
                AppSpacing.md,
              ),
              // heightFactor is load-bearing, not styling. Scaffold lays the
              // bottom bar out with maxHeight = the whole screen, and a plain
              // Center takes constraints.biggest — so this bar claimed the
              // entire viewport, painted its card fill over the page, and left
              // the body zero height. A lazy ListView given no height builds
              // no children, which is why the form rendered as a blank screen
              // with one centred button. heightFactor: 1 sizes the bar to its
              // child instead.
              child: Center(
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: AppLayout.maxContentWidth,
                  ),
                  // The bar grows into the status line rather than snapping to
                  // a new height under the user's thumb.
                  child: AnimatedSize(
                    duration: motion(AppDurations.fast),
                    curve: AppCurves.out,
                    alignment: Alignment.bottomCenter,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Only shown when there is something to say. A resting
                        // bar is one button, and at very large type the line is
                        // dropped entirely rather than pushing the button off
                        // the bottom of the screen.
                        if (showNote)
                          Padding(
                            padding: const EdgeInsets.only(
                              bottom: AppSpacing.sm,
                            ),
                            child: _PendingChangesNote(saving: saving),
                          ),
                        PrimaryButton(
                          label: !enabled && existing
                              ? 'Saved'
                              : existing
                                  ? 'Update log'
                                  : 'Save log',
                          icon: Icons.check_rounded,
                          loading: saving,
                          onPressed: enabled ? onSave : null,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// One line above the save button, for the two moments the bar has something
/// to say: work is pending, or work is being written.
///
/// Announced on appearance rather than left as decoration — unsaved state is
/// the only thing on this screen that can actually be lost, so it should not
/// depend on noticing a colour change at the bottom of the viewport.
class _PendingChangesNote extends StatelessWidget {
  const _PendingChangesNote({required this.saving});

  final bool saving;

  @override
  Widget build(BuildContext context) {
    final label = saving ? 'Saving your changes' : 'Unsaved changes';
    final tone = context.accentColor;

    return Semantics(
      liveRegion: true,
      label: label,
      excludeSemantics: true,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            saving ? Icons.sync_rounded : Icons.edit_rounded,
            size: 14,
            color: tone,
          ),
          const SizedBox(width: AppSpacing.xs),
          Flexible(
            child: Text(
              label,
              maxLines: 2,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: tone,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}
