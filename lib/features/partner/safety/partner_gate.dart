import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../stages/application/first_period_controller.dart';
import '../../tracking/application/cycle_tracker_controller.dart';
import '../application/partner_closed.dart';
import '../application/partner_live_controller.dart';
import '../application/partner_start.dart';
import '../domain/partner_link.dart';
import '../partner_kit.dart';
import 'sharing_safely_screen.dart';

/// Lets [child] through unless partner features are closed on this phone: see
/// [partnerClosedProvider]. Nothing in the app leads here then, but a link made
/// before can still be ended.
class PartnerGate extends ConsumerWidget {
  const PartnerGate({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(firstPeriodModeProvider).isLoading ||
        ref.watch(cycleTrackerControllerProvider).valueOrNull == null) {
      return const GlassPageScaffold(
        title: 'Partner',
        children: [SkeletonListRows()],
      );
    }
    final closed = ref.watch(partnerClosedProvider);
    return closed == null ? child : _Closed(closed);
  }
}

class _Closed extends ConsumerWidget {
  const _Closed(this.why);
  final PartnerClosed why;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final links = [
      for (final l
          in ref.watch(partnerLiveProvider).valueOrNull?.links ??
              const <PartnerLink>[])
        if (l.state != PartnerLinkState.ended) l,
    ];
    final sharing = links.any((l) => l.isOwner && l.isActive);
    return GlassPageScaffold(
      title: 'Partner',
      children: [
        AppCard(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PartnerText(
                why == PartnerClosed.firstPeriods
                    ? 'Partner sharing is off in first period mode'
                    : 'Partner sharing is for people over 18',
                size: 17,
                strong: true,
              ),
              const SizedBox(height: AppSpacing.xs),
              PartnerText.muted(
                sharing
                    ? 'Nothing is shared now. They see “No update right now”.'
                    : 'Nothing is shared.',
              ),
              const SizedBox(height: AppSpacing.lg),
              if (links.isNotEmpty) ...[
                PrimaryButton(
                  key: const ValueKey('partner-closed-end'),
                  label: 'End the connection',
                  onPressed: () async {
                    final live = ref.read(partnerLiveProvider.notifier);
                    if (links.any((l) => l.isOwner)) await live.stopSharing();
                    for (final l in links) {
                      if (!l.isOwner) await live.disconnect(l.id);
                    }
                  },
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
              PrimaryButton(
                key: const ValueKey('partner-closed-home'),
                label: 'Go to Home',
                outlined: true,
                onPressed: () async {
                  await setPartnerStart(partner: false);
                  if (context.mounted) context.go(AppRoutes.home);
                },
              ),
            ],
          ),
        ),
        const SectionGap(),
        const SharingSafelyRow(),
      ],
    );
  }
}
