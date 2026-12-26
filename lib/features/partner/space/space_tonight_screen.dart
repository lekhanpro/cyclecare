import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../application/partner_space_controller.dart';
import '../domain/partner_help.dart';
import '../domain/shared_space.dart';
import '../partner_kit.dart';
import 'space_kit.dart';

/// "Tonight I would like": the owner picks, the partner sees it until midnight.
class SpaceTonightScreen extends ConsumerWidget {
  const SpaceTonightScreen({
    super.key,
    required this.linkId,
    required this.who,
  });
  final String linkId;
  final String who;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final actions = ref.read(partnerSpaceActionsProvider(linkId));
    return SpacePage(
      linkId: linkId,
      title: 'Tonight',
      builder: (context, view) {
        final asked = {for (final a in view.asks) a.wish: a};
        final replies = [
          for (final a in view.asks)
            if (a.reply != null) a,
        ];
        return [
          const SpaceQuestionText('Tonight I would like'),
          const SizedBox(height: AppSpacing.xs),
          PartnerText.muted(
            '${startOf(who)} sees what you pick until midnight. Then it is '
            'gone. Tap again to take it off.',
            size: 15,
          ),
          if (replies.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.lg),
            PartnerGroup(
              children: [
                for (final (i, a) in replies.indexed)
                  ListRow(
                    symbol: helpIdeaSymbol(a.wish),
                    title: a.reply!.label,
                    subtitle: a.wish.label,
                    showDivider: i < replies.length - 1,
                  ),
              ],
            ),
          ],
          const SizedBox(height: AppSpacing.xl),
          ChoiceGrid(
            children: [
              for (final wish in HelpIdea.values)
                PictureChoice(
                  key: ValueKey('space-wish-${wish.name}'),
                  title: wish.label,
                  symbol: helpIdeaSymbol(wish),
                  exclusive: false,
                  selected: asked.containsKey(wish),
                  onTap: () => doInSpace(
                    context,
                    () => asked[wish] == null
                        ? actions.ask(wish)
                        : actions.unask(asked[wish]!.id),
                  ),
                ),
            ],
          ),
        ];
      },
    );
  }
}

/// The same on the partner's side: what was picked for tonight, with two plain
/// answers. Not there at all when nothing was.
class SpaceAsksCard extends ConsumerWidget {
  const SpaceAsksCard({
    super.key,
    required this.linkId,
    required this.who,
    required this.asks,
  });
  final String linkId;
  final String who;
  final List<AskView> asks;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final actions = ref.read(partnerSpaceActionsProvider(linkId));
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SpaceQuestionText('Tonight ${spaceName(who)} would like', size: 20),
          for (final ask in asks) ...[
            const SizedBox(height: AppSpacing.lg),
            Row(
              children: [
                AppSymbol(helpIdeaSymbol(ask.wish), size: 48),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: PartnerText(ask.wish.label, size: 17, strong: true),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [
                for (final reply in AskReply.values)
                  ItemPill(
                    key: ValueKey('space-reply-${ask.wish.name}-${reply.id}'),
                    label: reply.label,
                    semanticLabel: '${reply.label}, to ${ask.wish.label}',
                    icon: switch (reply) {
                      AskReply.onIt => AppIcons.check,
                      AskReply.notToday => AppIcons.minus,
                    },
                    exclusive: true,
                    selected: ask.reply == reply,
                    onTap: () => doInSpace(
                      context,
                      () => actions.reply(ask.id, reply),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
