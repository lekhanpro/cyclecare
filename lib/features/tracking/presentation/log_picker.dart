import 'package:flutter/material.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../domain/cycle_models.dart';
import '../domain/logging_catalog.dart';
import '../domain/logging_catalog_groups.dart';
import 'log_fields.dart';
import 'log_tiles.dart';

/// A long list offered a few at a time: what the person records most, then
/// the rest one family at a time.
class LogPicker extends StatelessWidget {
  const LogPicker({
    super.key,
    required this.usual,
    required this.families,
    required this.log,
    required this.onEdit,
    required this.family,
    required this.onFamily,
    required this.moreLabel,
    this.error,
  });

  /// Shown first. Anything recorded today is always shown with them.
  final List<LogPick> usual;
  final List<LogFamily> families;
  final DailyLog log;
  final LogEditCallback onEdit;

  /// The family being browsed. Null shows [usual] alone.
  final int? family;
  final ValueChanged<int?> onFamily;
  final String moreLabel;
  final String? error;

  bool _on(LogPick pick) => logOptionSelected(pick.field, pick.option, log);

  List<LogPick> get _recorded => {
    for (final family in families)
      for (final pick in family.picks)
        if (_on(pick)) pick,
    // Older words that match nothing in the catalogue any more.
    for (final field in {
      for (final family in families)
        for (final pick in family.picks) pick.field,
    })
      for (final option in legacyLogOptions(field, log)) LogPick(field, option),
  }.toList();

  @override
  Widget build(BuildContext context) {
    final browsing = family;
    final recorded = _recorded;
    final picks = browsing == null
        ? {...usual, ...recorded}
        : {...families[browsing].picks};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (browsing != null) ...[
          Semantics(
            container: true,
            explicitChildNodes: true,
            label: 'Show',
            child: Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                LogChip(
                  label: 'Usual',
                  selected: false,
                  exclusive: true,
                  onTap: () => onFamily(null),
                ),
                for (final (i, item) in families.indexed)
                  LogChip(
                    key: ValueKey('log-family-${item.title}'),
                    label: item.title,
                    selected: i == browsing,
                    exclusive: true,
                    onTap: () => onFamily(i),
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        LogTileGrid(
          columns: 4,
          minTileWidth: 66,
          children: [
            for (final pick in picks)
              LogTile(
                key: ValueKey('log-option-${pick.id.replaceFirst('|', '-')}'),
                icon: AppIcons.named(pick.option.icon),
                label: pick.option.label,
                selected: _on(pick),
                onTap: () =>
                    onEdit([logOptionEdit(pick.field, pick.option, log)]),
              ),
          ],
        ),
        if (browsing == null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: LogLink(
              key: ValueKey('log-more-${families.first.picks.first.field.id}'),
              label: moreLabel,
              onTap: () => onFamily(0),
            ),
          )
        else ...[
          // What is on in another family would otherwise be out of sight.
          if (recorded.where((pick) => !picks.contains(pick)).toList()
              case final others when others.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.md),
              child: Text(
                'Also on: ${others.map((p) => p.option.label).join(', ')}',
                style: logNoteStyle(context),
              ),
            ),
          const SizedBox(height: AppSpacing.sm),
        ],
        if (error != null) LogFieldError(message: error!),
      ],
    );
  }
}

/// Six drops, empty to full, in one row where the screen allows it.
class LogFlowPicker extends StatelessWidget {
  const LogFlowPicker({super.key, required this.log, required this.onEdit});

  final DailyLog log;
  final LogEditCallback onEdit;

  static final LogField field = LoggingCatalog.field('flow')!;

  static double level(FlowIntensity flow) => switch (flow) {
    FlowIntensity.none => 0,
    FlowIntensity.spotting => 0.14,
    FlowIntensity.light => 0.3,
    FlowIntensity.medium => 0.48,
    FlowIntensity.heavy => 0.68,
    FlowIntensity.veryHeavy => 1,
  };

  @override
  Widget build(BuildContext context) {
    final period = PhaseColors.of(context).period;
    final scale = MediaQuery.textScalerOf(context).scale(12) / 12;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: log.flow == null ? 'Flow, not logged' : 'Flow',
      child: LayoutBuilder(
        builder: (context, constraints) {
          final options = field.options;
          final row = constraints.maxWidth / options.length >= 48 * scale;
          final columns = row
              ? options.length
              : constraints.maxWidth / 3 >= 60 * scale
              ? 3
              : 2;
          final width = (constraints.maxWidth / columns).floorToDouble();
          return Wrap(
            children: [
              for (final option in options)
                SizedBox(
                  width: width,
                  child: _Drop(
                    key: ValueKey('log-option-flow-${option.label}'),
                    label: option.label,
                    level: level(option.value as FlowIntensity),
                    selected: log.flow == option.value,
                    swatch: period,
                    onTap: () => onEdit([logOptionEdit(field, option, log)]),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _Drop extends StatelessWidget {
  const _Drop({
    super.key,
    required this.label,
    required this.level,
    required this.selected,
    required this.swatch,
    required this.onTap,
  });

  final String label;
  final double level;
  final bool selected;
  final PhaseSwatch swatch;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadii.control);
    return Pressable(
      onTap: onTap,
      selected: selected,
      semanticLabel: label,
      semanticHint: selected ? 'Tap to clear' : 'Tap to record',
      excludeChildSemantics: true,
      borderRadius: radius,
      child: AnimatedContainer(
        duration: Motion.of(context)(AppDurations.fast),
        curve: AppCurves.out,
        constraints: const BoxConstraints(minHeight: 84),
        padding: const EdgeInsets.fromLTRB(1, AppSpacing.md, 1, AppSpacing.sm),
        decoration: BoxDecoration(
          color: selected
              ? swatch.surface
              : swatch.surface.withValues(alpha: 0),
          borderRadius: radius,
          border: Border.all(
            color: selected ? swatch.text : swatch.text.withValues(alpha: 0),
            width: AppStrokes.selected,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            LevelIcon(
              icon: AppIcons.flow,
              level: level,
              size: 30,
              color: swatch.text,
            ),
            const SizedBox(height: AppSpacing.xs + 2),
            Text(
              label,
              textAlign: TextAlign.center,
              style: AppTextStyles.body(
                fontSize: 12,
                height: 1.2,
                letterSpacing: -0.2,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ).copyWith(color: selected ? swatch.text : context.inkColor),
            ),
          ],
        ),
      ),
    );
  }
}
