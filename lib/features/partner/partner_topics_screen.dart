import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../core/services/haptics.dart';
import '../../core/theme/cyclecare_theme.dart';
import '../../widgets/swipe_pages.dart';
import '../../widgets/widgets.dart';
import '../health/application/help_region_controller.dart';
import '../health/domain/help_lines.dart';
import '../health/domain/urgent_advice.dart';
import '../health/presentation/get_help_sheet.dart';
import '../pregnancy/presentation/care_widgets.dart' show openExternal;
import 'domain/partner_topics.dart';
import 'partner_kit.dart';
import 'partner_offers_screen.dart';
import 'partner_view.dart' show articleById, openPartnerArticle;

// "Good to know": the partner's Learn tab, and one subject of it.

/// Every subject, always, in the same order. See `partner_topics.dart`.
class PartnerTopicGrid extends StatelessWidget {
  const PartnerTopicGrid({super.key});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SectionHeader(
        title: 'Good to know',
        subtitle: 'Five minutes at most. One idea a card, one thing to do.',
      ),
      PictureGrid(
        itemCount: partnerTopics.length,
        itemBuilder: (context, i, width) {
          final topic = partnerTopics[i];
          return PictureCard(
            key: ValueKey('partner-topic-${topic.id}'),
            title: topic.title,
            eyebrow: '${partnerTopicMinutes(topic)} min',
            symbol: topic.symbol,
            tone: topic.tone,
            width: width,
            onTap: () => PartnerTopicScreen.open(context, topic),
          );
        },
      ),
    ],
  );
}

/// One subject: cards to swipe, then when to get help, longer reads and sources.
class PartnerTopicScreen extends StatefulWidget {
  const PartnerTopicScreen({super.key, required this.topic, this.page = 0});
  final PartnerTopic topic;
  final int page;

  static Future<void> open(BuildContext context, PartnerTopic topic) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => PartnerTopicScreen(topic: topic),
        ),
      );

  @override
  State<PartnerTopicScreen> createState() => _PartnerTopicScreenState();
}

class _PartnerTopicScreenState extends State<PartnerTopicScreen> {
  late int _page = widget.page.clamp(0, _count - 1);
  final _scroll = ScrollController();

