import 'package:flutter/material.dart';

import '../../core/services/haptics.dart';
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
import 'room/room_art.dart';
import 'room/room_light.dart';
import 'room/room_page.dart';
import 'room/room_parts.dart';
import 'room/room_things.dart';
import 'room/room_view.dart';

// "How can I help?": practical offers, and how to do each one. Nothing here is
// picked from a phase or says how anybody feels.

/// Every offer on shelves: what they chose first, then general ideas.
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
  Widget build(BuildContext context) => RoomSurface(
    builder: (context, light) {
      final p = RoomPalette.of(light);
      final (chosen, others) = partnerOffersFor(picks);
      Widget wall(Widget child, {double gap = AppSpacing.xxl}) => Padding(
        padding: EdgeInsets.fromLTRB(24, gap, 24, 0),
        child: child,
      );
      return Scaffold(
        backgroundColor: Colors.transparent,
        body: RoomScroll(
          builder: (context, _) => [
            const RoomTopBar(title: 'How can I help?'),
            wall(
              Text(
                'Ask first. Then do one thing well.',
                style: roomSay(34, p.ink, height: 1.12),
              ),
              gap: AppSpacing.md,
            ),
            if (about[AboutLine.notThis] case final words?)
              wall(TapedNote(line: AboutLine.notThis, words: words)),
            if (chosen.isNotEmpty) ...[
              wall(
                RoomHeading('${name ?? 'Your partner'} chose these'),
                gap: AppSpacing.xxxl,
              ),
              ..._shelves(context, light, chosen),
            ],
            wall(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const RoomHeading('General ideas'),
                  if (chosen.isNotEmpty)
                    const RoomText.muted('For any day, and for anybody'),
                ],
              ),
              gap: AppSpacing.xxxl,
            ),
            ..._shelves(context, light, others),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 36, 16, 0),
              child: PainHelpCard(),
            ),
          ],
        ),
      );
    },
  );

  List<Widget> _shelves(
    BuildContext context,
    RoomLight light,
    List<PartnerOffer> offers,
  ) {
    final roomy = roomIsRoomy(context);
    final across = !roomy
        ? 1
        : MediaQuery.sizeOf(context).width >= 560
        ? 4
        : 3;
    return [
      for (var i = 0; i < offers.length; i += across)
        Padding(
          padding: EdgeInsets.only(top: i == 0 ? 12 : 26),
          child: _OfferShelf(
            offers: offers.sublist(i, (i + across).clamp(0, offers.length)),
            across: across,
            light: light,
            onOpen: (offer) => PartnerOfferScreen.open(
              context,
              offer,
              name: name,
              picks: picks,
              about: about,
            ),
          ),
        ),
    ];
  }
}

/// All twelve in the order somebody should meet them: their own picks, then the
/// rest.
(List<PartnerOffer> chosen, List<PartnerOffer> others) partnerOffersFor(
  List<HelpIdea> picks,
) {
  final chosen = [for (final pick in picks) partnerOfferFor(pick)];
  return (
    chosen,
    [
      for (final offer in partnerOffers)
        if (!chosen.contains(offer)) offer,
    ],
  );
}

class _OfferShelf extends StatelessWidget {
  const _OfferShelf({
    required this.offers,
    required this.across,
    required this.light,
    required this.onOpen,
  });
  final List<PartnerOffer> offers;
  final int across;
  final RoomLight light;
  final ValueChanged<PartnerOffer> onOpen;

  static const double _high = 118;

