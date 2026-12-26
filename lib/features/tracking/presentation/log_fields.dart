import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/services/haptics.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/units.dart';
import '../../../widgets/widgets.dart';
import '../domain/cycle_models.dart';
import '../domain/daily_log_validator.dart';
import '../domain/log_edit.dart';
import '../domain/logging_catalog.dart';
import '../domain/logging_catalog_groups.dart';
import '../domain/tracking_options.dart';
import 'log_tiles.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Log field controls
//
// One control per LogFieldKind. Each reads the day through the field's
// catalogue binding and answers with [LogEdit]s, never with a changed day.
//
// Three states stay distinct everywhere:
//   • not logged: nothing selected, an empty input. Never a zero or a "no".
//   • none / zero / false: a selected option ("None", "No pain") or a 0.
//   • unknown: a selected "Not sure", also a recorded answer.
// ─────────────────────────────────────────────────────────────────────────────

/// Says why a value was refused. Nothing that was recorded is lost by it.
void showLogIssue(BuildContext context, DailyLogIssue issue) => showAppToast(
  context,
  message: logIssueText(issue),
  kind: ToastKind.warning,
);

String logIssueText(DailyLogIssue issue) => issue.field == 'mood'
    ? 'A day holds up to ${DailyLogValidator.maxMoods} moods. Remove one first.'
    : '${issue.message[0].toUpperCase()}${issue.message.substring(1)}. '
          'The rest is saved.';

/// "Steady" needs its field to make sense on its own; "Walking" does not.
String logPickName(LogPick pick) => _needsLabel.contains(pick.field.id)
    ? '${logFieldLabel(pick.field)}: ${pick.option.label}'
    : pick.option.label;

typedef LogEditCallback = void Function(List<LogEdit> edits);

/// Number of recorded observations [field] holds on [log], counted the same
/// way as `DailyLog.observationCount`: one per value, one per selected item.
int logFieldCount(LogField field, DailyLog log) {
  final value = field.binding.read(log);
  if (value == null) return 0;
  if (value is List) return value.length;
  return 1;
}

int logGroupCount(LogGroup group, DailyLog log) =>
    group.fields.fold(0, (sum, field) => sum + logFieldCount(field, log));

String _canon(LogField field, String value) =>
    canonicalOption(field.jsonKey, value);

bool _matches(LogField field, LogOption option, Object? stored) {
  if (stored == null) return false;
  if (stored is String) {
    return stored == option.value || _canon(field, stored) == option.label;
  }
  return stored == option.value;
}

/// Whether [option] is recorded for [field] on [log].
bool logOptionSelected(LogField field, LogOption option, DailyLog log) {
  final value = field.binding.read(log);
  if (value is List) {
    return value.any((item) => _matches(field, option, item));
  }
  return _matches(field, option, value);
}

/// Stored values that match no catalogue option (older or hand-entered
/// records). They are offered as their own selected options so nothing stored
/// becomes unreadable.
List<LogOption> legacyLogOptions(LogField field, DailyLog log) {
  final value = field.binding.read(log);
  final values = value is List ? value : [value];
  return [
    for (final item in values)
      if (item is String &&
          !field.options.any((option) => _matches(field, option, item)))
        LogOption(value: item, label: item, icon: 'tag', implemented: true),
  ];
}

/// What tapping [option] should record on [log].
LogEdit logOptionEdit(LogField field, LogOption option, DailyLog log) {
  final selected = logOptionSelected(field, option, log);
  return field.kind == LogFieldKind.multi
      ? LogEdit.toggle(field, option.value as String, on: !selected)
      // Tapping the recorded answer again leaves the field not logged.
      : LogEdit.set(field, selected ? null : option.value);
}

/// Whether [field] holds symptoms, which can say how strong they were.
bool hasLogStrength(LogField field) =>
    field.jsonKey == 'symptoms' && field.kind == LogFieldKind.multi;

/// The strength recorded for [option], 1 to 3. Null when it is not recorded or
/// nothing was said about it.
int? logOptionLevel(LogField field, LogOption option, DailyLog log) {
  if (!hasLogStrength(field)) return null;
  for (final MapEntry(:key, :value) in log.symptomLevels.entries) {
    if (_canon(field, key) == option.label) return value;
  }
  return null;
}

