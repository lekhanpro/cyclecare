import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/calendar_day.dart';
import '../../../widgets/widgets.dart';
import '../../health/domain/urgent_advice.dart';
import '../../health/presentation/get_help_sheet.dart';
import '../../health/presentation/health_widgets.dart';
import '../../health/presentation/urgent_advice_card.dart';
import '../../pregnancy/presentation/care_widgets.dart';
import '../../tracking/application/life_stage_provider.dart';
import '../application/period_products_controller.dart';

/// "14:05", "23:10 yesterday", "14:05 on Tue".
String clockTime(BuildContext context, DateTime at, DateTime now) {
  final time = TimeOfDay.fromDateTime(at).format(context);
  return switch (calendarDaysBetween(at, now)) {
    0 => time,
    1 => '$time yesterday',
    -1 => '$time tomorrow',
    _ => '$time on ${DateFormat.E().format(at)}',
  };
}

/// Changes what is worn, says so and offers to undo it.
Future<void> logChange(
  BuildContext context,
  WidgetRef ref, [
  ProductChoice? choice,
]) async {
  final notifier = ref.read(periodProductsProvider.notifier);
  final before = await ref.read(periodProductsProvider.future);
  if (!context.mounted) return;
  final ok = await trySave(context, () => notifier.change(choice));
  if (!ok || !context.mounted) return;
  final now = ref.read(periodProductsProvider).requireValue.wears.first;
  showUndoToast(
    context,
    message: '${now.product.label} noted',
    onUndo: () => notifier.restore(before),
  );
}

/// The urgent advice that follows from the last changes. Null if there is none,
/// or it was closed today.
UrgentAdvice? watchWearAdvice(WidgetRef ref, DateTime now) {
  final wears = ref.watch(periodProductsProvider).valueOrNull?.wears;
  if (wears == null) return null;
  final advice = urgentAdviceForWears(
    wears,
    now,
    pregnant:
        ref.watch(bleedingContextProvider).valueOrNull ==
        BleedingContext.pregnant,
    afterBirth: ref.watch(
      postpartumProvider.select((s) => s.valueOrNull?.birth ?? false),
    ),
  );
  return advice == null ||
          ref
              .watch(dismissedAdviceProvider)
              .contains(DismissedAdviceNotifier.id(now, advice.reason))
      ? null
      : advice;
}

/// How far through its time something is, with the end marked.
class WearBar extends StatelessWidget {
  const WearBar({super.key, required this.share, required this.over});

  final double share;
  final bool over;

