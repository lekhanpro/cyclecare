import 'dart:math' as math;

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
import 'domain/partner_help.dart' show partnerReadingList;
import 'domain/partner_topics.dart';
import 'partner_kit.dart';
import 'partner_offers_screen.dart';
import 'partner_view.dart' show articleById, openPartnerArticle;
import 'room/room_art.dart';
import 'room/room_light.dart';
import 'room/room_page.dart';
import 'room/room_parts.dart';
import 'room/room_things.dart';

// "Good to know": the partner's Learn tab, and one subject of it.

/// Learn as a bookshelf: ten books, always all ten and always in this order,
/// whatever is or was shared. See `partner_topics.dart`.
class PartnerLearnRoom extends StatelessWidget {
  const PartnerLearnRoom({super.key, this.corner});

  /// The round button at the top right.
  final Widget? corner;

  static const _shelves = [3, 3, 2, 2];

  @override
  Widget build(BuildContext context) => RoomSurface(
    builder: (context, light) => RoomScroll(
      builder: (context, _) {
        final p = RoomPalette.of(light);
        final roomy = roomIsRoomy(context);
        final top = MediaQuery.paddingOf(context).top;
        var at = 0;
        return [
          Padding(
            padding: EdgeInsets.fromLTRB(24, top + 4, 16, 0),
            child: Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      'Good to know',
                      textScaler: MediaQuery.textScalerOf(
                        context,
                      ).clamp(maxScaleFactor: 1.4),
                      style: AppTextStyles.heading(
                        fontSize: 26,
                        height: 1.15,
                        letterSpacing: -.6,
                      ).copyWith(color: p.ink),
                    ),
                  ),
                ),
                if (roomy) const _HelpLinesButton(),
                const SizedBox(width: 6),
                ?corner,
              ],
            ),
          ),
          if (!roomy)
            const Padding(
              padding: EdgeInsets.fromLTRB(24, 12, 24, 0),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: _HelpLinesButton(),
              ),
            ),
          const Padding(
            padding: EdgeInsets.fromLTRB(24, 6, 24, 12),
            child: RoomText.muted('Each card has one thing to do.'),
          ),
          if (roomy)
            for (final (row, count) in _shelves.indexed)
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: _BookShelf(
                  row: row,
                  books: partnerTopics.sublist(at, at += count),
                  light: light,
                ),
              )
          else
            for (final topic in partnerTopics)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: PartnerGroup(
                  children: [
                    ListRow(
                      key: ValueKey('partner-topic-${topic.id}'),
                      symbol: topic.symbol,
                      title: topic.title,
                      subtitle: '${partnerTopicMinutes(topic)} min',
                      showDivider: false,
                      showChevron: true,
                      onTap: () => PartnerTopicScreen.open(context, topic),
                    ),
                  ],
                ),
              ),
          for (final (i, (title, ids)) in partnerReadingList.indexed) ...[
            Padding(
              padding: EdgeInsets.fromLTRB(24, i == 0 ? 44 : 30, 24, 10),
              child: RoomHeading(
                // The books above have that name already.
                title == 'Good to know' ? 'More to read' : title,
                size: 20,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: _Reads(ids: ids, title: title, tone: _tones[i % 4]),
            ),
          ],
        ];
      },
    ),
  );

  static const _tones = [
    AppTone.rose,
    AppTone.sage,
    AppTone.violet,
    AppTone.clay,
  ];
}

class _HelpLinesButton extends StatelessWidget {
  const _HelpLinesButton();

  @override
  Widget build(BuildContext context) => GlassButton(
    key: const ValueKey('partner-help-lines'),
    label: 'Help lines',
    kind: GlassButtonKind.glass,
    compact: true,
    onPressed: () => showGetHelpSheet(context),
  );
}

class _Reads extends StatelessWidget {
  const _Reads({required this.ids, required this.title, required this.tone});
  final List<String> ids;
  final String title;
  final AppTone tone;

  @override
  Widget build(BuildContext context) {
    final articles = [for (final id in ids) ?articleById(id)];
    final scale = MediaQuery.textScalerOf(context).scale(15) / 15;
    return Rail(
      height: 168 * scale.clamp(1.0, 1.7),
      bleed: 16,
      semanticLabel: title,
      itemCount: articles.length,
      itemBuilder: (context, at) => PictureCard(
        key: ValueKey('partner-article-${articles[at].id}'),
        title: articles[at].title,
        eyebrow: '${articles[at].readMinutes} min',
        symbol: articles[at].symbol,
        tone: tone,
        width: 150,
        onTap: () => openPartnerArticle(context, articles[at]),
      ),
    );
  }
}

/// A board with books that face out, no two of a size.
class _BookShelf extends StatelessWidget {
  const _BookShelf({
    required this.row,
    required this.books,
    required this.light,
  });
  final int row;
  final List<PartnerTopic> books;
  final RoomLight light;

