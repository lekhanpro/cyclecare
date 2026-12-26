import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../partner/application/partner_live_controller.dart';
import '../../partner/domain/partner_link.dart';

/// Who is connected, only while somebody is.
class HomePartnerCard extends ConsumerWidget {
  const HomePartnerCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final live = ref.watch(partnerLiveProvider).valueOrNull;
    final rows = [
      for (final link in live?.sharing ?? const <PartnerLink>[])
        if (link.state == PartnerLinkState.active)
          ListRow(
            title: link.name.isEmpty ? 'Your partner' : link.name,
            subtitle: link.reaction != null
                ? 'Sent you: ${link.reaction!.label}'
                : link.paused
                ? 'Sharing is paused'
                : 'Sees only what you share',
            icon: AppIcons.partnerPair,
            showChevron: true,
            onTap: () => context.push(AppRoutes.partner),
          ),
      for (final link in live?.received ?? const <PartnerLink>[])
        if (link.state == PartnerLinkState.active)
          ListRow(
            title: 'Shared with you',
            subtitle: 'Open your partner’s day',
            icon: AppIcons.partner,
            showChevron: true,
            onTap: () => context.push(AppRoutes.partnerDashboard),
          ),
    ];
    if (rows.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: AppCard(
        key: const ValueKey('home-partner-card'),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        child: RowDividers(visible: false, child: Column(children: rows)),
      ),
    );
  }
}

/// Everything else in the app, small and out of the way.
class HomeMoreTools extends StatelessWidget {
  const HomeMoreTools({super.key});

  static const _tools = <(IconData, String, String)>[
    (AppIcons.article, 'Library', AppRoutes.education),
    (AppIcons.conditions, 'Health', AppRoutes.health),
    (AppIcons.reminders, 'Reminders', AppRoutes.reminders),
    (AppIcons.pill, 'Birth control', AppRoutes.birthControl),
    (AppIcons.partnerPair, 'Partner', AppRoutes.partner),
    (AppIcons.pregnancy, 'Pregnancy', AppRoutes.pregnancy),
    (AppIcons.journal, 'Journal', AppRoutes.journal),
    (AppIcons.breath, 'Self-care', AppRoutes.selfCare),
    (AppIcons.story, 'Cycle review', AppRoutes.cycleReview),
    (AppIcons.medicalInfo, 'Report', AppRoutes.healthReport),
  ];

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SectionHeader(title: 'More tools'),
      AppCard(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final scale = MediaQuery.textScalerOf(context).scale(13) / 13;
            final columns = (constraints.maxWidth / (82 * scale)).floor().clamp(
              1,
              5,
            );
            final width = (constraints.maxWidth / columns).floorToDouble();
            return Wrap(
              children: [
                for (final (icon, label, route) in _tools)
                  SizedBox(
                    width: width,
                    child: _Tool(icon: icon, label: label, route: route),
                  ),
              ],
            );
          },
        ),
      ),
    ],
  );
}

class _Tool extends StatelessWidget {
  const _Tool({required this.icon, required this.label, required this.route});

  final IconData icon;
  final String label;
  final String route;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: () => context.push(route),
    scale: 0.95,
    semanticLabel: label,
    excludeChildSemantics: true,
    borderRadius: BorderRadius.circular(AppRadii.control),
    child: Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xxs,
        vertical: AppSpacing.md,
      ),
      child: Column(
        children: [
          Icon(icon, size: 24, color: context.accent.text),
          const SizedBox(height: AppSpacing.xs + 2),
          Text(
            label,
            textAlign: TextAlign.center,
            style: AppTextStyles.body(
              fontSize: 13,
              height: 1.25,
              fontWeight: FontWeight.w500,
            ).copyWith(color: context.inkColor),
          ),
        ],
      ),
    ),
  );
}
