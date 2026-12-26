import 'package:flutter/material.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';

/// Body copy on the health pages.
TextStyle healthBody(BuildContext context, {bool muted = false}) =>
    AppTextStyles.body(
      fontSize: 15,
      height: 1.5,
    ).copyWith(color: muted ? context.mutedColor : context.inkColor);

TextStyle healthNote(BuildContext context) => AppTextStyles.body(
  fontSize: 13,
  height: 1.45,
).copyWith(color: context.mutedColor);

/// A heading inside a sheet or card.
class HealthHeading extends StatelessWidget {
  const HealthHeading(this.label, {super.key, this.note});

  final String label;
  final String? note;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            label,
            style: AppTextStyles.body(
              fontSize: 15,
              height: 1.3,
              fontWeight: FontWeight.w700,
            ).copyWith(color: context.inkColor),
          ),
        ),
        if (note != null) Text(note!, style: healthNote(context)),
      ],
    ),
  );
}

/// The picture at the top of a page about one thing.
class SymbolHeader extends StatelessWidget {
  const SymbolHeader({super.key, required this.symbol, required this.tone});

  /// By `AppSymbol` name.
  final String symbol;
  final AppTone tone;

  @override
  Widget build(BuildContext context) => Container(
    height: 176,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(AppRadii.hero),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: tone.of(context).wash,
      ),
    ),
    child: AppSymbol(symbol, size: 128),
  );
}

/// A bullet list whose marker scales with the text.
class HealthBullets extends StatelessWidget {
  const HealthBullets(this.items, {super.key});
  final List<String> items;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (final item in items)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.xs),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(end: AppSpacing.sm),
                  child: Text('•', style: healthBody(context)),
                ),
              ),
              Expanded(child: Text(item, style: healthBody(context))),
            ],
          ),
        ),
    ],
  );
}

/// Single-choice pills. Tapping the chosen one clears it.
class ChoiceChips<T> extends StatelessWidget {
  const ChoiceChips({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.symbol,
    this.tone = AppTone.neutral,
  });

  final Map<T, String> options;
  final T? value;
  final ValueChanged<T?> onChanged;

  /// The picture of an option, by `AppSymbol` name.
  final String? Function(T option)? symbol;
  final AppTone tone;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: AppSpacing.sm,
    runSpacing: AppSpacing.xs,
    children: [
      for (final MapEntry(:key, value: label) in options.entries)
        ItemPill(
          label: label,
          symbol: symbol?.call(key),
          tone: tone,
          exclusive: true,
          selected: value == key,
          onTap: () => onChanged(value == key ? null : key),
        ),
    ],
  );
}

/// A count that can also be "not logged". Minus from 0 clears it.
class CountField extends StatelessWidget {
  const CountField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    required this.max,
    this.step = 1,
    this.unit,
  });

  final String label;
  final int? value;
  final ValueChanged<int?> onChanged;
  final int max;
  final int step;
  final String? unit;

  @override
  Widget build(BuildContext context) {
    final value = this.value;
    final shown = value == null
        ? 'Not logged'
        : unit == null
        ? '$value'
        : '$value $unit';
    return Semantics(
      container: true,
      label: label,
      value: shown,
      child: Row(
        children: [
          Expanded(
            child: ExcludeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: healthBody(context)),
                  Text(shown, style: healthNote(context)),
                ],
              ),
            ),
          ),
          IconButton(
            tooltip: 'Fewer: $label',
            onPressed: value == null
                ? null
                : () => onChanged(
                    value == 0 ? null : (value - step).clamp(0, max),
                  ),
            icon: const Icon(AppIcons.minusCircle),
          ),
          IconButton(
            tooltip: 'More: $label',
            onPressed: value != null && value >= max
                ? null
                : () => onChanged(((value ?? 0) + step).clamp(0, max)),
            icon: const Icon(AppIcons.plusCircle),
          ),
        ],
      ),
    );
  }
}