  /// No two of one size.
  static const _shares = [
    [1.0, .92, .96],
    [.90, .99, .93],
    [.94, 1.0],
    [.99, .93],
  ];

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final wide = box.maxWidth.clamp(0.0, 560.0);
      final plant = books.length == 2;
      final cell = (wide - 32) / 3;
      final spare = SizedBox(
        width: cell,
        child: Align(
          alignment: Alignment.bottomCenter,
          child: RoomThingView(
            item: RoomItem.plant,
            light: light,
            scale: math.min(
              1,
              (cell - 10) / roomThingSize(RoomItem.plant).width,
            ),
          ),
        ),
      );
      return Column(
        children: [
          SizedBox(
            width: wide - 32,
            height: 180,
            child: OverflowBox(
              alignment: Alignment.topCenter,
              maxHeight: 183,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (plant && row.isEven) spare,
                  for (final (i, topic) in books.indexed)
                    SizedBox(
                      width: cell,
                      child: _Book(
                        topic: topic,
                        light: light,
                        size: _Book.sizeOf(cell, _shares[row][i]),
                      ),
                    ),
                  if (plant && row.isOdd) spare,
                ],
              ),
            ),
          ),
          const RoomShelf(),
        ],
      );
    },
  );
}

class _Book extends StatelessWidget {
  const _Book({required this.topic, required this.light, required this.size});
  final PartnerTopic topic;
  final RoomLight light;
  final Size size;

  /// As rendered, or as large as [cell] lets it be, times [share].
  static Size sizeOf(double cell, double share) {
    const whole = Size(126, 181);
    final scale = math.min(1.0, (cell - 5) / whole.width) * share;
    return whole * scale;
  }

  @override
  Widget build(BuildContext context) => SpringPressable(
    key: ValueKey('partner-topic-${topic.id}'),
    onTap: () => PartnerTopicScreen.open(context, topic),
    growth: -4,
    semanticLabel: '${topic.title}, ${partnerTopicMinutes(topic)} minutes',
    excludeChildSemantics: true,
    child: Align(
      alignment: Alignment.bottomCenter,
      heightFactor: 1,
      child: SizedBox(
        width: size.width,
        height: size.height,
        child: Stack(
          clipBehavior: Clip.none,
          fit: StackFit.expand,
          children: [
            ValueListenableBuilder(
              valueListenable: RoomArt.now,
              builder: (context, art, _) {
                final item = RoomItem(
                  'book_${topic.id}',
                  topic.title,
                  ArtScene.book,
                  topic.tone,
                );
                final thing = art.things[item.id];
                return thing == null
                    ? CustomPaint(
                        painter: _BookPainter(topic.tone.seed, light.dark),
                      )
                    : OverflowBox(
                        maxWidth: double.infinity,
                        maxHeight: double.infinity,
                        alignment: Alignment.bottomCenter,
                        child: RoomThingView(
                          item: item,
                          light: light,
                          scale: size.height / thing.size.height,
                        ),
                      );
              },
            ),
            // On the label, clear of the ribbon.
            Padding(
              padding: EdgeInsets.fromLTRB(
                size.width * .215,
                size.height * .125,
                size.width * .115,
                size.height * .095,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    topic.title,
                    maxLines: 4,
                    style: AppTextStyles.body(
                      fontSize: 14,
                      height: 1.14,
                      letterSpacing: -.2,
                      fontWeight: FontWeight.w600,
                    ).copyWith(color: const Color(0xFF2B2226)),
                  ),
                  Expanded(
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      // The label is pale in every light.
                      child: Theme(
                        data: ThemeData(brightness: Brightness.light),
                        child: FittedBox(
                          child: AppSymbol(topic.symbol, size: 60),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Cloth boards with a pale label, for a book without a picture of its own.
class _BookPainter extends CustomPainter {
  const _BookPainter(this.seed, this.dark);
  final Color seed;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final base = Color.lerp(seed, const Color(0xFF3A2430), dark ? .34 : .10)!;
    final box = RRect.fromRectAndCorners(
      Offset.zero & size,
      topLeft: const Radius.circular(3),
      bottomLeft: const Radius.circular(3),
      topRight: const Radius.circular(7),
      bottomRight: const Radius.circular(7),
    );
    canvas
      ..drawRRect(
        box.shift(const Offset(3, 2)),
        Paint()
          ..color = const Color(0x55301810)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      )
      ..drawRRect(
        box,
        Paint()
          ..shader = LinearGradient(
            colors: [
              Color.lerp(base, Colors.black, .22)!,
              Color.lerp(base, Colors.white, .10)!,
              Color.lerp(base, Colors.black, .10)!,
              base,
              Color.lerp(base, Colors.white, .08)!,
            ],
            stops: const [0, .06, .115, .16, 1],
          ).createShader(Offset.zero & size),
      )
      ..drawRRect(
        RRect.fromLTRBR(
          w * .165,
          h * .055,
          w * .945,
          h * .945,
          const Radius.circular(5),
        ),
        Paint()
          ..color = Color.lerp(
            const Color(0xFFFFF8EE),
            seed,
            dark ? .30 : .16,
          )!,
      );
  }

  @override
  bool shouldRepaint(_BookPainter old) => old.seed != seed || old.dark != dark;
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
    return RoomSurface(
      builder: (context, light) => GlassPageScaffold(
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
              title: 'More to read',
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
      ),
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