/// What tapping [pick] records: a symptom steps from recorded to light, medium,
/// strong and off; anything else goes on and off.
List<LogEdit> logOptionEdits(LogPick pick, DailyLog log) {
  if (!hasLogStrength(pick.field)) {
    return [logOptionEdit(pick.field, pick.option, log)];
  }
  if (!logOptionSelected(pick.field, pick.option, log)) {
    return logSwitchEdits(pick, on: true);
  }
  final level = logOptionLevel(pick.field, pick.option, log) ?? 0;
  return level == 3
      ? logSwitchEdits(pick, on: false)
      : [LogEdit.level(pick.field, pick.option.value as String, level + 1)];
}

/// Puts one option of a list on or off. A symptom starts without a strength,
/// even right after one that had it was taken off.
List<LogEdit> logSwitchEdits(LogPick pick, {required bool on}) {
  final item = pick.option.value as String;
  return [
    LogEdit.toggle(pick.field, item, on: on),
    if (hasLogStrength(pick.field)) LogEdit.level(pick.field, item, null),
  ];
}

/// Headings for the Log. The catalogue's own titles are sentences.
String logGroupTitle(LogGroup group) => switch (group.id) {
  'flow' => 'Flow',
  'mood' => 'Mood',
  'symptoms' => 'Symptoms',
  'pain' => 'Pain',
  'fertility' => 'Discharge and fertility signs',
  'body' => 'Temperature and weight',
  'rest' => 'Sleep, water and energy',
  'movement' => 'Movement and appetite',
  'intimacy' => 'Intimacy',
  'tests' => 'Tests',
  'medication' => 'Medicine and care',
  'personal' => 'Notes and tags',
  _ => group.title,
};

/// Plain names where the catalogue's label is a phrase.
String logFieldLabel(LogField field) => switch (field.id) {
  'energy' => 'Energy',
  'notes' => 'Notes',
  _ => field.label,
};

/// How one number is shown, typed and stepped in the person's units. Records
/// stay in the units of the catalogue.
class LogNumberSpec {
  LogNumberSpec(this.field, Units units)
    : symbol = switch (field.id) {
        'temperatureCelsius' => units.temperature.symbol,
        'weightKg' => units.weight.symbol,
        'waterMl' => units.volume.symbol,
        _ => field.unit ?? '',
      },
      toShown = switch (field.id) {
        'temperatureCelsius' => units.temperature.fromCelsius,
        'weightKg' => units.weight.fromKilograms,
        'waterMl' => units.volume.fromMillilitres,
        _ => _same,
      },
      toStored = switch (field.id) {
        'temperatureCelsius' => units.temperature.toCelsius,
        'weightKg' => units.weight.toKilograms,
        'waterMl' => (value) => units.volume.toMillilitres(value).toDouble(),
        _ => _same,
      },
      decimals = switch (field.id) {
        'temperatureCelsius' => 2,
        'weightKg' || 'heightCm' => 1,
        'sleepHours' => 2,
        _ => 0,
      },
      step = switch (field.id) {
        'temperatureCelsius' || 'weightKg' => 0.1,
        'heightCm' => 1,
        'sleepHours' => 0.5,
        'waterMl' => units.volume == VolumeUnit.ounces ? 8 : 250,
        _ => 5,
      };

  static double _same(double value) => value;

  final LogField field;
  final String symbol;
  final double Function(double value) toShown;
  final double Function(double value) toStored;
  final int decimals;
  final double step;

  /// Where the first press of "more" starts when nothing was recorded before.
  /// Null where any number would be a guess about someone's body.
  double? get start => switch (field.id) {
    'temperatureCelsius' => toShown(36.5),
    'sleepHours' => 8,
    'waterMl' => step,
    'exerciseMinutes' => 30,
    _ => null,
  };

  String write(num stored) =>
      _trim(toShown(stored.toDouble()).toStringAsFixed(decimals));

  String withUnit(num stored) => '${write(stored)} $symbol'.trim();

  String get rangeMessage {
    String edge(num? value) => write(value ?? 0);
    return 'Enter ${edge(field.min)} to ${edge(field.max)} $symbol. '
        'Not saved yet.';
  }

  static String _trim(String text) =>
      text.contains('.') ? text.replaceFirst(RegExp(r'\.?0+$'), '') : text;
}

