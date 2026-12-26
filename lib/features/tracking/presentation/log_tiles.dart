import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../domain/cycle_models.dart';
import '../domain/log_edit.dart';
import '../domain/log_symbols.g.dart';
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

/// The picture of one option. Words a person added themselves have none.
String? logOptionSymbol(LogField field, LogOption option) =>
    logSymbols['${field.id}|${option.label}'];

/// The picture of a category.
String logGroupSymbol(String groupId) => switch (groupId) {
  'flow' => 'bleeding',
  'mood' => 'mood',
  'symptoms' => 'symptoms',
  'pain' => 'pain_diary',
  'fertility' => 'fertility',
  'body' => 'temperature',
  'rest' => 'sleep',
  'movement' => 'gentle_movement',
  'intimacy' => 'intimacy_partnered',
  'tests' => 'lh_test_due',
  'medication' => 'medicine',
  _ => 'journal',
};

/// The picture of a whole question, for a number or words that have no option.
/// Null where nothing drawn means it: height, and a person's own tags.
String? logFieldSymbol(LogField field) => switch (field.id) {
  'customTags' => null,
  'heightCm' => 'height',
  'waterMl' => 'water',
  'weightKg' => 'weight',
  _ => logGroupSymbol(logGroupOf(field.id)?.id ?? ''),
};

/// The picture of a recorded symptom or mood by its word, for pages that count
/// them. Null for a person's own words.
String? recordedSymbol(String word) =>
    switch (symptomPick(word) ?? LogPick.of('mood', word)) {
      final pick? => logOptionSymbol(pick.field, pick.option),
      null => null,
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
    this.action,
    this.padding = const EdgeInsets.fromLTRB(16, 16, 16, 16),
  });

  final String title;

  /// Said once under the title, and only when it says something new.
  final String? note;

  /// Something to open, at the end of the title's line, or under the title
  /// where the two do not fit side by side.
  final Widget? action;
  final EdgeInsets padding;
  final Widget child;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: padding,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (action == null)
          _title(context)
        else
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.sm,
            children: [_title(context), action!],
          ),
        if (note != null) Text(note!, style: logNoteStyle(context)),
        const SizedBox(height: AppSpacing.md),
        child,
      ],
    ),
  );

  Widget _title(BuildContext context) => Semantics(
    header: true,
    child: Text(title, style: logTitleStyle(context)),
  );
}

/// Options side by side, on as many rows as they need.
class LogWrap extends StatelessWidget {
  const LogWrap({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final wrap = Wrap(spacing: 8, runSpacing: 1, children: children);
      if (MediaQuery.textScalerOf(context).scale(10) <= 13) return wrap;
      // Large text stops where the longest word would break in half. The rest
      // of a pill is its picture and its edges.
      return MediaQuery.withClampedTextScaling(
        maxScaleFactor: fittingTextScale(
          context,
          labels: const ['Accomplished', 'Disappointed'],
          style: AppTextStyles.body(fontSize: 15, fontWeight: FontWeight.w500),
          maxWidth: constraints.maxWidth - 62,
        ),
        child: wrap,
      );
    },
  );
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
        symbol: logOptionSymbol(field, pick.option),
        icon: AppIcons.tag,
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
              child: _disc(context, pick, slot / scale),
            ),
        ],
      );
    },
  );

  Widget _disc(BuildContext context, LogPick pick, double width) {
    final tone = logFieldTone(pick.field);
    final level = logOptionLevel(pick.field, pick.option, log) ?? 0;
    final name = logPickName(pick);
    // "Energy: Steady" is a letter too long for its line. It gets a little
    // smaller instead of taking a second one.
    final painter = TextPainter(
      text: TextSpan(
        text: name,
        style: AppTextStyles.body(
          fontSize: 13,
          fontWeight: logOptionSelected(pick.field, pick.option, log)
              ? FontWeight.w600
              : FontWeight.w500,
        ),
      ),
      textDirection: Directionality.of(context),
    )..layout();
    final fit = width / painter.width;
    painter.dispose();
    final text = MediaQuery.textScalerOf(context).scale(13) / 13;
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: text <= 1 && fit < text && fit > text * 0.8
            ? TextScaler.linear(fit)
            : null,
      ),
      child: _pick(pick, tone, level, name, width),
    );
  }

  Widget _pick(
    LogPick pick,
    AppTone tone,
    int level,
    String name,
    double width,
  ) => Builder(
    builder: (context) => LogStrength(
      pick: pick,
      log: log,
      onEdit: onEdit,
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          ItemDisc(
            key: ValueKey('log-quick-${pick.id}'),
            symbol: logOptionSymbol(pick.field, pick.option),
            icon: AppIcons.tag,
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
    ),
  );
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
      padding: EdgeInsets.zero,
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
