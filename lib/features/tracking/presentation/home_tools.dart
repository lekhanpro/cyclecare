import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../partner/application/partner_live_controller.dart';
import '../../partner/domain/partner_link.dart';
import '../../stories/domain/story.dart' show StoryArt;
import '../../stories/presentation/story_art.dart';
import '../application/life_stage_provider.dart';
import '../domain/life_stage.dart';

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
            onTap: () => context.push(AppRoutes.partner),
          ),
      for (final link in live?.received ?? const <PartnerLink>[])
        if (link.state == PartnerLinkState.active)
          ListRow(
            title: 'Shared with you',
            subtitle: 'Open your partner’s day',
            icon: AppIcons.partner,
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

enum _Tool {
  partner('Partner', AppTone.peach, StoryArt.cups, AppRoutes.partner),
  health('Health', AppTone.clay, StoryArt.heart, AppRoutes.health),
  library('Library', AppTone.blue, StoryArt.book, AppRoutes.education),
  reminders('Reminders', AppTone.honey, StoryArt.bell, AppRoutes.reminders),
  contraception(
    'Birth control',
    AppTone.magenta,
    StoryArt.pack,
    AppRoutes.birthControl,
  ),
  selfCare('Self-care', AppTone.sage, StoryArt.candle, AppRoutes.selfCare),
  journal('Journal', AppTone.violet, StoryArt.journal, AppRoutes.journal),
  report('Report', AppTone.teal, StoryArt.report, AppRoutes.healthReport),
  review('Cycle review', AppTone.rose, StoryArt.ring, AppRoutes.cycleReview),
  pregnancy('Pregnancy', AppTone.peach, StoryArt.booties, AppRoutes.pregnancy);

  const _Tool(this.label, this.tone, this.art, this.route);

  final String label;
  final AppTone tone;
  final StoryArt art;
  final String route;

  /// The likeliest first for the stage of life. After a loss nothing here is
  /// about cycles, contraception or babies; Settings still has all of it.
  static List<_Tool> order(LifeStage stage, {required bool loss}) {
    if (loss) {
      return const [
        selfCare,
        partner,
        health,
        journal,
        library,
        reminders,
        report,
      ];
    }
    final first = switch (stage) {
      LifeStage.pregnant => const [pregnancy, partner, reminders, health],
      LifeStage.tryingToConceive => const [partner, library, health, reminders],
      LifeStage.perimenopause => const [health, report, library, reminders],
      LifeStage.postpartum => const [selfCare, health, contraception, partner],
      LifeStage.cycling => const [partner, health, library, reminders],
    };
    return {...first, ...values}.toList();
  }
}

/// Every other part of the app, each with its picture.
class HomeTools extends ConsumerWidget {
  const HomeTools({super.key, required this.bleed});

  final double bleed;

  static const double _side = 104;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stage = ref.watch(estimatePolicyProvider.select((p) => p.stage));
    final birth = ref.watch(
      postpartumProvider.select((s) => s.valueOrNull?.birth ?? false),
    );
    final tools = _Tool.order(
      stage,
      loss: stage == LifeStage.postpartum && !birth,
    );
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(title: 'Tools'),
        Rail(
          key: const ValueKey('home-tools'),
          height: _side + 8 + 14 * scale * 1.3 * (scale > 1.1 ? 2 : 1) + 4,
          bleed: bleed,
          semanticLabel: 'Tools',
          itemCount: tools.length,
          itemBuilder: (context, i) => _ToolTile(tools[i]),
        ),
      ],
    );
  }
}

class _ToolTile extends StatelessWidget {
  const _ToolTile(this.tool);

  final _Tool tool;

  @override
  Widget build(BuildContext context) {
    final roles = tool.tone.of(context);
    final radius = BorderRadius.circular(22);
    return SpringPressable(
      key: ValueKey('tool-${tool.name}'),
      onTap: () => context.push(tool.route),
      growth: -4,
      semanticLabel: tool.label,
      excludeChildSemantics: true,
      borderRadius: radius,
      child: SizedBox(
        width: HomeTools._side,
        child: Column(
          children: [
            Container(
              height: HomeTools._side,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                borderRadius: radius,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: roles.wash,
                ),
              ),
              child: StoryPicture(art: tool.art, tone: tool.tone),
            ),
            const SizedBox(height: AppSpacing.sm),
            Flexible(
              child: Text(
                tool.label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.body(
                  fontSize: 14,
                  height: 1.3,
                  fontWeight: FontWeight.w500,
                ).copyWith(color: context.inkColor),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