/// A short, readable description of what [field] records on [log], or null
/// when it is not logged.
String? logFieldSummary(
  LogField field,
  DailyLog log, {
  Units units = const Units(),
}) {
  final value = field.binding.read(log);
  if (value == null) return null;
  switch (field.kind) {
    case LogFieldKind.scale:
      return value == 0 ? 'No pain' : 'Pain $value of ${field.max ?? 10}';
    case LogFieldKind.number:
      return '${logFieldLabel(field)} '
          '${LogNumberSpec(field, units).withUnit(value as num)}';
    case LogFieldKind.textarea:
      return 'Note added';
    case LogFieldKind.text:
      return '${field.label}: $value';
    case LogFieldKind.date:
      return null;
    case LogFieldKind.single:
    case LogFieldKind.multi:
    case LogFieldKind.custom:
      final text = [
        for (final item in value is List ? value : [value])
          symptomWithLevel(
            field.options
                    .where((option) => _matches(field, option, item))
                    .map((option) => option.label)
                    .firstOrNull ??
                '$item',
            hasLogStrength(field) ? log.symptomLevels[item] : null,
          ),
      ].join(', ');
      // "Negative" or "Medium" alone does not say of what.
      return _needsLabel.contains(field.id)
          ? '${logFieldLabel(field)}: $text'
          : text;
  }
}

const _needsLabel = {
  'cervicalPosition',
  'cervicalFirmness',
  'cervicalOpening',
  'sleepQuality',
  'energy',
  'appetite',
  'protection',
  'libido',
  'pregnancyTest',
  'ovulationTest',
};

String logGroupSummary(
  LogGroup group,
  DailyLog log, {
  Units units = const Units(),
}) {
  final parts = [
    for (final field in group.fields)
      ?logFieldSummary(field, log, units: units),
  ];
  return parts.isEmpty ? 'Nothing recorded' : parts.join(' · ');
}

TextStyle logNoteStyle(BuildContext context) => AppTextStyles.body(
  fontSize: 13,
  height: 1.45,
).copyWith(color: context.mutedColor);

/// Field label, with a way to clear it where the control under it has none.
/// Nothing is said while it is empty: an empty field already looks empty, and a
/// screen reader hears it.
class LogFieldHeading extends StatelessWidget {
  const LogFieldHeading({
    super.key,
    required this.label,
    required this.logged,
    this.onClear,
  });

  final String label;
  final bool logged;

  /// Null where tapping the answer again clears it.
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(
      minHeight: onClear == null ? 36 : AppLayout.minTouchTarget,
    ),
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            label: logged ? label : '$label, not logged',
            excludeSemantics: true,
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
        if (logged && onClear != null)
          TextButton(
            onPressed: onClear,
            child: Text('Clear', semanticsLabel: 'Clear $label'),
          ),
      ],
    ),
  );
}