  @override
  Widget build(BuildContext context) {
    final roles = (over ? AppTone.clay : AppTone.rose).of(context);
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadii.pill),
        child: Stack(
          children: [
            Container(height: 10, color: roles.surface),
            FractionallySizedBox(
              widthFactor: share.clamp(.03, 1.0),
              child: Container(
                height: 10,
                decoration: BoxDecoration(
                  color: roles.solid,
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// What is worn and for how long, in words and as a line.
class WornNow extends StatelessWidget {
  const WornNow({
    super.key,
    required this.wear,
    required this.now,
    required this.state,
  });

  final ProductWear wear;
  final DateTime now;
  final PeriodProductsState state;

  @override
  Widget build(BuildContext context) {
    final passed = wear.wornAt(now);
    final product = wear.product;
    final over = wear.isOverdue(now);
    final due = state.remindAt(wear);
    final hours = product.limit ?? state.hoursFor(product);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MergeSemantics(
          child: Row(
            children: [
              AppSymbol(product.symbol, size: 56),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(wear.label, style: careBody(context, size: 15)),
                    Text(
                      passed.inMinutes < 1 ? 'Just changed' : wornFor(passed),
                      style: AppTextStyles.title1.copyWith(
                        color: context.inkColor,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    Text(
                      'Since ${clockTime(context, wear.on, now)}',
                      style: careBody(context),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        WearBar(share: passed.inMinutes / (hours * 60), over: over),
        const SizedBox(height: AppSpacing.sm),
        Text(
          over
              ? 'That is longer than ${product.limit} hours. If it is still in, '
                    'take it out now.'
              : product.inside
              ? 'It has to be out by '
                    '${clockTime(context, wear.mustBeOut!, now)}.'
              : now.isAfter(due)
              ? 'A good time to change.'
              : 'Next change around ${clockTime(context, due, now)}.',
          style: over ? careTitle(context, size: 15) : careBody(context),
        ),
      ],
    );
  }
}

/// The signs of toxic shock, always in plain sight beside the timer.
///
/// NHS, "Toxic shock syndrome". Our own words.
class ToxicShockCard extends StatelessWidget {
  const ToxicShockCard({super.key});

  static const signs = [
    'A high temperature, or feeling hot, cold or shivery',
    'Aching muscles, or strong pain in arms and legs',
    'A rough rash, like sandpaper',
    'Being sick or having diarrhoea',
    'Feeling dizzy, faint or confused',
  ];

  @override
  Widget build(BuildContext context) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            'Know the signs of toxic shock',
            style: careTitle(context),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'It is rare and gets serious quickly. If you feel ill with a tampon, '
          'cup or disc in, take it out and get medical help at once. Say that '
          'you were using one.',
          style: healthBody(context),
        ),
        const SizedBox(height: AppSpacing.md),
        const HealthBullets(signs),
        const SizedBox(height: AppSpacing.sm),
        GlassButton(
          key: const ValueKey('toxic-shock-help'),
          label: 'I have some of these',
          kind: GlassButtonKind.tonal,
          expand: true,
          onPressed: () =>
              showGetHelpSheet(context, reason: UrgentReason.toxicShock),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text('Source: NHS, Toxic shock syndrome', style: healthNote(context)),
      ],
    ),
  );
}

/// How full, leaks, clots and faintness of one change. Each tap is kept at once
/// and a second tap takes it back.
class WearDetails extends StatelessWidget {
  const WearDetails({super.key, required this.wear, required this.onChanged});

  final ProductWear wear;
  final ValueChanged<ProductWear> onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.xs,
        children: [
          for (final fullness in Fullness.values)
            ItemPill(
              key: ValueKey('fullness-${fullness.name}'),
              label: fullness == Fullness.full && !wear.product.holds
                  ? 'Soaked'
                  : fullness.label,
              symbol: fullness.symbolOn(wear.product),
              tone: AppTone.rose,
              exclusive: true,
              selected: wear.fullness == fullness,
              onTap: () => onChanged(
                wear.copyWith(
                  fullness: wear.fullness == fullness ? null : fullness,
                ),
              ),
            ),
        ],
      ),
      const SizedBox(height: AppSpacing.md),
      Text('Anything else?', style: careBody(context)),
      const SizedBox(height: AppSpacing.xs),
      Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.xs,
        children: [
          ItemPill(
            key: const ValueKey('wear-leaked'),
            label: 'Leaked',
            semanticHint: 'Through to clothes or bedding',
            symbol: 'leaked',
            tone: AppTone.rose,
            selected: wear.leaked,
            onTap: () => onChanged(wear.copyWith(leaked: !wear.leaked)),
          ),
          for (final size in ClotSize.values)
            ItemPill(
              key: ValueKey('clots-${size.name}'),
              label: size.label,
              semanticHint: size == ClotSize.large
                  ? 'Larger than 2.5 centimetres'
                  : null,
              symbol: size.symbol,
              tone: AppTone.rose,
              selected: wear.clots == size,
              onTap: () => onChanged(
                wear.copyWith(clots: wear.clots == size ? null : size),
              ),
            ),
          ItemPill(
            key: const ValueKey('wear-faint'),
            label: 'Faint or dizzy',
            symbol: 'dizziness',
            tone: AppTone.rose,
            selected: wear.faint,
            onTap: () => onChanged(wear.copyWith(faint: !wear.faint)),
          ),
        ],
      ),
      if (wear.product.holds) ...[
        const SizedBox(height: AppSpacing.md),
        Text(
          'If yours has marks, how much was in it?',
          style: careBody(context),
        ),
        const SizedBox(height: AppSpacing.xs),
        NumberStepper(
          value: wear.ml,
          max: 80,
          step: 5,
          initial: 10,
          format: (v) => '$v ml',
          semanticLabel:
              'Millilitres in the ${wear.product.label.toLowerCase()}',
          onChanged: (v) => onChanged(wear.copyWith(ml: v.toInt())),
        ),
      ],
    ],
  );
}

/// What is used, with its size, all in sight.
class ProductPicker extends StatelessWidget {
  const ProductPicker({
    super.key,
    required this.product,
    required this.size,
    required this.onChanged,
  });

  final PeriodProduct? product;
  final String? size;
  final void Function(PeriodProduct product, String? size) onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Wrap(
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.xs,
        children: [
          for (final option in PeriodProduct.values)
            ItemPill(
              key: ValueKey('product-${option.name}'),
              label: option.label,
              symbol: option.symbol,
              tone: AppTone.rose,
              exclusive: true,
              selected: product == option,
              onTap: () => onChanged(option, null),
            ),
        ],
      ),
      if (product case final product?) ...[
        const SizedBox(height: AppSpacing.md),
        Text('Size', style: careBody(context)),
        const SizedBox(height: AppSpacing.xs),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          children: [
            for (final option in product.sizes)
              ItemPill(
                key: ValueKey('size-$option'),
                label: option,
                tone: AppTone.rose,
                exclusive: true,
                selected: size == option,
                onTap: () => onChanged(product, option),
              ),
          ],
        ),
      ],
    ],
  );
}
