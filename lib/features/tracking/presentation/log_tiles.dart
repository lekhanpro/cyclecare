import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../domain/cycle_models.dart';
import '../domain/log_edit.dart';
import '../domain/logging_catalog.dart';
import '../domain/logging_catalog_groups.dart';
import 'log_fields.dart';

// ─────────────────────────────────────────────────────────────────────────────
// The pieces a log card is made of
//
//   LogCard      a white card with a heading. Never closed, never folded.
//   LogPill      one option. Tapping it records it.
//   LogDiscs     the few likeliest options as round pictures, four across.
//
// An option that is not chosen always means "not logged", never "no".
// ─────────────────────────────────────────────────────────────────────────────

/// The colour that groups a catalogue group's options.
AppTone logGroupTone(String groupId) => switch (groupId) {
  'flow' => AppTone.rose,
  'mood' => AppTone.peach,
  'symptoms' => AppTone.violet,
  'pain' => AppTone.clay,
  'fertility' || 'tests' => AppTone.teal,
  'body' || 'rest' => AppTone.blue,
  'movement' => AppTone.honey,
  'intimacy' => AppTone.magenta,
  'medication' => AppTone.sage,
  _ => AppTone.neutral,
};

AppTone logFieldTone(LogField field) =>
    logGroupTone(logGroupOf(field.id)?.id ?? '');

/// Pictures for options the catalogue gives one icon between them.
IconData logOptionIcon(LogField field, LogOption option) =>
    switch ('${field.id}|${option.label}') {
      'painInterference|No interference' => AppIcons.moodHappy,
      'painInterference|Some activities harder' => AppIcons.moodNeutral,
      'painInterference|Unable to do usual activities' => AppIcons.moodSad,
      'painInterference|Not sure' => AppIcons.help,
      'temperatureContext|Usual conditions' => AppIcons.check,
      'temperatureContext|Disrupted sleep' => AppIcons.moonOff,
      'temperatureContext|Illness or fever' => AppIcons.sick,
      'temperatureContext|Different measurement time' => AppIcons.clock,
      'temperatureContext|Other disturbance' => AppIcons.help,
      _ => AppIcons.named(option.icon),
    };

TextStyle logTitleStyle(BuildContext context) => AppTextStyles.body(
  fontSize: 18,
  height: 1.25,
  letterSpacing: -0.3,
  fontWeight: FontWeight.w700,
).copyWith(color: context.inkColor);

class LogCard extends StatelessWidget {
  const LogCard({
    super.key,
    required this.title,
    required this.child,
    this.note,
    this.padding = const EdgeInsets.fromLTRB(16, 16, 16, 16),
  });

  final String title;

  /// Said once under the title, and only when it says something new.
  final String? note;
  final EdgeInsets padding;
  final Widget child;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: padding,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(title, style: logTitleStyle(context)),
        ),
        if (note != null) Text(note!, style: logNoteStyle(context)),
        const SizedBox(height: AppSpacing.md),
        child,
      ],
    ),
  );
}

/// Options side by side, on as many rows as they need.
class LogWrap extends StatelessWidget {
  const LogWrap({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) =>
      Wrap(spacing: 8, runSpacing: 1, children: children);
}

/// One option of one field.
///
/// One tap records it and that is all it takes. A symptom can say more: tapped
/// again it steps light, medium, strong and then off, shown as dots and spoken
/// as a value. A screen reader gets each step as an action of its own, so
/// nobody has to count taps.
class LogPill extends StatelessWidget {
  const LogPill({
    super.key,
    required this.pick,
    required this.log,
    required this.onEdit,
    this.level,
  });

  final LogPick pick;
  final DailyLog log;
  final LogEditCallback onEdit;

  /// 0 to 1, for an option that is an amount.
  final double? level;

