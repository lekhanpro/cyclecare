import 'package:flutter/material.dart';

import '../../core/theme/cyclecare_theme.dart';
import '../../widgets/widgets.dart';
import '../education/article_sources.dart';
import '../health/domain/urgent_advice.dart';
import '../health/presentation/get_help_sheet.dart';
import '../pregnancy/presentation/care_widgets.dart' show SourceLinks;
import 'domain/partner_about.dart';
import 'domain/partner_help.dart';
import 'domain/partner_offers.dart';
import 'partner_kit.dart';

// "How can I help?": practical offers, and how to do each one. Nothing here is
// picked from a phase or says how anybody feels.

/// Every offer: what they chose first, then general ideas.
class PartnerHelpScreen extends StatelessWidget {
  const PartnerHelpScreen({
    super.key,
    this.name,
    this.picks = const [],
    this.about = const {},
  });

  /// The person this is for, where a name is shared.
  final String? name;
  final List<HelpIdea> picks;
  final Map<AboutLine, String> about;

  static Future<void> open(
    BuildContext context, {
    String? name,
    List<HelpIdea> picks = const [],
    Map<AboutLine, String> about = const {},
  }) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => PartnerHelpScreen(name: name, picks: picks, about: about),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final chosen = [for (final pick in picks) partnerOfferFor(pick)];
    final others = [
      for (final offer in partnerOffers)
        if (!chosen.contains(offer)) offer,
    ];
    return GlassPageScaffold(
      title: 'How can I help?',
      children: [
        Semantics(
          header: true,
          child: Text(
            'Ask first. Then do one thing well.',
            style: AppTextStyles.heading(
              fontSize: 28,
              height: 1.15,
            ).copyWith(color: context.inkColor),
          ),
        ),
        if (about[AboutLine.notThis] case final words?) ...[
          const SizedBox(height: AppSpacing.lg),
          AboutWords(line: AboutLine.notThis, words: words),
        ],
        const SectionGap(),
        if (chosen.isNotEmpty) ...[
          SectionHeader(title: '${name ?? 'Your partner'} chose these'),
          _grid(chosen),
          const SectionGap(large: true),
        ],
        const SectionHeader(
          title: 'General ideas',
          subtitle: 'For any day, and for anybody',
        ),
        _grid(others),
        const SectionGap(large: true),
        const PainHelpCard(),
      ],
    );
  }

  Widget _grid(List<PartnerOffer> offers) => PictureGrid(
    itemCount: offers.length,
    itemBuilder: (context, i, width) =>
        PartnerOfferCard(offer: offers[i], width: width, about: about),
  );
}

/// An offer as a card with its picture, for a rail or a grid.
class PartnerOfferCard extends StatelessWidget {
  const PartnerOfferCard({
    super.key,
    required this.offer,
    this.width = PictureShelf.width,
    this.about = const {},
  });

  final PartnerOffer offer;
  final double width;
  final Map<AboutLine, String> about;

  @override
  Widget build(BuildContext context) => PictureCard(
    key: ValueKey('partner-offer-${offer.id}'),
    title: offer.title,
    tone: offer.tone,
    picture: PaperArt(offer.scene, tone: offer.tone),
    width: width,
    height: PictureShelf.height,
    onTap: () => PartnerOfferScreen.open(context, offer, about: about),
  );
}

/// One offer: the question to ask, then how to do it.
class PartnerOfferScreen extends StatelessWidget {
  const PartnerOfferScreen({
    super.key,
    required this.offer,
    this.about = const {},
  });

  final PartnerOffer offer;
  final Map<AboutLine, String> about;

  static Future<void> open(
    BuildContext context,
    PartnerOffer offer, {
    Map<AboutLine, String> about = const {},
  }) => Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => PartnerOfferScreen(offer: offer, about: about),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final roles = offer.tone.of(context);
    final known = [
      for (final line in offer.about)
        if (about[line] case final words?) (line, words),
    ];
    return GlassPageScaffold(
      title: 'How to help',
      children: [
        TonedPane(
          tone: offer.tone,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.xl,
                  AppSpacing.xl,
                  AppSpacing.xl,
                  AppSpacing.xs,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        offer.title,
                        style: AppTextStyles.heading(
                          fontSize: 30,
                          height: 1.12,
                        ).copyWith(color: context.inkColor),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                    Text(
                      'Start by asking',
                      style: AppTextStyles.body(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ).copyWith(color: roles.ink),
                    ),
                    const SizedBox(height: AppSpacing.xs + 2),
                    SayBubble(offer.ask, size: 19),
                  ],
                ),
              ),
              SizedBox(
                height: 172,
                child: PaperArt(offer.scene, tone: offer.tone),
              ),
            ],
          ),
        ),
        for (final (line, words) in known) ...[
          const SizedBox(height: AppSpacing.md),
          AboutWords(line: line, words: words),
        ],
        const SectionGap(large: true),
        const SectionHeader(title: 'If it is a yes'),
        for (final (i, step) in offer.steps.indexed)
          _Step(number: i + 1, text: step, tone: offer.tone),
        const SectionGap(),
        const SectionHeader(title: 'If it is a no'),
        const PartnerText(partnerOfferNo, size: 16),
        if (offer.forPain) ...[
          const SectionGap(large: true),
          const PainHelpCard(),
        ],
        if (offer.sources.isNotEmpty) ...[
          const SectionGap(large: true),
          PartnerSources(offer.sources),
        ],
      ],
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.number, required this.text, required this.tone});
  final int number;
  final String text;
  final AppTone tone;

  @override
  Widget build(BuildContext context) {
    final roles = tone.of(context);
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: roles.surface,
                shape: BoxShape.circle,
              ),
              child: Text(
                '$number',
                // It counts, and grows no wider than its disc.
                textScaler: TextScaler.noScaling,
                style: AppTextStyles.heading(
                  fontSize: 16,
                ).copyWith(color: roles.ink),
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 5),
                child: PartnerText(text, size: 16),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A line the person wrote about themself, beside what it is useful for.
