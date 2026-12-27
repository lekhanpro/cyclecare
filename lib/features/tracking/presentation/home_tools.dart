import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../partner/application/partner_closed.dart';
import '../../partner/application/partner_live_controller.dart';
import '../../partner/application/partner_policy.dart';
import '../../partner/domain/partner_link.dart';
import '../application/life_stage_provider.dart';
import '../domain/life_stage.dart';
import '../../patterns/patterns.dart';
import '../../relax/feature_routes.dart';
import '../../stages/stage_routes.dart';
import '../../together/together.dart' show TogetherPaths, togetherOpenProvider;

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
            subtitle: ref.watch(partnerReviewDueProvider)
                ? 'Is what they see still right?'
                : link.reaction != null
                ? 'Sent you: ${link.reaction!.label}'
                : link.paused
                ? 'Sharing is paused'
                : 'Sees only what you share',
            leading: const AppSymbol('partner', size: 44),
            showChevron: true,
            onTap: () => context.push(AppRoutes.partner),
          ),
      // Also after it ended: the row going would tell a stop from a pause.
      for (final link in live?.received ?? const <PartnerLink>[])
        if (!link.isPairing)
          ListRow(
            title: 'Shared with you',
            subtitle: 'Open your partner’s day',
            leading: const AppSymbol('partner', size: 44),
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

enum _Tool {
  partner('Partner', 'partner', AppRoutes.partner),
  together('Together', 'thumbs_meet', TogetherPaths.home),
  health('Health', 'health', AppRoutes.health),
  library('Library', 'library', AppRoutes.education),
  reminders('Reminders', 'reminders', AppRoutes.reminders),
  medicines('Medicines', 'medicine', AppRoutes.medicines),
  products('Period care', 'period_products', AppRoutes.periodProducts),
  painMap('Pain map', 'pain_map', AppRoutes.painMap),
  relax('Relax', 'relax_sounds', relaxPath),
  courses('Courses', 'course', coursesPath),
  patterns('Patterns', 'patterns', PatternRoutes.patterns),
  chart('Fertility chart', 'fertility_chart', StageRoutes.fertilityChart),
  contraception('Birth control', 'contraception', AppRoutes.birthControl),
  selfCare('Self-care', 'self_care', AppRoutes.selfCare),
  journal('Journal', 'journal', AppRoutes.journal),
  report('Report', 'report_for_doctor', AppRoutes.healthReport),
  review('Cycle review', 'year_review', AppRoutes.cycleReview),
  pregnancy('Pregnancy', 'goal_pregnancy', AppRoutes.pregnancy);

  const _Tool(this.label, this.symbol, this.route);

  final String label;

  /// An `AppSymbol` name.
  final String symbol;
  final String route;

  /// The likeliest first for the stage of life. After a loss nothing here is
  /// about cycles, contraception or babies; Settings still has all of it.
  static List<_Tool> order(LifeStage stage, {required bool loss}) {
    if (loss) {
      return const [
        relax,
        selfCare,
        partner,
        together,
        health,
        medicines,
        journal,
        library,
        reminders,
        report,
      ];
    }
    final first = switch (stage) {
      LifeStage.pregnant => const [
        pregnancy,
        partner,
        together,
        reminders,
        relax,
      ],
      LifeStage.tryingToConceive => const [
        chart,
        partner,
        together,
        relax,
        courses,
      ],
      LifeStage.perimenopause => const [health, relax, patterns, report],
      LifeStage.postpartum => const [
        relax,
        health,
        contraception,
        partner,
        together,
      ],
      LifeStage.cycling => const [
        partner,
        together,
        products,
        relax,
        medicines,
        painMap,
        courses,
        patterns,
        health,
      ],
    };
    // Nothing about periods while there are none, and the chart only where a
    // pregnancy is hoped for.
    final apart = {
      if (stage == LifeStage.pregnant) ...[products, contraception, patterns],
      if (stage != LifeStage.tryingToConceive) chart,
    };
    return {...first, ...values}.difference(apart).toList();
  }
}

/// Every other part of the app, each with its symbol.
class HomeTools extends ConsumerWidget {
  const HomeTools({super.key, required this.bleed});

  final double bleed;

  static const double _width = 102;
  static const double _symbol = 56;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stage = ref.watch(estimatePolicyProvider.select((p) => p.stage));
    final birth = ref.watch(
      postpartumProvider.select((s) => s.valueOrNull?.birth ?? false),
    );
    final closed = ref.watch(partnerClosedProvider) != null;
    final together = ref.watch(togetherOpenProvider);
    final tools = [
      for (final tool in _Tool.order(
        stage,
        loss: stage == LifeStage.postpartum && !birth,
      ))
        if (switch (tool) {
          _Tool.partner => !closed,
          _Tool.together => together,
          _ => true,
        })
          tool,
    ];
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    // One line of words, two once they are large.
    final words = 14 * scale * 1.25 * (scale > 1.1 ? 2 : 1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(title: 'Tools'),
        Rail(
          key: const ValueKey('home-tools'),
          height: 14 + _symbol + 8 + words.ceil() + 14,
          bleed: bleed,
          gap: 10,
          semanticLabel: 'Tools',
          itemCount: tools.length,
          itemBuilder: (context, i) =>
              _ToolTile(tools[i], width: _width * scale.clamp(1.0, 1.6)),
        ),
      ],
    );
  }
}

class _ToolTile extends StatelessWidget {
  const _ToolTile(this.tool, {required this.width});

  final _Tool tool;
  final double width;

  @override
  Widget build(BuildContext context) => SpringPressable(
    key: ValueKey('tool-${tool.name}'),
    onTap: () => context.push(tool.route),
    growth: -4,
    semanticLabel: tool.label,
    excludeChildSemantics: true,
    borderRadius: BorderRadius.circular(AppRadii.card),
    child: SizedBox(
      width: width,
      child: AppCard(
        padding: const EdgeInsets.fromLTRB(6, 14, 6, 0),
        child: Column(
          children: [
            AppSymbol(tool.symbol, size: HomeTools._symbol),
            const SizedBox(height: AppSpacing.sm),
            Flexible(
              child: Text(
                tool.label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.body(
                  fontSize: 14,
                  height: 1.25,
                  fontWeight: FontWeight.w500,
                ).copyWith(color: context.inkColor),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