class LogFieldError extends StatelessWidget {
  const LogFieldError({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final color = AccentRoles.dangerText(Theme.of(context).brightness);
    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.only(top: AppSpacing.sm),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(AppIcons.warning, size: 14, color: color),
            const SizedBox(width: AppSpacing.xs),
            Expanded(
              child: Text(
                message,
                style: AppTextStyles.body(
                  fontSize: 12,
                  height: 1.4,
                ).copyWith(color: color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One question and its answers, all in sight: a few short ones side by side in
/// one control, any others as pills that wrap.
class LogChoiceField extends StatelessWidget {
  const LogChoiceField({
    super.key,
    required this.field,
    required this.log,
    required this.onEdit,
    this.showHeading = true,
  });

  final LogField field;
  final DailyLog log;
  final LogEditCallback onEdit;
  final bool showHeading;

  /// Two to four answers of one word fit side by side. At large text they would
  /// have to shrink, so they wrap instead.
  static bool fitsOneRow(BuildContext context, LogField field, double width) {
    final options = field.options;
    if (field.kind != LogFieldKind.single ||
        options.length < 2 ||
        options.length > 4) {
      return false;
    }
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final longest = options
        .map((option) => option.label.length)
        .reduce((a, b) => a > b ? a : b);
    return longest * 7.6 * scale + 18 <= width / options.length;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final label = logFieldLabel(field);
      final legacy = legacyLogOptions(field, log);
      final row =
          legacy.isEmpty && fitsOneRow(context, field, constraints.maxWidth);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showHeading)
            LogFieldHeading(
              label: label,
              logged: field.binding.isLogged(log),
              onClear: row ? () => onEdit([LogEdit.set(field, null)]) : null,
            ),
          if (row)
            SegmentedTabs<Object?>(
              key: ValueKey('log-choice-${field.id}'),
              semanticLabel: label,
              segments: [
                for (final option in field.options)
                  SegmentOption(value: option.value, label: option.label),
              ],
              value: field.binding.read(log),
              onChanged: (value) => onEdit([LogEdit.set(field, value)]),
            )
          else
            LogWrap(
              children: [
                for (final option in [...field.options, ...legacy])
                  LogPill(
                    key: ValueKey('log-option-${field.id}-${option.label}'),
                    pick: LogPick(field, option),
                    log: log,
                    onEdit: onEdit,
                  ),
              ],
            ),
        ],
      );
    },
  );
}

/// Pain from 0 to 10 on a slider. Nothing recorded and "no pain" are told
/// apart by the words and by the "No pain" button, which records a 0.
class LogScaleField extends StatelessWidget {
  const LogScaleField({
    super.key,
    required this.field,
    required this.log,
    required this.onEdit,
  });

  final LogField field;
  final DailyLog log;
  final LogEditCallback onEdit;

  static String word(int level) => switch (level) {
    0 => 'No pain',
    <= 3 => 'Mild',
    <= 6 => 'Moderate',
    <= 8 => 'Severe',
    _ => 'Very severe',
  };

  @override
  Widget build(BuildContext context) {
    final level = field.binding.read(log) as int?;
    final max = (field.max ?? 10).toInt();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          children: [
            ExcludeSemantics(
              child: Text.rich(
                TextSpan(
                  text: level == null ? 'How strong?' : word(level),
                  style: AppTextStyles.body(
                    fontSize: 17,
                    height: 1.3,
                    fontWeight: FontWeight.w600,
                  ).copyWith(color: context.inkColor),
                  children: [
                    if (level != null && level > 0)
                      TextSpan(
                        text: '  $level of $max',
                        style: AppTextStyles.body(
                          fontSize: 14,
                        ).copyWith(color: context.mutedColor),
                      ),
                  ],
                ),
              ),
            ),
            if (level == null)
              ItemPill(
                key: ValueKey('log-option-${field.id}-0'),
                label: 'No pain',
                icon: AppIcons.moodHappy,
                tone: logFieldTone(field),
                semanticHint: 'Tap to record',
                onTap: () => onEdit([LogEdit.set(field, 0)]),
              )
            else
              TextButton(
                onPressed: () => onEdit([LogEdit.set(field, null)]),
                child: Text('Clear', semanticsLabel: 'Clear ${field.label}'),
              ),
          ],
        ),
        GlassSlider(
          key: ValueKey('log-slider-${field.id}'),
          value: (level ?? 0).toDouble(),
          max: max.toDouble(),
          divisions: max,
          semanticLabel: field.label,
          semanticValue: (value) => level == null && value == 0
              ? 'Not logged'
              : '${value.round()} of $max, ${word(value.round())}',
          activeColor: level == null
              ? context.subtleColor
              : logFieldTone(field).of(context).border,
          onChanged: (value) => onEdit([LogEdit.set(field, value.round())]),
        ),
      ],
    );
  }
}

/// A number typed or stepped, in the person's units. An empty box is not
/// logged; a typed 0 is a recorded zero.
class LogNumberField extends StatefulWidget {
  const LogNumberField({
    super.key,
    required this.field,
    required this.log,
    required this.units,
    required this.onEdit,
    this.previous,
  });

  final LogField field;
  final DailyLog log;
  final Units units;
  final LogEditCallback onEdit;

  /// The last value recorded before this day. Steps start from it.
  final num? previous;

  @override
  State<LogNumberField> createState() => _LogNumberFieldState();
}

class _LogNumberFieldState extends State<LogNumberField> {
  late final _controller = TextEditingController(text: _written);
  final _focus = FocusNode();
  String? _error;

  LogNumberSpec get _spec => LogNumberSpec(widget.field, widget.units);
  num? get _stored => widget.field.binding.read(widget.log) as num?;
  String get _written {
    final stored = _stored;
    return stored == null ? '' : _spec.write(stored);
  }

  @override
  void didUpdateWidget(LogNumberField old) {
    super.didUpdateWidget(old);
    final changed =
        old.field.binding.read(old.log) != _stored || old.units != widget.units;
    // What is being typed is never rewritten under the cursor: "36." and
    // "36.50" already mean the value that is stored.
    if (!changed || (_error == null && _parse(_controller.text) == _stored)) {
      return;
    }
    _controller.text = _written;
    _error = null;
  }

  num? _parse(String text) {
    final typed = readNumber(text);
    if (typed == null) return null;
    final stored = _spec.toStored(typed);
    return _spec.decimals == 0 ? stored.round() : stored;
  }