  @override
  Widget build(BuildContext context) {
    final field = pick.field;
    final on = logOptionSelected(field, pick.option, log);
    return LogStrength(
      pick: pick,
      log: log,
      onEdit: onEdit,
      child: ItemPill(
        label: pick.option.label,
        icon: logOptionIcon(field, pick.option),
        tone: logFieldTone(field),
        level: level,
        selected: on,
        strength: logOptionLevel(field, pick.option, log) ?? 0,
        exclusive: field.kind == LogFieldKind.single,
        semanticHint: logOptionHint(pick, log),
        onTap: () => onEdit(logOptionEdits(pick, log)),
      ),
    );
  }
}

/// What a tap will do, for a screen reader.
String logOptionHint(LogPick pick, DailyLog log) {
  if (!logOptionSelected(pick.field, pick.option, log)) return 'Tap to record';
  if (!hasLogStrength(pick.field)) return 'Tap to clear';
  return switch (logOptionLevel(pick.field, pick.option, log)) {
    null => 'Tap to say it was light',
    1 => 'Tap to say it was medium',
    2 => 'Tap to say it was strong',
    _ => 'Tap to clear',
  };
}

/// Gives a recorded symptom its strengths as actions for a screen reader.
class LogStrength extends StatelessWidget {
  const LogStrength({
    super.key,
    required this.pick,
    required this.log,
    required this.onEdit,
    required this.child,
  });

  final LogPick pick;
  final DailyLog log;
  final LogEditCallback onEdit;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!hasLogStrength(pick.field)) return child;
    final item = pick.option.value as String;
    // The same shape on and off, so the pill keeps its press as it changes.
    return MergeSemantics(
      child: Semantics(
        customSemanticsActions: logOptionSelected(pick.field, pick.option, log)
            ? {
                for (var level = 1; level <= 3; level++)
                  CustomSemanticsAction(label: symptomLevelLabel(level)): () =>
                      onEdit([LogEdit.level(pick.field, item, level)]),
                const CustomSemanticsAction(label: 'Clear'): () =>
                    onEdit(logSwitchEdits(pick, on: false)),
              }
            : null,
        child: child,
      ),
    );
  }
}

/// The likeliest options as round pictures, four across and fewer as the text
/// grows.
class LogDiscs extends StatelessWidget {
  const LogDiscs({
    super.key,
    required this.picks,
    required this.log,
    required this.onEdit,
  });

  final List<LogPick> picks;
  final DailyLog log;
  final LogEditCallback onEdit;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      // ItemDisc makes room for larger text itself, up to this.
      final scale = (MediaQuery.textScalerOf(context).scale(13) / 13).clamp(
        1.0,
        1.6,
      );
      final across = (constraints.maxWidth / (66 * scale)).floor().clamp(2, 4);
      final slot = constraints.maxWidth / across;
      return Wrap(
        runSpacing: AppSpacing.md,
        children: [
          for (final pick in picks)
            SizedBox(
              width: (slot * 100).floorToDouble() / 100,
              child: _disc(context, pick, (slot - 4) / scale),
            ),
        ],
      );
    },
  );

  Widget _disc(BuildContext context, LogPick pick, double width) {
    final tone = logFieldTone(pick.field);
    final level = logOptionLevel(pick.field, pick.option, log) ?? 0;
    final name = logPickName(pick);
    return LogStrength(
      pick: pick,
      log: log,
      onEdit: onEdit,
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          ItemDisc(
            key: ValueKey('log-quick-${pick.id}'),
            icon: logOptionIcon(pick.field, pick.option),
            label: name,
            tone: tone,
            width: width,
            selected: logOptionSelected(pick.field, pick.option, log),
            semanticLabel: level == 0
                ? name
                : '$name, ${symptomLevelLabel(level).toLowerCase()}',
            onTap: () => onEdit(logOptionEdits(pick, log)),
          ),
          if (level > 0)
            Positioned(
              top: 43,
              child: IgnorePointer(
                child: LogStrengthDots(
                  level: level,
                  color: tone.of(context).onSolid,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class LogStrengthDots extends StatelessWidget {
  const LogStrengthDots({super.key, required this.level, required this.color});

  final int level;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 0; i < level; i++)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 1),
          child: DecoratedBox(
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            child: const SizedBox.square(dimension: 4),
          ),
        ),
    ],
  );
}

/// A quiet action in words, lined up with the text around it.
class LogLink extends StatelessWidget {
  const LogLink({super.key, required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => TextButton(
    style: TextButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      alignment: AlignmentDirectional.centerStart,
      // A capsule would cut into the corners of a second line.
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.connected),
      ),
    ),
    onPressed: onTap,
    child: Text(label),
  );
}
