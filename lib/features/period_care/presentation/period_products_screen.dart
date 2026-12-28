import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../health/domain/urgent_advice.dart';
import '../../health/presentation/get_help_sheet.dart';
import '../../health/presentation/health_widgets.dart';
import '../../health/presentation/urgent_advice_card.dart';
import '../../pregnancy/presentation/care_widgets.dart';
import '../../tracking/application/life_stage_provider.dart';
import '../application/period_products_controller.dart';
import '../../reminders/domain/open_only.dart';
import 'heaviness_screen.dart';
import 'minute_builder.dart';
import 'product_changes.dart';
import 'product_widgets.dart';

/// What is worn, since when, and how the last one was.
class PeriodProductsScreen extends ConsumerWidget {
  const PeriodProductsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(periodProductsProvider);
    final state = data.valueOrNull;
    if (state == null) {
      return const GlassPageScaffold(
        title: 'Period products',
        children: [LoadingSkeleton()],
      );
    }
    return MinuteBuilder(
      builder: (context, now) => _page(context, ref, state, now),
    );
  }

  Widget _page(
    BuildContext context,
    WidgetRef ref,
    PeriodProductsState state,
    DateTime now,
  ) {
    final notifier = ref.read(periodProductsProvider.notifier);
    final worn = wornNow(state.wears, now);
    final last = state.lastEnded;
    final fresh =
        last?.off != null &&
        now.difference(last!.off!) < const Duration(hours: 12);
    final advice = watchWearAdvice(ref, now);
    final bleeding = ref.watch(bleedingContextProvider).valueOrNull;
    final next = state.next;
    final inside =
        (worn?.product.inside ?? false) || (next?.product.inside ?? false);
    // Another kind goes on than the one that comes off.
    final other = worn != null && next != null && next.product != worn.product;
    const gap = SizedBox(height: AppSpacing.lg);

    return GlassPageScaffold(
      title: 'Period products',
      children: [
        if (advice != null) ...[
          UrgentAdviceCard(
            advice: advice,
            onDismiss: () => ref
                .read(dismissedAdviceProvider.notifier)
                .dismiss(now, advice.reason),
          ),
          gap,
        ],
        if (bleeding == BleedingContext.postpartum) ...[
          // Hull University Teaching Hospitals NHS Trust, "Pregnancy loss: what
          // can I expect" (HEY1456/2024): nothing worn inside while bleeding
          // after a pregnancy, for the risk of infection.
          const InlineBanner(
            title: 'Pads or period pants for now',
            message:
                'While you bleed after a pregnancy, anything worn inside can '
                'raise the risk of infection. Ask your care team when tampons, '
                'cups and discs are fine again.',
          ),
          gap,
        ],
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (worn != null)
                WornNow(wear: worn, now: now, state: state)
              else ...[
                Row(
                  children: [
                    const AppSymbol('period_products', size: 56),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Text(
                        next == null
                            ? 'Choose what you use, then tap when you change it.'
                            : 'Nothing in or on right now.',
                        style: careTitle(context),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              GlassButton(
                key: const ValueKey('changed'),
                label: worn == null
                    ? next == null
                          ? 'Start'
                          : 'Start with ${_a(next.product)}'
                    : other
                    ? 'Changed to ${_a(next.product)}'
                    : worn.product.holds
                    ? 'I emptied it'
                    : 'I changed it',
                icon: AppIcons.check,
                expand: true,
                onPressed: next == null && worn == null
                    ? null
                    : () => logChange(context, ref),
              ),
              if (worn != null) ...[
                const SizedBox(height: AppSpacing.sm),
                GlassButton(
                  key: const ValueKey('taken-off'),
                  label: worn.product.inside
                      ? 'It is out, nothing in now'
                      : 'It is off, nothing on now',
                  kind: GlassButtonKind.glass,
                  expand: true,
                  onPressed: () => _takeOff(context, ref, state),
                ),
                if (worn.isOverdue(now)) ...[
                  const SizedBox(height: AppSpacing.sm),
                  GlassButton(
                    label: 'It was out already',
                    kind: GlassButtonKind.quiet,
                    expand: true,
                    onPressed: () =>
                        _takeOff(context, ref, state, timeKnown: false),
                  ),
                ],
              ],
            ],
          ),
        ),
        if (fresh) ...[
          gap,
          AppCard(
            key: const ValueKey('last-change'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    'How full was the last one?',
                    style: careTitle(context),
                  ),
                ),
                Text(
                  '${last.label}, off at ${clockTime(context, last.off!, now)} '
                  'after ${wornFor(last.wornAt(now))}',
                  style: careBody(context),
                ),
                const SizedBox(height: AppSpacing.md),
                WearDetails(
                  wear: last,
                  onChanged: (wear) =>
                      trySave(context, () => notifier.save(wear)),
                ),
              ],
            ),
          ),
        ],
        gap,
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text('What goes on next?', style: careTitle(context)),
              ),
              const SizedBox(height: AppSpacing.md),
              ProductPicker(
                product: next?.product,
                size: next?.size,
                onChanged: (product, size) =>
                    trySave(context, () => notifier.choose(product, size)),
              ),
            ],
          ),
        ),
        if (worn?.product ?? next?.product case final product?) ...[
          gap,
          _reminder(context, ref, state, product),
        ],
        gap,
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: ListRow(
            key: const ValueKey('soaking-help'),
            leading: const AppSymbol('help_now', size: 44),
            title: 'Soaking one every hour, or feeling faint',
            subtitle: 'What to do and who to call',
            showDivider: false,
            onTap: () => showGetHelpSheet(
              context,
              reason: bleeding == BleedingContext.pregnant
                  ? UrgentReason.pregnancy
                  : UrgentReason.heavyBleeding,
            ),
          ),
        ),
        if (inside) ...[gap, const ToxicShockCard()],
        const SectionGap(),
        GlassGroup(
          title: 'Your changes',
          children: [
            ListRow(
              key: const ValueKey('all-changes'),
              leading: const AppSymbol('log', size: 44),
              title: 'All changes',
              subtitle: switch (state.wears.length) {
                0 => 'Nothing noted yet',
                1 => '1 noted',
                final n => '$n noted',
              },
              showChevron: true,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const ProductChangesScreen(),
                ),
              ),
            ),
            ListRow(
              key: const ValueKey('how-heavy'),
              leading: const AppSymbol('condition_heavy_bleeding', size: 44),
              title: 'How heavy was it?',
              subtitle: 'What the changes of a period add up to',
              showChevron: true,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const HeavinessScreen(),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  static String _a(PeriodProduct product) => product == PeriodProduct.pants
      ? 'period pants'
      : 'a ${product.label.toLowerCase()}';

  Future<void> _takeOff(
    BuildContext context,
    WidgetRef ref,
    PeriodProductsState before, {
    bool timeKnown = true,
  }) async {
    final notifier = ref.read(periodProductsProvider.notifier);
    final ok = await trySave(
      context,
      () => notifier.takeOff(timeKnown: timeKnown),
    );
    if (ok && context.mounted) {
      showUndoToast(
        context,
        message: 'Noted. The timer has stopped.',
        onUndo: () => notifier.restore(before),
      );
    }
  }

  Widget _reminder(
    BuildContext context,
    WidgetRef ref,
    PeriodProductsState state,
    PeriodProduct product,
  ) {
    final notifier = ref.read(periodProductsProvider.notifier);
    return AppCard(
      padding: const EdgeInsets.fromLTRB(18, 6, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SwitchRow(
            title: 'Remind me to change',
            description: reminderWords(
              'Your lock screen shows only what you chose in Reminders',
              onWeb:
                  'Only while CycleCare is open. Set a timer on your phone as '
                  'well.',
            ),
            showDivider: false,
            value: state.remind,
            onChanged: (on) async {
              final done = await notifier
                  .setRemind(on)
                  .catchError((Object _) => false);
              if (!done && context.mounted) {
                showAppToast(
                  context,
                  message:
                      'Notifications are off for CycleCare. Turn them on in '
                      'your phone’s settings.',
                  kind: ToastKind.warning,
                );
              }
            },
          ),
          const SizedBox(height: AppSpacing.xs),
          SegmentedTabs<int>(
            semanticLabel: 'Hours until the reminder',
            segments: [
              for (final hours in product.hours)
                SegmentOption(value: hours, label: '$hours hours'),
            ],
            value: state.hoursFor(product),
            onChanged: (hours) =>
                trySave(context, () => notifier.setHours(product, hours)),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(product.guidance, style: healthNote(context)),
          if (product != PeriodProduct.pants)
            Text(
              product.holds ? 'Source: FDA' : 'Source: CDC and FDA',
              style: healthNote(context),
            ),
        ],
      ),
    );
  }
}