  void _typed(String text) {
    if (text.trim().isEmpty) {
      setState(() => _error = null);
      widget.onEdit([LogEdit.set(widget.field, null)]);
      return;
    }
    final value = _parse(text);
    final field = widget.field;
    final error = value == null
        ? 'Enter a number.'
        : value < (field.min ?? 0) - 1e-6 ||
              value > (field.max ?? double.infinity) + 1e-6
        ? _spec.rangeMessage
        : null;
    setState(() => _error = error);
    // A number outside the range stays in the box as typed, and is not saved.
    if (error == null) widget.onEdit([LogEdit.set(field, value)]);
  }

  void _step(int direction) {
    final spec = _spec;
    final current = readNumber(_controller.text);
    final previous = widget.previous;
    final double next;
    if (current == null) {
      final start = previous == null || widget.field.id == 'waterMl'
          ? spec.start
          : spec.toShown(previous.toDouble());
      if (start == null) {
        _focus.requestFocus();
        return;
      }
      next = start;
    } else {
      next = current + direction * spec.step;
    }
    final low = spec.toShown((widget.field.min ?? 0).toDouble());
    final high = spec.toShown((widget.field.max ?? 9999).toDouble());
    Haptics.selection();
    final stored = spec.toStored(next.clamp(low, high));
    _controller.text = spec.write(stored);
    _typed(_controller.text);
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final spec = _spec;
    final name = logFieldLabel(widget.field);
    final previous = widget.previous;
    final empty = _controller.text.trim().isEmpty;
    // Already the largest thing on the sheet, so it grows less than the rest.
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            GlassIconButton(
              icon: AppIcons.minus,
              semanticLabel: 'Less, $name',
              size: 56,
              iconSize: 22,
              onTap: empty ? null : () => _step(-1),
            ),
            Expanded(
              child: Semantics(
                label: '$name, ${spec.symbol}${empty ? ', not logged' : ''}',
                child: TextField(
                  key: ValueKey('log-number-${widget.field.id}'),
                  controller: _controller,
                  focusNode: _focus,
                  textAlign: TextAlign.center,
                  keyboardType: TextInputType.numberWithOptions(
                    decimal: spec.decimals > 0,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp('[0-9.,]')),
                  ],
                  style: AppTextStyles.body(
                    fontSize:
                        scaler.scale(40) /
                        MediaQuery.textScalerOf(context).scale(1),
                    height: 1.2,
                    letterSpacing: -1,
                    fontWeight: FontWeight.w700,
                  ).copyWith(color: context.inkColor),
                  decoration: const InputDecoration(
                    isDense: true,
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    hintText: '–',
                    contentPadding: EdgeInsets.symmetric(vertical: 8),
                  ),
                  onChanged: _typed,
                ),
              ),
            ),
            GlassIconButton(
              icon: AppIcons.plus,
              semanticLabel: 'More, $name',
              size: 56,
              iconSize: 22,
              onTap: () => _step(1),
            ),
          ],
        ),
        ExcludeSemantics(
          child: Text(
            spec.symbol,
            textAlign: TextAlign.center,
            style: logNoteStyle(context).copyWith(fontSize: 15),
          ),
        ),
        if (_error != null) LogFieldError(message: _error!),
        const SizedBox(height: AppSpacing.sm),
        ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppLayout.minTouchTarget,
          ),
          child: Center(
            child: empty
                ? previous == null
                      ? const SizedBox.shrink()
                      : Text(
                          'Last ${spec.withUnit(previous)}',
                          style: logNoteStyle(context),
                        )
                : TextButton(
                    onPressed: () {
                      _controller.clear();
                      _typed('');
                    },
                    child: Text('Clear', semanticsLabel: 'Clear $name'),
                  ),
          ),
        ),
      ],
    );
  }
}

/// Free text and the note area. Blank text is not an observation.
class LogTextField extends StatefulWidget {
  const LogTextField({
    super.key,
    required this.field,
    required this.log,
    required this.onEdit,
    this.error,
  });

  final LogField field;
  final DailyLog log;
  final LogEditCallback onEdit;
  final String? error;

  @override
  State<LogTextField> createState() => _LogTextFieldState();
}

class _LogTextFieldState extends State<LogTextField> {
  late final _controller = TextEditingController(text: _stored);

  String get _stored =>
      (widget.field.binding.read(widget.log) as String?) ?? '';