  PartnerTopic get _topic => widget.topic;
  int get _count => _topic.cards.length + (_topic.help == null ? 0 : 1);

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _go(int page) {
    if (page == _page) return;
    Haptics.selection();
    setState(() => _page = page);
    // The next card starts at its top, also after a long one.
    if (_scroll.hasClients && _scroll.offset > 0) {
      _scroll.jumpTo(0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final topic = _topic;
    final help = topic.help;
    final last = _page == _count - 1;
    final articles = [for (final id in topic.articles) ?articleById(id)];
    return GlassPageScaffold(
      title: topic.title,
      controller: _scroll,
      bottomBar: Row(
        children: [
          if (_page > 0) ...[
            GlassIconButton(
              key: const ValueKey('partner-topic-back'),
              icon: AppIcons.back,
              semanticLabel: 'Previous card',
              onTap: () => _go(_page - 1),
            ),
            const SizedBox(width: AppSpacing.md),
          ],
          Expanded(
            child: PrimaryButton(
              key: const ValueKey('partner-topic-next'),
              label: last ? 'Done' : 'Next',
              icon: last ? AppIcons.check : AppIcons.arrowForward,
              onPressed: () =>
                  last ? Navigator.of(context).pop() : _go(_page + 1),
            ),
          ),
        ],
      ),
      children: [
        _Progress(index: _page, count: _count),
        const SizedBox(height: AppSpacing.md),
        SwipePages(
          index: _page,
          count: _count,
          onChanged: _go,
          builder: (context, i) => i < topic.cards.length
              ? _TopicPage(card: topic.cards[i], tone: topic.tone)
              : _HelpPage(topic: topic, help: help!),
        ),
        // Under every card and never only at the end: somebody may need it now.
        if (help == null || _page < topic.cards.length) ...[
          const SectionGap(),
          PartnerGroup(
            children: [
              ListRow(
                key: const ValueKey('partner-topic-help'),
                symbol: 'help_now',
                title: help?.title ?? 'Get help',
                subtitle: help == null ? 'Numbers to call, by country' : null,
                showDivider: false,
                showChevron: true,
                onTap: () => help == null
                    ? showGetHelpSheet(context)
                    : _go(topic.cards.length),
              ),
            ],
          ),
        ],
        if (articles.isNotEmpty) ...[
          const SectionGap(large: true),
          PartnerGroup(
            title: 'Longer reads',
            children: [
              for (final article in articles)
                ListRow(
                  symbol: article.symbol,
                  title: article.title,
                  subtitle: '${article.readMinutes} min',
                  showDivider: false,
                  showChevron: true,
                  onTap: () => openPartnerArticle(context, article),
                ),
            ],
          ),
        ],
        const SectionGap(large: true),
        PartnerSources(topic.sources),
        const SizedBox(height: AppSpacing.md),
        const PartnerText.muted(
          'General information, not advice about one person. It has not been '
          'reviewed by a clinician.',
          size: 13,
        ),
      ],
    );
  }
}

class _TopicPage extends StatelessWidget {
  const _TopicPage({required this.card, required this.tone});
  final TopicCard card;
  final AppTone tone;

  @override
  Widget build(BuildContext context) {
    final roles = tone.of(context);
    return TonedPane(
      tone: tone,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(child: AppSymbol(card.symbol, size: 148)),
                const SizedBox(height: AppSpacing.xxl),
                Semantics(
                  header: true,
                  child: Text(
                    card.idea,
                    style: AppTextStyles.heading(
                      fontSize: 26,
                      height: 1.15,
                    ).copyWith(color: context.inkColor),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                PartnerText(card.text, size: 17),
              ],
            ),
          ),
          // The part to take away, on a ground of its own.
          MergeSemantics(
            child: ColoredBox(
              color: context.cardColor.withValues(
                alpha: context.isDark ? 0.55 : 0.72,
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 18, 24, 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'One thing to do',
                      style: AppTextStyles.body(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ).copyWith(color: roles.ink),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    PartnerText(card.action, size: 17, strong: true),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HelpPage extends StatelessWidget {
  const _HelpPage({required this.topic, required this.help});
  final PartnerTopic topic;
  final TopicHelp help;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      PartnerHelpPane(
        title: help.title,
        lines: help.lines,
        numbers: help.numbers == TopicNumbers.none
            ? null
            : PartnerHelpNumbers(help.numbers),
        onHelp: () => showGetHelpSheet(
          context,
          reason: switch (topic.id) {
            'cramps' => UrgentReason.severePain,
            'heavy' => UrgentReason.heavyBleeding,
            'pregnancy' => UrgentReason.pregnancy,
            // The rest is written to a partner. The sheet speaks to the person.
            _ => null,
          },
        ),
      ),
      if (help.links.isNotEmpty || topic.id == 'yourself') ...[
        const SectionGap(),
        PartnerGroup(
          children: [
            if (topic.id == 'yourself')
              ListRow(
                symbol: 'privacy_lock',
                title: 'Sharing safely',
                showDivider: false,
                showChevron: true,
                onTap: () => context.push(AppRoutes.partnerSafety),
              ),
            for (final (title, text, url) in help.links)
              ListRow(
                icon: AppIcons.external,
                title: title,
                subtitle: text,
                showDivider: false,
                semanticLabel: '$title, opens your browser',
                onTap: () => openExternal(context, url),
              ),
          ],
        ),
      ],
    ],
  );
}

/// The numbers of the person's country that matter most here, from the app's
/// checked list. A country without one gets the way to find it, as in Get help.
class PartnerHelpNumbers extends ConsumerWidget {
  const PartnerHelpNumbers(this.kind, {super.key});
  final TopicNumbers kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final region = ref.watch(helpRegionProvider);
    final crisis = kind == TopicNumbers.crisis;
    final numbers = [
      if (crisis) ?region.crisis,
      ?region.emergency,
      if (!crisis) ?region.health,
    ];
    Future<void> open(Uri uri, String fallback) async {
      var ok = false;
      try {
        ok = await ref.read(helpLauncherProvider)(uri);
      } catch (_) {
        // Said below: the number stays readable either way.
      }
      if (!ok && context.mounted) {
        showAppToast(context, message: fallback, kind: ToastKind.info);
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final number in numbers) ...[
          ActionTile(
            symbol: 'phone_call',
            title: '${number.label}: ${number.number}',
            subtitle: number.note ?? region.name,
            trailing: const SizedBox.shrink(),
            onTap: () => open(
              Uri(scheme: 'tel', path: number.dialable),
              'Could not open the phone app. Dial ${number.number}.',
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        if (region.emergency == null)
          const Padding(
            padding: EdgeInsets.only(bottom: AppSpacing.md),
            child: PartnerText(
              'CycleCare has no checked numbers for your country. Call your '
              'local emergency number. 112 works on mobile phones in many '
              'countries.',
              strong: true,
            ),
          ),
        if (crisis && region.crisis == null) ...[
          ActionTile(
            icon: AppIcons.external,
            title: 'Find a crisis line',
            subtitle: 'findahelpline.com, opens in your browser',
            trailing: const SizedBox.shrink(),
            onTap: () => open(
              Uri.parse(findAHelplineUrl),
              'Could not open the page. Go to findahelpline.com.',
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
      ],
    );
  }
}

/// How far along, as short bars across the top.
class _Progress extends StatelessWidget {
  const _Progress({required this.index, required this.count});
  final int index;
  final int count;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Card ${index + 1} of $count',
    excludeSemantics: true,
    child: Row(
      children: [
        for (var i = 0; i < count; i++) ...[
          if (i > 0) const SizedBox(width: 5),
          Expanded(
            child: AnimatedContainer(
              duration: Motion.of(context)(AppDurations.fast),
              height: 5,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadii.pill),
                color: i <= index
                    ? context.accent.fill
                    : context.mutedColor.withValues(alpha: 0.25),
              ),
            ),
          ),
        ],
      ],
    ),
  );
}