  @override
  Widget build(BuildContext context) {
    final p = RoomPalette.of(light);
    return LayoutBuilder(
      builder: (context, box) {
        final cell = (box.maxWidth - 16) / across;
        return Stack(
          children: [
            const Positioned(left: 0, right: 0, top: _high, child: RoomShelf()),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final offer in offers)
                    SizedBox(
                      width: cell,
                      child: SpringPressable(
                        key: ValueKey('partner-offer-${offer.id}'),
                        onTap: () => onOpen(offer),
                        growth: -4,
                        semanticLabel: RoomItem.offer(offer).name,
                        excludeChildSemantics: true,
                        child: Column(
                          children: [
                            SizedBox(
                              height: _high + 3,
                              child: Align(
                                alignment: Alignment.bottomCenter,
                                child: _fitted(offer, cell - 8, _high - 6),
                              ),
                            ),
                            const SizedBox(height: 22),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                              ),
                              child: Text(
                                RoomItem.offer(offer).name,
                                textAlign: TextAlign.center,
                                style: AppTextStyles.body(
                                  fontSize: 15,
                                  height: 1.2,
                                  fontWeight: FontWeight.w600,
                                ).copyWith(color: p.ink),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _fitted(PartnerOffer offer, double wide, double high) {
    final item = RoomItem.offer(offer);
    final size = roomThingSize(item);
    final scale = [
      1.0,
      wide / size.width,
      high / size.height,
    ].reduce((a, b) => a < b ? a : b);
    return RoomThingView(item: item, light: light, scale: scale, alive: false);
  }
}

/// One offer, seen from close by: the thing itself, the question to ask, then how
/// to do it. A swipe over the things goes to the next one.
class PartnerOfferScreen extends StatefulWidget {
  const PartnerOfferScreen({
    super.key,
    required this.offer,
    this.name,
    this.picks = const [],
    this.about = const {},
  });

  final PartnerOffer offer;
  final String? name;
  final List<HelpIdea> picks;
  final Map<AboutLine, String> about;

  static Future<void> open(
    BuildContext context,
    PartnerOffer offer, {
    String? name,
    List<HelpIdea> picks = const [],
    Map<AboutLine, String> about = const {},
  }) => Navigator.of(context).push(
    RoomRoute<void>(
      builder: (_) => PartnerOfferScreen(
        offer: offer,
        name: name,
        picks: picks,
        about: about,
      ),
    ),
  );

  @override
  State<PartnerOfferScreen> createState() => _PartnerOfferScreenState();
}

class _PartnerOfferScreenState extends State<PartnerOfferScreen> {
  late final List<PartnerOffer> _all = [
    ...partnerOffersFor(widget.picks).$1,
    ...partnerOffersFor(widget.picks).$2,
  ];
  late int _at = _all.indexOf(widget.offer).clamp(0, _all.length - 1);
  late final PageController _pages = PageController(
    initialPage: _at,
    viewportFraction: _share,
  );

  /// How much of the page one thing takes, so that its neighbours are cut by the
  /// edges.
  static const double _share = .60;

  PartnerOffer get _offer => _all[_at];

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RoomSurface(
    builder: (context, light) => Scaffold(
      backgroundColor: Colors.transparent,
      body: Stack(
        children: [
          RoomScroll(
            roomHeight: 360,
            builder: (context, scroll) => [
              if (roomIsRoomy(context))
                _near(context, light, scroll)
              else
                _plain(context, light),
              ..._words(context, light),
            ],
          ),
          PositionedDirectional(
            start: 12,
            top: MediaQuery.paddingOf(context).top + 4,
            child: RoomRoundButton(
              key: const ValueKey('room-back'),
              icon: AppIcons.back,
              label: 'Back',
              onTap: () => Navigator.of(context).maybePop(),
            ),
          ),
        ],
      ),
    ),
  );

  // ── The sill from close by ────────────────────────────────────────────────

  Widget _near(
    BuildContext context,
    RoomLight light,
    ValueNotifier<double> scroll,
  ) {
    const zoom = 1.72;
    final wide = MediaQuery.sizeOf(context).width.clamp(0.0, 560.0);
    final frame = RoomView.frameOf();
    final k = wide / RoomFrame.width;
    final top = MediaQuery.paddingOf(context).top;
    // The things stand here.
    final sill = top + 292 * k;
    final foot = frame.front * k * zoom;
    return SizedBox(
      height: sill + (frame.edge - frame.front) * k * zoom + 4,
      child: ClipRect(
        child: Stack(
          alignment: Alignment.topCenter,
          children: [
            Positioned(
              top: sill - foot,
              left: (MediaQuery.sizeOf(context).width - wide * zoom) / 2,
              child: RoomView(
                light: light,
                width: wide * zoom,
                detail: 1 / zoom,
                scroll: scroll,
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: sill - 250 * k,
              height: 250 * k + 26,
              child: PageView.builder(
                key: const ValueKey('partner-offer-pages'),
                controller: _pages,
                itemCount: _all.length,
                onPageChanged: (i) {
                  Haptics.selection();
                  setState(() => _at = i);
                },
                itemBuilder: (context, i) {
                  final item = RoomItem.offer(_all[i]);
                  final size = roomThingSize(item);
                  final scale = [
                    1.9 * k,
                    234 * k / size.width,
                    222 * k / size.height,
                  ].reduce((a, b) => a < b ? a : b);
                  final thing = RoomThingView(
                    item: item,
                    light: light,
                    scale: scale,
                  );
                  return Semantics(
                    label: '${_all[i].title}. ${i + 1} of ${_all.length}',
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: i == _at
                            ? Hero(tag: 'room-${item.id}', child: thing)
                            : thing,
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _plain(BuildContext context, RoomLight light) {
    final item = RoomItem.offer(_offer);
    return Padding(
      padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top + 56),
      child: Column(
        children: [
          RoomThingView(item: item, light: light, scale: 1.2),
          const RoomShelf(),
        ],
      ),
    );
  }

  // ── What to say and do ────────────────────────────────────────────────────

  List<Widget> _words(BuildContext context, RoomLight light) {
    final p = RoomPalette.of(light);
    final offer = _offer;
    final chosen = offer.idea != null && widget.picks.contains(offer.idea);
    final known = [
      for (final line in offer.about)
        if (widget.about[line] case final words?) (line, words),
    ].take(2).toList();
    Widget wall(Widget child, {double gap = AppSpacing.xxl}) => Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Padding(
          padding: EdgeInsets.fromLTRB(28, gap, 28, 0),
          child: SizedBox(width: double.infinity, child: child),
        ),
      ),
    );
    return [
      AnimatedSwitcher(
        duration: Motion.of(context)(AppDurations.normal),
        switchInCurve: AppCurves.out,
        layoutBuilder: (now, before) => Stack(
          alignment: Alignment.topCenter,
          children: [...before, ?now],
        ),
        child: Column(
          key: ValueKey(offer.id),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            wall(
              Column(
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      offer.title,
                      textAlign: TextAlign.center,
                      style: AppTextStyles.heading(
                        fontSize: 27,
                        height: 1.14,
                        letterSpacing: -.7,
                      ).copyWith(color: p.ink),
                    ),
                  ),
                  const SizedBox(height: 3),
                  RoomText.muted(
                    chosen
                        ? '${widget.name ?? 'Your partner'} chose this'
                        : offer.line,
                    align: TextAlign.center,
                  ),
                ],
              ),
              gap: AppSpacing.md,
            ),
            wall(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const RoomText.muted('Ask first'),
                  const SizedBox(height: 4),
                  Text(
                    offer.ask,
                    style: roomSay(34, p.ink, height: 1.12),
                  ),
                ],
              ),
              gap: 34,
            ),
            for (final (i, (line, words)) in known.indexed)
              Padding(
                padding: EdgeInsets.fromLTRB(
                  i.isEven ? 52 : 28,
                  i == 0 ? 26 : 14,
                  i.isEven ? 24 : 48,
                  0,
                ),
                child: TapedNote(line: line, words: words, tilt: i.isEven),
              ),
            wall(const RoomHeading('Then'), gap: 34),
            wall(
              Column(
                children: [
                  for (final (i, step) in offer.steps.indexed)
                    _Step(
                      number: i + 1,
                      text: step,
                      tone: offer.tone,
                      last: i == offer.steps.length - 1,
                    ),
                ],
              ),
              gap: AppSpacing.md,
            ),
            const SizedBox(height: 30),
            PaintedPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'If the answer is no',
                    style: AppTextStyles.body(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ).copyWith(color: PaintedPanel.smallOf(context)),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'All right.',
                    style: roomSay(50, PaintedPanel.inkOf(context)),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    partnerOfferNo,
                    style: AppTextStyles.body(
                      fontSize: 16,
                      height: 1.4,
                    ).copyWith(color: PaintedPanel.inkOf(context)),
                  ),
                ],
              ),
            ),
            if (offer.forPain)
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 30, 16, 0),
                child: PainHelpCard(),
              ),
            if (offer.sources.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 30, 16, 0),
                child: PartnerSources(offer.sources),
              ),
          ],
        ),
      ),
    ];
  }
}

/// What somebody wrote about themself, on a yellow note held by a strip of tape.
class TapedNote extends StatelessWidget {
  const TapedNote({
    super.key,
    required this.line,
    required this.words,
    this.tilt = true,
  });
  final AboutLine line;
  final String words;
  final bool tilt;

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    final ink = dark ? const Color(0xFFFFF3D6) : const Color(0xFF3B2E22);
    return MergeSemantics(
      child: Transform.rotate(
        angle: roomIsRoomy(context) ? (tilt ? -.018 : .014) : 0,
        child: Stack(
          alignment: Alignment.topCenter,
          clipBehavior: Clip.none,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(20, 20, 18, 18),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: dark
                      ? const [Color(0xFF6B5630), Color(0xFF5B4828)]
                      : const [Color(0xFFFFF0B4), Color(0xFFFFE9A0)],
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF3A1E14).withValues(alpha: .20),
                    blurRadius: 10,
                    offset: const Offset(2, 6),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    line.label,
                    style: AppTextStyles.body(
                      fontSize: 14,
                      height: 1.3,
                    ).copyWith(color: ink.withValues(alpha: .86)),
                  ),
                  const SizedBox(height: 2),
                  Text(words, style: roomSay(21, ink, height: 1.2)),
                ],
              ),
            ),
            Positioned(
              top: -9,
              child: Container(
                width: 74,
                height: 20,
                color: Colors.white.withValues(alpha: dark ? .16 : .50),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({
    required this.number,
    required this.text,
    required this.tone,
    required this.last,
  });
  final int number;
  final String text;
  final AppTone tone;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final roles = tone.of(context);
    final p = RoomPalette.of(RoomScope.of(context));
    return MergeSemantics(
      child: Stack(
        children: [
          // A stitched thread from one to the next.
          if (!last)
            Positioned(
              left: 20,
              top: 42,
              bottom: -4,
              child: CustomPaint(
                size: const Size(2, double.infinity),
                painter: _Thread(roles.solid.withValues(alpha: .65)),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.xl),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: context.cardColor,
                    border: Border.all(
                      color: roles.solid.withValues(alpha: .55),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF3A1E14).withValues(alpha: .14),
                        blurRadius: 8,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Text(
                    '$number',
                    // It counts, and grows no wider than its button.
                    textScaler: TextScaler.noScaling,
                    style: AppTextStyles.heading(
                      fontSize: 18,
                    ).copyWith(color: roles.ink),
                  ),
                ),
                const SizedBox(width: AppSpacing.lg),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      text,
                      style: AppTextStyles.body(
                        fontSize: 17,
                        height: 1.4,
                      ).copyWith(color: p.ink),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Thread extends CustomPainter {
  const _Thread(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (var y = 2.0; y < size.height - 4; y += 10) {
      canvas.drawLine(Offset(1, y), Offset(1, y + 5), paint);
    }
  }

  @override
  bool shouldRepaint(_Thread old) => old.color != color;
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

/// When pain needs more than a heat pad, in the words the app gives the person who
/// has it (`urgent_advice.dart`).
final List<String> _painLines = [
  ...urgentAdvice(UrgentReason.severePain).body,
  'If pain keeps getting in the way of normal days, a doctor should hear '
      'about it. Offer to come along.',
];

void _painNumbers(BuildContext context) =>
    showGetHelpSheet(context, reason: UrgentReason.severePain);

class PainHelpCard extends StatelessWidget {
  const PainHelpCard({super.key});

  @override
  Widget build(BuildContext context) => PartnerHelpPane(
    title: 'When pain needs help',
    lines: _painLines,
    onHelp: () => _painNumbers(context),
  );
}

/// The same, for a sheet that has the heading already.
class PainHelpText extends StatelessWidget {
  const PainHelpText({super.key});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final line in _painLines) ...[
        PartnerText(line, size: 16),
        const SizedBox(height: AppSpacing.md),
      ],
      const SizedBox(height: AppSpacing.sm),
      GlassButton(
        label: 'Numbers to call',
        expand: true,
        onPressed: () => _painNumbers(context),
      ),
    ],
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