  @override
  void didUpdateWidget(LogTextField old) {
    super.didUpdateWidget(old);
    final before = (old.field.binding.read(old.log) as String?) ?? '';
    // Only a change made somewhere else (an undo) rewrites the box.
    if (before != _stored && _stored.trim() != _controller.text.trim()) {
      _controller.text = _stored;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final area = widget.field.kind == LogFieldKind.textarea;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: ExcludeSemantics(
              child: Text(
                logFieldLabel(widget.field),
                style: AppTextStyles.body(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ).copyWith(color: context.inkColor),
              ),
            ),
          ),
          Semantics(
            label: logFieldLabel(widget.field),
            child: TextField(
              key: ValueKey('log-text-${widget.field.id}'),
              controller: _controller,
              minLines: area ? 3 : 1,
              maxLines: area ? 8 : 1,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(hintText: widget.field.placeholder),
              onChanged: (text) => widget.onEdit([
                LogEdit.set(widget.field, text.trim().isEmpty ? null : text),
              ]),
            ),
          ),
          if (widget.error != null) LogFieldError(message: widget.error!),
        ],
      ),
    );
  }
}

/// The person's own words for things: their saved list as chips, and a box to
/// add one. A tag stored on a day stays visible after it leaves the list.
class LogCustomTagsField extends StatefulWidget {
  const LogCustomTagsField({
    super.key,
    required this.field,
    required this.library,
    required this.log,
    required this.onEdit,
    required this.onAddToLibrary,
    required this.onRemoveFromLibrary,
  });

  final LogField field;
  final List<String> library;
  final DailyLog log;
  final LogEditCallback onEdit;
  final Future<void> Function(String tag) onAddToLibrary;
  final Future<void> Function(String tag) onRemoveFromLibrary;

  @override
  State<LogCustomTagsField> createState() => _LogCustomTagsFieldState();
}

class _LogCustomTagsFieldState extends State<LogCustomTagsField> {
  final _controller = TextEditingController();
  String? _error;
  bool _editing = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  List<String> get _selected => [
    ...?(widget.field.binding.read(widget.log) as List<String>?),
  ];

  Future<void> _add() async {
    final tag = _controller.text.trim();
    if (tag.isEmpty) {
      setState(() => _error = 'Type a word first.');
      return;
    }
    if (catalogueSymptomOptions.contains(canonicalOption('symptoms', tag))) {
      setState(() => _error = '“$tag” is already in Symptoms.');
      return;
    }
    final existing = [...widget.library, ..._selected].firstWhere(
      (item) => item.toLowerCase() == tag.toLowerCase(),
      orElse: () => tag,
    );
    setState(() => _error = null);
    _controller.clear();
    await widget.onAddToLibrary(existing);
    if (!mounted) return;
    widget.onEdit([LogEdit.toggle(widget.field, existing, on: true)]);
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selected;
    final tags = <String>{...widget.library, ...selected}.toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppLayout.minTouchTarget,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Your own tags',
                  style: AppTextStyles.body(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ).copyWith(color: context.inkColor),
                ),
              ),
              if (widget.library.isNotEmpty)
                TextButton(
                  onPressed: () => setState(() => _editing = !_editing),
                  child: Text(
                    _editing ? 'Done' : 'Edit',
                    semanticsLabel: _editing
                        ? 'Done editing tags'
                        : 'Edit tags',
                  ),
                ),
            ],
          ),
        ),
        if (tags.isNotEmpty) ...[
          LogWrap(
            children: [
              for (final tag in _editing ? widget.library : tags)
                ItemPill(
                  key: ValueKey('log-tag-$tag'),
                  icon: _editing ? AppIcons.trash : AppIcons.tag,
                  label: _editing ? 'Remove $tag' : tag,
                  selected: !_editing && selected.contains(tag),
                  onTap: () => _editing
                      ? widget.onRemoveFromLibrary(tag)
                      : widget.onEdit([
                          LogEdit.toggle(
                            widget.field,
                            tag,
                            on: !selected.contains(tag),
                          ),
                        ]),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _controller,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(hintText: 'Add a tag'),
                onSubmitted: (_) => _add(),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            GlassIconButton(
              icon: AppIcons.plus,
              semanticLabel: 'Add tag',
              size: AppLayout.minTouchTarget,
              onTap: _add,
            ),
          ],
        ),
        if (_error != null) LogFieldError(message: _error!),
      ],
    );
  }
}
