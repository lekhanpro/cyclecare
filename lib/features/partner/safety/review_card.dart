import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../application/partner_live_controller.dart';
import '../application/partner_policy.dart';
import '../application/partner_share_settings_controller.dart';
import '../domain/partner_share_settings.dart';
import '../partner_kit.dart';

/// "Still right?", a week after linking and every 90 days: a list of what is
/// shared, so that a link somebody else set up does not stay unnoticed. Empty at
/// any other time. Only ever inside the app.
class PartnerReviewCard extends ConsumerWidget {
  const PartnerReviewCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(partnerShareSettingsProvider).valueOrNull;
    final linked = [
      for (final l in ref.watch(partnerLiveProvider).valueOrNull?.sharing ?? [])
        if (l.isActive) l,
    ];
    if (settings == null ||
        linked.isEmpty ||
        !ref.watch(partnerReviewDueProvider)) {
      return const SizedBox.shrink();
    }
    final names = [
      for (final l in linked)
        if (l.name.isNotEmpty) l.name,
    ];
    final shared = [
      for (final c in PartnerCategory.values)
        if (settings.shares(c)) c,
    ];
    final what = shared.length == 1 ? 'this' : 'these ${shared.length} things';
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: AppCard(
        key: const ValueKey('partner-review'),
        emphasis: CardEmphasis.tinted,
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: PartnerText(
                switch (names) {
                  [final one] when linked.length == 1 => '$one sees $what',
                  _ when linked.length == 1 => 'Your partner sees $what',
                  _ => '${linked.length} people see $what',
                },
                size: 17,
                strong: true,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            for (final c in shared)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: Row(
                  children: [
                    AppSymbol(partnerCategorySymbol(c), size: 32),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(child: PartnerText(c.label)),
                  ],
                ),
              ),
            const SizedBox(height: AppSpacing.xs),
            const PartnerText('Still right?', strong: true),
            const SizedBox(height: AppSpacing.xs),
            const PartnerText.muted(
              'You can change each of them below, or pause or stop, at any time.',
            ),
            const SizedBox(height: AppSpacing.lg),
            PrimaryButton(
              key: const ValueKey('partner-review-right'),
              label: 'Yes, still right',
              onPressed: () => ref
                  .read(partnerShareSettingsProvider.notifier)
                  .confirmReview(),
            ),
          ],
        ),
      ),
    );
  }
}