class AboutWords extends StatelessWidget {
  const AboutWords({super.key, required this.line, required this.words});
  final AboutLine line;
  final String words;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Row(
      children: [
        AppSymbol(line.symbol, size: 44),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              PartnerText.muted(line.label, size: 13),
              PartnerText(words, size: 16, strong: true),
            ],
          ),
        ),
      ],
    ),
  );
}

/// When pain needs more than a heat pad, in the words the app gives the person
/// who has it (`urgent_advice.dart`, `comfort_tips.dart`).
class PainHelpCard extends StatelessWidget {
  const PainHelpCard({super.key});

  @override
  Widget build(BuildContext context) => PartnerHelpPane(
    title: 'When pain needs help',
    lines: [
      ...urgentAdvice(UrgentReason.severePain).body,
      'If pain keeps getting in the way of normal days, a doctor should hear '
          'about it. Offer to come along.',
    ],
    onHelp: () => showGetHelpSheet(context, reason: UrgentReason.severePain),
  );
}

/// What to act on, line by line, with the way to the numbers under it.
class PartnerHelpPane extends StatelessWidget {
  const PartnerHelpPane({
    super.key,
    required this.title,
    required this.lines,
    required this.onHelp,
    this.numbers,
  });

  final String title;
  final List<String> lines;
  final VoidCallback onHelp;

  /// Numbers to stand on the card itself.
  final Widget? numbers;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.all(AppSpacing.xl),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const AppSymbol('help_now', size: 44),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  title,
                  style: AppTextStyles.heading(
                    fontSize: 20,
                    height: 1.2,
                  ).copyWith(color: context.inkColor),
                ),
              ),
            ),
          ],
        ),
        for (final line in lines)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.md),
            child: PartnerText(line),
          ),
        const SizedBox(height: AppSpacing.lg),
        if (numbers != null) ...[
          numbers!,
          const SizedBox(height: AppSpacing.sm),
        ],
        GlassButton(
          key: const ValueKey('partner-get-help'),
          label: numbers == null ? 'Numbers to call' : 'All numbers',
          kind: GlassButtonKind.tonal,
          expand: true,
          onPressed: onHelp,
        ),
      ],
    ),
  );
}

/// Where the statements on a page come from.
class PartnerSources extends StatelessWidget {
  const PartnerSources(this.sources, {super.key});
  final List<ArticleSource> sources;

  @override
  Widget build(BuildContext context) => SourceLinks(
    title: 'Where this comes from',
    sources: [
      for (final source in sources)
        ('${source.publisher}: ${source.title}', source.url),
    ],
  );
}

/// The one thing to do now, large: what it is, the question to ask, and the way
/// to how it is done.
class PartnerNowCard extends StatelessWidget {
  const PartnerNowCard({
    super.key,
    required this.offer,
    this.name,
    this.picks = const [],
    this.about = const {},
  });

  final PartnerOffer offer;

  /// What the other person chose. Empty says that this is a general idea.
  final List<HelpIdea> picks;
  final String? name;
  final Map<AboutLine, String> about;

  @override
  Widget build(BuildContext context) {
    final roles = offer.tone.of(context);
    return TonedPane(
      tone: offer.tone,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xl,
              AppSpacing.xl,
              AppSpacing.xl,
              0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  picks.isEmpty
                      ? 'A general idea for today'
                      : '${name ?? 'Your partner'} chose this',
                  style: AppTextStyles.body(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ).copyWith(color: roles.ink),
                ),
                const SizedBox(height: AppSpacing.xs),
                Semantics(
                  header: true,
                  child: Text(
                    offer.title,
                    key: const ValueKey('partner-now'),
                    style: AppTextStyles.heading(
                      fontSize: 31,
                      height: 1.1,
                    ).copyWith(color: context.inkColor),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                SayBubble(offer.ask),
              ],
            ),
          ),
          SizedBox(
            height: 176,
            child: PaperArt(offer.scene, tone: offer.tone),
          ),
          // On the ground of the picture, so the card reads as one piece.
          ColoredBox(
            color: context.cardColor.withValues(
              alpha: context.isDark ? 0.55 : 0.72,
            ),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  GlassButton(
                    key: const ValueKey('partner-now-open'),
                    label: 'How to do it',
                    expand: true,
                    onPressed: () => PartnerOfferScreen.open(
                      context,
                      offer,
                      about: about,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  GlassButton(
                    key: const ValueKey('partner-more-help'),
                    label: 'How can I help?',
                    kind: GlassButtonKind.tonal,
                    expand: true,
                    onPressed: () => PartnerHelpScreen.open(
                      context,
                      name: name,
                      picks: picks,
                      about: about,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
