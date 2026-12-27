import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_settings_provider.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/units.dart';
import '../../../widgets/widgets.dart';
import '../application/cycle_tracker_controller.dart';
import '../application/log_autosave_controller.dart';
import '../domain/cycle_models.dart';
import '../domain/log_edit.dart';
import '../domain/logging_catalog.dart';
import 'log_fields.dart';
import 'log_tiles.dart' show logFieldSymbol;

/// Every number the log can hold, in the order they are offered.
const List<String> logNumberFields = [
  'sleepHours',
  'waterMl',
  'temperatureCelsius',
  'weightKg',
  'heightCm',
  'exerciseMinutes',
];

/// Short names for a cell. The sheet says the whole one.
String logNumberName(LogField field) => switch (field.id) {
  'temperatureCelsius' => 'Temperature',
  'exerciseMinutes' => 'Movement',
  _ => logFieldLabel(field),
};

AppTone _toneOf(LogField field) => switch (field.id) {
  'temperatureCelsius' => AppTone.clay,
  'exerciseMinutes' => AppTone.honey,
  'weightKg' || 'heightCm' => AppTone.neutral,
  _ => AppTone.blue,
};

/// The numbers of a day as cells: a picture, the value and its name. Tapping
/// one opens it.
class LogNumberCells extends StatelessWidget {
  const LogNumberCells({
    super.key,
    required this.fields,
    required this.log,
    required this.units,
    required this.onOpen,
    this.sources = const {},
  });

  final List<LogField> fields;
  final DailyLog log;
  final Units units;
  final ValueChanged<LogField> onOpen;

  /// The app a value was read from, by field. Nothing for one that was typed.
  final Map<String, String> sources;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final scale = MediaQuery.textScalerOf(context).scale(13) / 13;
      const gap = 8.0;
      final fit = ((constraints.maxWidth + gap) / (92 * scale + gap)).floor();
      final across = fit.clamp(2, 3);
      return Column(
        children: [
          for (var i = 0; i < fields.length; i += across) ...[
            if (i > 0) const SizedBox(height: gap),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var j = i; j < i + across; j++) ...[
                    if (j > i) const SizedBox(width: gap),
                    Expanded(
                      child: j < fields.length
                          ? _Cell(
                              key: ValueKey('log-cell-${fields[j].id}'),
                              field: fields[j],
                              log: log,
                              units: units,
                              source: sources[fields[j].id],
                              onTap: () => onOpen(fields[j]),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      );
    },
  );
}

class _Cell extends StatelessWidget {
  const _Cell({
    super.key,
    required this.field,
    required this.log,
    required this.units,
    required this.onTap,
    this.source,
  });

  final LogField field;
  final DailyLog log;
  final Units units;
  final VoidCallback onTap;
  final String? source;

  @override
  Widget build(BuildContext context) {
    final roles = _toneOf(field).of(context);
    final spec = LogNumberSpec(field, units);
    final value = field.binding.read(log) as num?;
    final name = logNumberName(field);
    final radius = BorderRadius.circular(18);
    return SpringPressable(
      onTap: onTap,
      growth: -3,
      borderRadius: radius,
      semanticLabel: logFieldLabel(field),
      semanticValue: value == null
          ? 'Not logged'
          : '${spec.withUnit(value)}${source == null ? '' : ', from $source'}',
      semanticHint: 'Tap to change',
      excludeChildSemantics: true,
      child: AnimatedContainer(
        duration: Motion.of(context)(AppDurations.fast),
        padding: const EdgeInsets.fromLTRB(11, 11, 6, 11),
        decoration: BoxDecoration(
          color: value == null
              ? roles.surface.withValues(alpha: context.isDark ? 0.42 : 0.5)
              : roles.surface,
          borderRadius: radius,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (logFieldSymbol(field) case final symbol?)
              AppSymbol(symbol, size: 36)
            else
              // Nothing drawn means height.
              SizedBox.square(
                dimension: 36,
                child: Icon(
                  AppIcons.named(field.icon),
                  size: 22,
                  color: roles.ink,
                ),
              ),
            const SizedBox(height: 8),
            Text.rich(
              TextSpan(
                text: value == null ? '–' : spec.write(value),
                children: [
                  if (value != null)
                    TextSpan(
                      text: ' ${spec.symbol}',
                      style: const TextStyle(
                        fontSize: 13,
                        letterSpacing: 0,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                ],
              ),
              style:
                  AppTextStyles.body(
                    fontSize: 19,
                    height: 1.2,
                    letterSpacing: -0.4,
                    fontWeight: FontWeight.w700,
                  ).copyWith(
                    color: value == null
                        ? context.mutedColor
                        : context.inkColor,
                  ),
            ),
            const SizedBox(height: 1),
            Text(
              name,
              style: AppTextStyles.body(
                fontSize: 13,
                height: 1.25,
                letterSpacing: -0.1,
              ).copyWith(color: context.mutedColor),
            ),
            if (source case final source? when value != null)
              Text(
                source,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.body(
                  fontSize: 12,
                  height: 1.25,
                  fontWeight: FontWeight.w500,
                ).copyWith(color: roles.ink),
              ),
          ],
        ),
      ),
    );
  }
}

/// One number on a small sheet: step it or type it. It saves as it changes.
Future<void> showLogNumberSheet(
  BuildContext context, {
  required LogField field,
  required DateTime day,
  num? previous,
}) => showAppSheet<void>(
  context: context,
  title: logFieldLabel(field),
  action: Builder(
    builder: (sheet) => GlassButton(
      key: const ValueKey('log-number-done'),
      label: 'Done',
      expand: true,
      onPressed: () => Navigator.of(sheet).maybePop(),
    ),
  ),
  child: _NumberPanel(field: field, day: day, previous: previous),
);

class _NumberPanel extends ConsumerWidget {
  const _NumberPanel({required this.field, required this.day, this.previous});

  final LogField field;
  final DateTime day;
  final num? previous;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tracker = ref.watch(cycleTrackerControllerProvider).valueOrNull;
    final log = ref.watch(logAutosaveProvider).view(day, tracker?.logFor(day));
    return LogNumberField(
      field: field,
      log: log,
      units: ref.watch(appSettingsSyncProvider.select((s) => s.units)),
      previous: previous,
      onEdit: (List<LogEdit> edits) {
        final issue = ref.read(logAutosaveProvider.notifier).edit(day, edits);
        if (issue != null) showLogIssue(context, issue);
      },
    );
  }
}
