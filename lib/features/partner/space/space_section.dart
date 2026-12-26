import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../application/partner_space_controller.dart';
import '../domain/shared_space.dart';
import '../domain/space_catalog.dart';
import '../partner_kit.dart';
import 'space_kit.dart';
import 'space_options.dart';
import 'space_plans_screen.dart';
import 'space_question_screen.dart';
import 'space_start_screen.dart';
import 'space_tonight_screen.dart';

/// The space for two of one link, for the page that is about that link, on
/// either side.
///
/// Nothing at all without a partner server or without such a link. One sentence
/// while it cannot be used. It brings no space of its own above or below.
class SpaceSection extends ConsumerWidget {
  const SpaceSection({super.key, required this.linkId, required this.name});
  final String linkId;

  /// What the other person is called, as this phone knows it. May be empty.
  final String name;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(partnerSpaceProvider(linkId));
    if (view == null) return const SizedBox.shrink();
    final who = spaceName(name);
    void open(Widget page) => Navigator.of(
      context,
    ).push<void>(MaterialPageRoute(builder: (_) => page));
    void options() => showSpaceOptions(context, linkId: linkId, who: who);

    return Column(
      key: const ValueKey('space-section'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // A heading is large already. Any larger and "Options" has no room.
        MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.5,
          child: SectionHeader(
            title: 'You and $who',
            actionLabel: view.gate == SpaceGate.off ? null : 'Options',
            onAction: view.gate == SpaceGate.off ? null : options,
          ),
        ),
        switch (view.gate) {
          SpaceGate.off => _Offer(
            who: who,
            onOpen: () => open(
              SpaceStartScreen(linkId: linkId, who: who, isOwner: view.isOwner),
            ),
          ),
          SpaceGate.open => _Open(
            view: view,
            linkId: linkId,
            who: who,
            onOpen: open,
          ),
          _ => SpaceClosedCard(gate: view.gate),
        },
      ],
    );
  }
}

class _Offer extends StatelessWidget {
  const _Offer({required this.who, required this.onOpen});
  final String who;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.all(AppSpacing.lg),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Row(
          children: [
            AppSymbol('two_voices', size: 48),
            SizedBox(width: AppSpacing.sm),
            AppSymbol('picnic', size: 48),
            SizedBox(width: AppSpacing.sm),
            AppSymbol('candle', size: 48),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        const PartnerText('A small space for two', size: 17, strong: true),
        const SizedBox(height: AppSpacing.xxs),
        const PartnerText.muted(
          'A question, plans, and a wish for tonight. It is off until you both '
          'turn it on.',
        ),
        const SizedBox(height: AppSpacing.md),
        GlassButton(
          key: const ValueKey('space-look'),
          label: 'Have a look',
          kind: GlassButtonKind.tonal,
          onPressed: onOpen,
        ),
      ],
    ),
  );
}

class _Open extends ConsumerWidget {
  const _Open({
    required this.view,
    required this.linkId,
    required this.who,
    required this.onOpen,
  });
  final SpaceView view;
  final String linkId;
  final String who;
  final void Function(Widget page) onOpen;

  /// The next plans in a few words, soonest first.
  String get _plansLine {
    if (view.plans.isEmpty) return 'An idea, and a day if you like';
    final first = view.plans.first.title;
    final more = view.plans.length - 1;
    return more == 0 ? first : '$first, and $more more';
  }

  /// "A quiet evening, a hug"
  String get _wishes {
    final words = [
      for (final a in view.asks) a.wish.label,
    ].join(', ').toLowerCase();
    return startOf(words);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final question = view.question;
    void openQuestion() =>
        onOpen(SpaceQuestionScreen(linkId: linkId, who: who));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!view.isOwner && view.asks.isNotEmpty) ...[
          SpaceAsksCard(linkId: linkId, who: who, asks: view.asks),
          const SizedBox(height: AppSpacing.md),
        ],
        _QuestionCard(
          question: question?.text,
          symbols: [
            for (final id in question?.picks ?? const <String>[])
              spacePicks[id]!.symbol,
          ],
          opened: view.opened.isNotEmpty,
          onTap: openQuestion,
        ),
        const SizedBox(height: AppSpacing.md),
        GlassGroup(
          padding: EdgeInsets.zero,
          dividerInset: AppSpacing.lg + 44 + AppSpacing.md,
          children: [
            ListRow(
              key: const ValueKey('space-plans'),
              symbol: 'picnic',
              title: 'Plans',
              subtitle: _plansLine,
              showDivider: view.isOwner,
              showChevron: true,
              onTap: () => onOpen(SpacePlansScreen(linkId: linkId, who: who)),
            ),
            if (view.isOwner)
              ListRow(
                key: const ValueKey('space-tonight'),
                symbol: 'candle',
                title: 'Tonight I would like',
                subtitle: view.asks.isEmpty
                    ? 'For this evening only'
                    : _wishes,
                showDivider: false,
                showChevron: true,
                onTap: () =>
                    onOpen(SpaceTonightScreen(linkId: linkId, who: who)),
              ),
          ],
        ),
      ],
    );
  }
}

class _QuestionCard extends StatelessWidget {
  const _QuestionCard({
    required this.question,
    required this.symbols,
    required this.opened,
    required this.onTap,
  });

  /// Null when there have been enough for now.
  final String? question;
  final List<String> symbols;
  final bool opened;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final roles = AppTone.honey.of(context);
    final radius = BorderRadius.circular(AppRadii.card);
    final small = question == null
        ? opened
              ? 'You can still read what you both said'
              : 'There are more in a few days'
        : 'A question for you two, if you like';
    final words = question ?? 'That is enough for now';
    return SpringPressable(
      key: const ValueKey('space-question'),
      onTap: onTap,
      growth: -4,
      borderRadius: radius,
      semanticLabel: '$small. $words',
      excludeChildSemantics: true,
      child: DecoratedBox(
        decoration: tonedGlass(context, AppTone.honey, radius),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                small,
                style: AppTextStyles.body(
                  fontSize: 13,
                  height: 1.35,
                  fontWeight: FontWeight.w600,
                ).copyWith(color: roles.ink),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                words,
                style: AppTextStyles.heading(
                  fontSize: 23,
                  height: 1.22,
                ).copyWith(color: context.inkColor),
              ),
              if (symbols.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.lg),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [for (final s in symbols) AppSymbol(s, size: 48)],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
