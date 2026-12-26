import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../health/presentation/urgent_advice_card.dart';
import '../../pregnancy/presentation/care_widgets.dart';
import '../../tracking/application/cycle_tracker_controller.dart';
import '../../tracking/application/life_stage_provider.dart';
import '../application/period_products_controller.dart';
import 'minute_builder.dart';
import 'product_widgets.dart';

/// For Today: how long since the last change, and one tap to log the next.
///
/// It shows itself during a period, and whenever something worn inside has not
/// been taken out. At any other time it takes no space, [bottomGap] included.
class PeriodProductsCard extends ConsumerWidget {
  const PeriodProductsCard({super.key, this.bottomGap = 0});

  final double bottomGap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(periodProductsProvider).valueOrNull;
    if (state == null) return const SizedBox.shrink();
    final bleeding = ref.watch(
      cycleTrackerControllerProvider.select(
        (s) => s.valueOrNull?.activePeriod != null,
      ),
    );
    final cycling =
        ref.watch(bleedingContextProvider).valueOrNull == BleedingContext.cycle;
    final latest = state.wears.firstOrNull;
    final inside = latest != null && latest.isWorn && latest.product.inside;
    if (!inside && !(bleeding && cycling)) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.only(bottom: bottomGap),
      child: MinuteBuilder(
        builder: (context, now) => _Card(state: state, now: now),
      ),
    );
  }
}

class _Card extends ConsumerWidget {
  const _Card({required this.state, required this.now});

  final PeriodProductsState state;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final worn = wornNow(state.wears, now);
    void open() => context.push(AppRoutes.periodProducts);
    final advice = watchWearAdvice(ref, now);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (advice != null) ...[
          UrgentAdviceCard(
            advice: advice,
            onDismiss: () => ref
                .read(dismissedAdviceProvider.notifier)
                .dismiss(now, advice.reason),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        AppCard(
          key: const ValueKey('period-products-card'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (worn != null) ...[
                WornNow(wear: worn, now: now, state: state),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  children: [
                    GlassButton(
                      key: const ValueKey('card-changed'),
                      label: 'I changed it',
                      icon: AppIcons.check,
                      kind: GlassButtonKind.tonal,
                      compact: true,
                      onPressed: () => logChange(context, ref),
                    ),
                    GlassButton(
                      label: 'Details',
                      kind: GlassButtonKind.quiet,
                      compact: true,
                      onPressed: open,
                    ),
                  ],
                ),
              ] else ...[
                Semantics(
                  header: true,
                  child: Text('What are you using?', style: careTitle(context)),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'One tap starts the time since your last change.',
                  style: careBody(context),
                ),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  children: [
                    for (final product in PeriodProduct.values)
                      ItemPill(
                        key: ValueKey('start-${product.name}'),
                        label: product.label,
                        symbol: product.symbol,
                        tone: AppTone.rose,
                        onTap: () => logChange(context, ref, (
                          product: product,
                          size: state.sizes[product],
                        )),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
