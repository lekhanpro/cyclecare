import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/providers/today_provider.dart';
import '../../core/theme/cyclecare_theme.dart';
import '../../widgets/widgets.dart';
import '../education/domain/article_library.dart' show articleById;
import '../education/education_screen.dart';
import '../together/together.dart' show TogetherPaths;
import 'domain/partner_about.dart';
import 'domain/partner_day.dart';
import 'domain/partner_help.dart';
import 'domain/partner_offers.dart';
import 'domain/partner_share_code.dart';
import 'domain/partner_topics.dart';
import 'partner_kit.dart';
import 'partner_offers_screen.dart';
import 'partner_topics_screen.dart';
import 'partner_view.dart' show PartnerRing;
import 'room/room_art.dart';
import 'room/room_edition.dart';
import 'room/room_light.dart';
import 'room/room_page.dart';
import 'room/room_parts.dart';
import 'room/room_sill.dart';
import 'room/room_things.dart';
import 'room/room_view.dart';

// The partner's Today: one round window in a room for two. What the other person
// wants to say stands in the window, what can be done about it stands on the sill.
//
// Built from a snapshot and nothing else. Fields that were not shared are not
// drawn, and nothing says that they are missing. The room itself knows the hour and
// the appearance only, so it looks the same whatever is shared or silent.

/// What there is to show.
enum PartnerNews {
  /// An update that can be read.
  update,

  /// A connection without one: paused, held, stopped, run out or offline.
  quiet,

  /// No code yet.
  noCode,

  /// A code was used and waits for a yes.
  pairing,

  /// A one-off snapshot whose days are over.
  runOut,
}

class PartnerTodayRoom extends ConsumerStatefulWidget {
  const PartnerTodayRoom({
    super.key,
    required this.news,
    this.snapshot,
    this.live = false,
    this.updatedAt,
    this.about = const {},
    this.onCalendar,
    this.onTogether,
    this.onConnection,
    this.onCode,
    this.onRefresh,
    this.pairing,
    this.onBack,
    this.alsoShared = const [],
  });

  final PartnerNews news;

  /// As of today, and only with [PartnerNews.update].
  final PartnerSnapshot? snapshot;
  final bool live;
  final DateTime? updatedAt;

  /// What the partner wrote down about them on this phone.
  final Map<AboutLine, String> about;

  /// Null in the owner's preview, where there is nothing to open.
  final ValueChanged<DateTime>? onCalendar;

  /// Null in the preview, and where Together does not exist.
  final VoidCallback? onTogether;
  final VoidCallback? onConnection;
  final VoidCallback? onCode;
  final Future<void> Function()? onRefresh;

  /// What stands under the sill while a code waits for its answer.
  final Widget? pairing;

  /// For the preview, which is a page of its own.
  final VoidCallback? onBack;

  /// For the preview: everything that is sent, line by line, with its symbol.
  final List<(String, String)> alsoShared;

  @override
  ConsumerState<PartnerTodayRoom> createState() => _PartnerTodayRoomState();
}

class _PartnerTodayRoomState extends ConsumerState<PartnerTodayRoom> {
  /// How many times somebody asked for another question. Not kept.
  int _next = 0;

  PartnerSnapshot? get _s => widget.snapshot;
  String? get _name => _s?.ownerName;

  void _another() => setState(() => _next++);

  @override
  Widget build(BuildContext context) {
    final body = RoomSurface(
      builder: (context, light) => RoomScroll(
        builder: (context, scroll) => roomIsRoomy(context)
            ? _scene(context, light, scroll)
            : _rows(context, light),
      ),
    );
    final refresh = widget.onRefresh;
    return refresh == null
        ? body
        : RefreshIndicator(onRefresh: refresh, child: body);
  }

  // ── What stands where ─────────────────────────────────────────────────────

  DateTime get _today => ref.watch(todayProvider);
  RoomEdition get _edition => RoomEdition.of(_today);
  Map<AboutLine, String> get _known => {...widget.about, ...?_s?.about};

  /// What they chose, one of them first each day so that all have their turn.
  List<HelpIdea> get _picks {
    final all = _s?.helps ?? const <HelpIdea>[];
    if (all.isEmpty) return const [];
    final first = partnerOfferOfTheDay(all, _today).offer.idea;
    final at = all.indexWhere((h) => h == first).clamp(0, all.length);
    return [...all.skip(at), ...all.take(at)];
  }

  void _openOffer(PartnerOffer offer) => PartnerOfferScreen.open(
    context,
    offer,
    name: _name,
    picks: _picks,
    about: _known,
  );

  List<SillChoice> get _choices {
    final picks = _picks;
    final together = widget.onTogether != null;
    void go(String path) => context.push(path);
    return [
      for (final pick in picks.take(3))
        SillChoice(
          RoomItem.pick(pick),
          () => _openOffer(partnerOfferFor(pick)),
          hint: '${_name ?? 'Your partner'} chose this',
        ),
      if (together) ...[
        SillChoice(RoomItem.time, () => go(TogetherPaths.time)),
        SillChoice(RoomItem.cards, () => go(TogetherPaths.cards)),
        SillChoice(RoomItem.guess, () => go(TogetherPaths.guess)),
      ] else
        for (final offer in partnerGeneralOffers())
          if (offer.idea == null || !picks.contains(offer.idea))
            SillChoice(RoomItem.offer(offer), () => _openOffer(offer)),
    ].take(3).toList();
  }

  /// "From Asha" and the message, or a question of the day.
  ({String over, String words, bool theirs}) get _said {
    final note = _s?.note;
    if (note != null) {
      return (
        over: 'From ${_name ?? 'your partner'}',
        words: note,
        theirs: true,
      );
    }
    return (
      over: RoomEdition.askAt(ref.watch(roomHourProvider)),
      words: _question,
      theirs: false,
    );
  }

  /// How wide the pane is, or null where the page is read in rows.
  double? get _glass => !roomIsRoomy(context)
      ? null
      : RoomView.frameOf().glass *
            2 *
            RoomView.scaleOf(
              MediaQuery.sizeOf(
                context,
              ).width.clamp(0.0, RoomFrame.width * 1.32),
            );

  /// The day's question, or with larger letters the next one that fits a window.
  String get _question {
    final glass = _glass;
    for (var i = 0; i < RoomEdition.questions.length; i++) {
      final words = _edition.question(_next + i);
      if (glass == null || WindowWords.fit(context, words, glass) != null) {
        return words;
      }
    }
    return _edition.question(_next);
  }

  String get _title => switch (widget.news) {
    PartnerNews.noCode => 'Hello',
    _ => DateFormat('EEE, MMM d').format(_today),
  };

  Widget? get _corner {
    final open = widget.onConnection;
    if (open == null) return null;
    final initial = _name?.characters.firstOrNull?.toUpperCase();
    return RoomRoundButton(
      key: const ValueKey('partner-connection'),
      letter: initial,
      icon: AppIcons.settings,
      label: 'Connection',
      onTap: open,
    );
  }

  // ── The scene ─────────────────────────────────────────────────────────────

  List<Widget> _scene(
    BuildContext context,
    RoomLight light,
    ValueNotifier<double> scroll,
  ) {
    final media = MediaQuery.of(context);
    final wide = media.size.width;
    final width = wide.clamp(0.0, RoomFrame.width * 1.32);
    final k = RoomView.scaleOf(width);
    final frame = RoomView.frameOf();
    final p = RoomPalette.of(light);
    // The window stands a little lower where the status bar is tall.
    final down = (media.padding.top - 48.0).clamp(0.0, 60.0);
    final said = _said;
    final glass = frame.glass * 2 * k;
    final fits = WindowWords.fit(context, said.words, glass) != null;
    final whole = said.theirs && !fits;
    final first = whole ? _firstSentence(context, said.words, glass) : null;
    return [
      Stack(
        clipBehavior: Clip.none,
        children: [
          // Over it the wall goes on up to the edge of the screen.
          if (down > 0)
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: down + 1,
              child: ClipRect(
                child: OverflowBox(
                  alignment: Alignment.bottomCenter,
                  maxHeight: double.infinity,
                  child: Transform.flip(
                    flipY: true,
                    child: RoomView(light: light, width: width),
                  ),
                ),
              ),
            ),
          // The panelling under the sill runs on behind the first pane.
          Container(
            height: down + 560 * k,
            alignment: Alignment.topCenter,
            padding: EdgeInsets.only(top: down),
            child: OverflowBox(
              alignment: Alignment.topCenter,
              maxHeight: double.infinity,
              child: RoomView(
                light: light,
                width: width,
                scroll: scroll,
                opens: true,
                words: WindowWords(
                  key: const ValueKey('room-words'),
                  over: whole && first == null ? 'From' : said.over,
                  words: !whole
                      ? said.words
                      : first ?? (_name ?? 'your partner'),
                  onTap: said.theirs ? null : _another,
                ),
                children: roomSill(
                  context,
                  _choices,
                  companion: roomHasCompanion(ref),
                ),
              ),
            ),
          ),
          Positioned(
            left: AppSpacing.xxl,
            right: AppSpacing.lg,
            top: media.padding.top + 4,
            child: Row(
              children: [
                if (widget.onBack case final back?) ...[
                  RoomRoundButton(
                    icon: AppIcons.back,
                    label: 'Back',
                    onTap: back,
                  ),
                  const SizedBox(width: AppSpacing.md),
                ],
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      _title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.heading(
                        fontSize: 26,
                        height: 1.15,
                        letterSpacing: -.6,
                      ).copyWith(color: p.ink),
                    ),
                  ),
                ),
                ?_corner,
              ],
            ),
          ),
        ],
      ),
      if (whole)
        _wall(RoomLetter(from: said.over, words: said.words), gutter: 24),
      ..._below(context, light, asked: !said.theirs),
    ];
  }

  /// The first sentence of a long message, if it fits. The whole of it stands on a
  /// sheet under the sill either way.
  static String? _firstSentence(
    BuildContext context,
    String words,
    double glass,
  ) {
    final end = RegExp(r'[.!?](\s|$)').firstMatch(words)?.end;
    if (end == null || end >= words.length) return null;
    final first = words.substring(0, end).trim();
    return WindowWords.fit(context, first, glass) == null ? null : first;
  }

  // ── The same in rows ──────────────────────────────────────────────────────

  List<Widget> _rows(BuildContext context, RoomLight light) {
    final p = RoomPalette.of(light);
    final said = _said;
    final top = MediaQuery.paddingOf(context).top;
    return [
      SizedBox(height: top + AppSpacing.sm),
      _wall(
        Row(
          children: [
            if (widget.onBack case final back?) ...[
              RoomRoundButton(icon: AppIcons.back, label: 'Back', onTap: back),
              const SizedBox(width: AppSpacing.sm),
            ],
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  _title,
                  textScaler: MediaQuery.textScalerOf(
                    context,
                  ).clamp(maxScaleFactor: 1.4),
                  style: AppTextStyles.heading(
                    fontSize: 24,
                    height: 1.15,
                  ).copyWith(color: p.ink),
                ),
              ),
            ),
            ?_corner,
          ],
        ),
        gap: 0,
      ),
      _wall(RoomVignette(light: light), gap: AppSpacing.md),
      _wall(
        MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              RoomText.muted(said.over, size: 16),
              const SizedBox(height: 4),
              Text(said.words, style: roomSay(27, p.ink, height: 1.18)),
            ],
          ),
        ),
        gap: AppSpacing.xl,
      ),
      if (!said.theirs)
        _wall(
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AnotherButton(onTap: _another),
          ),
          gap: AppSpacing.md,
        ),
      const SizedBox(height: AppSpacing.lg),
      for (final choice in _choices) _ChoiceRow(choice: choice, light: light),
      ..._below(context, light, asked: !said.theirs),
    ];
  }

  // ── Under the sill, in both ───────────────────────────────────────────────

  Widget _wall(
    Widget child, {
    double gutter = AppSpacing.lg,
    double gap = AppSpacing.xxl,
  }) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 560),
      child: Padding(
        padding: EdgeInsets.fromLTRB(gutter, gap, gutter, 0),
        child: SizedBox(width: double.infinity, child: child),
      ),
    ),
  );

  List<Widget> _below(
    BuildContext context,
    RoomLight light, {
    required bool asked,
  }) {
    final s = _s;
    final pane = _pane(context);
    final picks = _picks;
    final sheltered = picks.isEmpty;
    final read = _edition.read;
    final together = widget.onTogether;
    return [
      if (pane != null) _wall(pane, gap: AppSpacing.sm),
      // Without a choice of theirs, all of it is worth a look; with one, the rest
      // is a line away.
      if (sheltered)
        _HelpShelf(
          key: const ValueKey('partner-help-shelf'),
          light: light,
          onAll: () => PartnerHelpScreen.open(
            context,
            name: _name,
            picks: picks,
            about: _known,
          ),
          onOffer: _openOffer,
        )
      else
        _wall(
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: RoomHeading(
              'More ways to help',
              key: const ValueKey('partner-more-help'),
              size: 19,
              onTap: () => PartnerHelpScreen.open(
                context,
                name: _name,
                picks: picks,
                about: _known,
              ),
            ),
          ),
          gutter: AppSpacing.xxl,
          gap: AppSpacing.sm,
        ),
      if (together != null) ...[
        const SizedBox(height: AppSpacing.xxl),
        _ComesUp(
          child: TimeForTwoBand(
            key: const ValueKey('partner-open-together'),
            onTap: together,
          ),
        ),
      ],
      if (s != null) ...?_feelings(context, s),
      if (!asked) ...[
        const SizedBox(height: AppSpacing.xxxl),
        PaintedPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                RoomEdition.askAt(ref.watch(roomHourProvider)),
                style: AppTextStyles.body(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ).copyWith(color: PaintedPanel.smallOf(context)),
              ),
              const SizedBox(height: 6),
              Text(
                _question,
                key: const ValueKey('room-question'),
                style: roomSay(34, PaintedPanel.inkOf(context), height: 1.12),
              ),
              const SizedBox(height: AppSpacing.xl),
              AnotherButton(onTap: _another),
            ],
          ),
        ),
      ],
      if (widget.alsoShared.isNotEmpty)
        _wall(
          PartnerGroup(
            title: 'All they get',
            children: [
              for (final (symbol, text) in widget.alsoShared)
                ListRow(symbol: symbol, title: text, showDivider: false),
            ],
          ),
          gap: 36,
        ),
      _wall(_ReadRow(read: read), gutter: AppSpacing.xxl, gap: 36),
      _wall(
        const RoomText.muted('That is all for today.', align: TextAlign.center),
        gap: 36,
      ),
    ];
  }

  /// The one pane of facts under the sill. Null where there is nothing to say.
  Widget? _pane(BuildContext context) {
    final calendar = widget.onCalendar;
    Widget pane(List<Widget> children, {VoidCallback? onTap, String? label}) =>
        AppCard(
          padding: const EdgeInsets.all(AppSpacing.xl),
          borderRadius: BorderRadius.circular(30),
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: children,
          ),
        );
    Text title(String text) => Text(
      text,
      style: AppTextStyles.heading(
        fontSize: 21,
        height: 1.2,
      ).copyWith(color: context.inkColor),
    );
    Widget code(String label) => Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: GlassButton(
        key: const ValueKey('partner-enter-code'),
        label: label,
        kind: GlassButtonKind.tonal,
        onPressed: widget.onCode,
      ),
    );
    switch (widget.news) {
      case PartnerNews.pairing:
        return widget.pairing;
      case PartnerNews.quiet:
        return pane([
          title('No update right now'),
          const SizedBox(height: 2),
          const PartnerText.muted(
            'If there is a new one, it appears here by itself.',
          ),
        ]);
      case PartnerNews.runOut:
        return pane([
          title('No update right now'),
          const SizedBox(height: 2),
          const PartnerText.muted('This snapshot has run out.'),
          code('Paste a newer one'),
        ]);
      case PartnerNews.noCode:
        return pane([
          title('Have a partner code?'),
          const SizedBox(height: 2),
          const PartnerText.muted('It opens what they share with you.'),
          code('Enter a code'),
        ]);
      case PartnerNews.update:
        break;
    }
    final s = _s!;
    final day = PartnerDay.of(s, _today);
    final outlook = PartnerPeriodOutlook.of(s, _today);
    final layout = PartnerRing.layout(s, day, _today);
    final open = calendar == null ? null : () => calendar(_today);
    final from = widget.live
        ? null
        : 'From a snapshot, ${partnerWhen(s.createdAt, DateTime.now())}';
    if (outlook == null && !day.noEstimate && day.cycleDay != null) {
      // The day alone was shared, and no dates.
      return pane([
        if (from != null) PartnerText.muted(from, size: 14),
        title('Day ${day.cycleDay}'),
        const PartnerText.muted('Of the cycle, an estimate'),
        if (open != null) ...[
          const SizedBox(height: 4),
          const _Onward('Open the calendar'),
        ],
      ], onTap: open);
    }
    if (day.noEstimate) {
      return pane([
        if (from != null) PartnerText.muted(from, size: 14),
        title(PartnerDay.noEstimateText),
        if (open != null) ...[
          const SizedBox(height: 4),
          const _Onward('Open the calendar'),
        ],
      ], onTap: open);
    }
    if (outlook == null) {
      return from == null
          ? null
          : pane([
              PartnerText(from, strong: true),
              const PartnerText.muted('A one-off. It does not update.'),
            ]);
    }
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const PartnerText.muted('Next period', size: 15),
        Text(
          outlook.headline,
          style: AppTextStyles.heading(
            fontSize: 25,
            height: 1.14,
            letterSpacing: -.8,
          ).copyWith(color: context.inkColor),
        ),
        const SizedBox(height: 4),
        PartnerText(outlook.dates, size: 16, strong: true),
        if (open == null)
          const PartnerText.muted('An estimate')
        else
          const _Onward('An estimate'),
        if (from != null) ...[
          const SizedBox(height: 4),
          PartnerText.muted(from, size: 13),
        ],
      ],
    );
    final dial = layout == null || day.cycleDay == null
        ? null
        : Semantics(
            label: 'Day ${day.cycleDay}',
            excludeSemantics: true,
            child: CycleDial(
              day: day.cycleDay!,
              at: layout.at,
              spans: [
                for (final (a, b, kind, estimated) in layout.spans)
                  // Only the period. The rest has its own place, in Calendar.
                  if (kind.name == 'period') (a, b, estimated),
              ],
            ),
          );
    return MergeSemantics(
      child: Semantics(
        hint: open == null ? null : 'Opens the calendar',
        child: KeyedSubtree(
          key: const ValueKey('partner-facts'),
          child: pane([
            if (dial == null)
              words
            else if (roomIsRoomy(context))
              Row(
                children: [
                  dial,
                  const SizedBox(width: AppSpacing.xl),
                  Expanded(child: words),
                ],
              )
            else ...[
              dial,
              const SizedBox(height: AppSpacing.md),
              words,
            ],
          ], onTap: open),
        ),
      ),
    );
  }

  /// How they are, only on the day they said so, two sections away from any date.
  List<Widget>? _feelings(BuildContext context, PartnerSnapshot s) {
    if (!PartnerDay.of(s, _today).isSnapshotDay) return null;
    final mood = s.mood, pain = s.painLevel, symptoms = s.symptoms;
    if (mood == null && pain == null && symptoms == null) return null;
    final roomy = roomIsRoomy(context);
    TextStyle big(double size) => AppTextStyles.heading(
      fontSize: size,
      height: 1.12,
    ).copyWith(color: context.inkColor);
    final moods = mood == null
        ? null
        : PaperFrame(
            tilt: roomy ? -1.2 : 0,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const PartnerText.muted('Mood'),
                const SizedBox(height: 4),
                Text(mood, style: big(mood.length > 24 ? 22 : 28)),
              ],
            ),
          );
    final hurts = pain == null
        ? null
        : PaperFrame(
            tilt: roomy ? 1.2 : 0,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const PartnerText.muted('Pain'),
                const SizedBox(height: 4),
                Text('$pain of 10', style: big(25)),
                const SizedBox(height: 10),
                ExcludeSemantics(child: _Beads(count: pain)),
              ],
            ),
          );
    return [
      _wall(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            RoomHeading('How ${_name ?? 'your partner'} is'),
            const RoomText.muted('Shared for today only', size: 14),
          ],
        ),
        gutter: AppSpacing.xxl,
        gap: 36,
      ),
      _wall(
        moods != null && hurts != null && roomy
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 5, child: moods),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(flex: 4, child: hurts),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ?moods,
                  if (moods != null && hurts != null)
                    const SizedBox(height: AppSpacing.md),
                  ?hurts,
                ],
              ),
        gutter: AppSpacing.xxl,
        gap: AppSpacing.lg,
      ),
      if (symptoms != null)
        _wall(
          RoomText(
            '${mood == null && pain == null ? 'Today' : 'Also'}: '
            '${symptoms.join(', ').toLowerCase()}',
          ),
          gutter: AppSpacing.xxl,
          gap: AppSpacing.lg,
        ),
      if (pain != null || symptoms != null)
        _wall(
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: GlassButton(
              key: const ValueKey('partner-pain-help'),
              label: 'When pain needs help',
              kind: GlassButtonKind.glass,
              compact: true,
              onPressed: () => showAppSheet<void>(
                context: context,
                title: 'When pain needs help',
                child: const PainHelpText(),
              ),
            ),
          ),
          gutter: AppSpacing.xxl,
          gap: AppSpacing.md,
        ),
    ];
  }
}

/// Ten beads on a thread, as many of them in colour as the pain that was said.
class _Beads extends StatelessWidget {
  const _Beads({required this.count});
  final int count;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 4,
    runSpacing: 4,
    children: [
      for (var i = 0; i < 10; i++)
        DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: i < count
                ? AppTone.clay.of(context).solid
                : context.lineColor,
          ),
          child: const SizedBox.square(dimension: 7),
        ),
    ],
  );
}

/// A few words with an arrow, on a pane that is itself the button.
class _Onward extends StatelessWidget {
  const _Onward(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Flexible(child: PartnerText.muted(text, size: 14)),
      const SizedBox(width: 5),
      Icon(AppIcons.forward, size: 12, color: context.mutedColor),
    ],
  );
}

/// One thing of the sill as a row to read.
class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({required this.choice, required this.light});
  final SillChoice choice;
  final RoomLight light;

  @override
  Widget build(BuildContext context) {
    final p = RoomPalette.of(light);
    final size = roomThingSize(choice.item);
    final scale = 84 / (size.width > size.height ? size.width : size.height);
    return SpringPressable(
      key: ValueKey('room-${choice.item.id}'),
      onTap: choice.onTap,
      growth: -4,
      semanticLabel: [
        choice.item.name,
        if (choice.hint != null) choice.hint!,
      ].join('. '),
      excludeChildSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        child: Column(
          children: [
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                SizedBox(
                  width: 92,
                  height: 92,
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: RoomThingView(
                      item: choice.item,
                      light: light,
                      scale: scale,
                      alive: false,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(child: RoomText(choice.item.name, strong: true)),
                Icon(AppIcons.forward, size: 18, color: p.muted),
              ],
            ),
            const RoomShelf(),
          ],
        ),
      ),
    );
  }
}

/// Things to offer, standing on a board that runs off the page.
class _HelpShelf extends StatelessWidget {
  const _HelpShelf({
    super.key,
    required this.light,
    required this.onAll,
    required this.onOffer,
  });
  final RoomLight light;
  final VoidCallback onAll;
  final ValueChanged<PartnerOffer> onOffer;

  @override
  Widget build(BuildContext context) {
    final offers = partnerGeneralOffers();
    final p = RoomPalette.of(light);
    final words = MediaQuery.textScalerOf(context).scale(15) * 1.2 * 2 + 14;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 22, 24, 0),
          child: RoomHeading(
            'How can I help?',
            key: const ValueKey('partner-more-help'),
            onTap: onAll,
          ),
        ),
        SizedBox(
          height: 118 + 15 + words,
          child: Stack(
            children: [
              const Positioned(left: 0, right: 0, top: 118, child: RoomShelf()),
              ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                itemCount: offers.length,
                itemBuilder: (context, i) {
                  final item = RoomItem.offer(offers[i]);
                  final size = roomThingSize(item);
                  final scale = [
                    1.0,
                    104 / size.width,
                    108 / size.height,
                  ].reduce((a, b) => a < b ? a : b);
                  return SpringPressable(
                    key: ValueKey('room-shelf-${item.id}'),
                    onTap: () => onOffer(offers[i]),
                    growth: -4,
                    semanticLabel: item.name,
                    excludeChildSemantics: true,
                    child: SizedBox(
                      width: 118,
                      child: Column(
                        children: [
                          SizedBox(
                            height: 121,
                            child: Align(
                              alignment: Alignment.bottomCenter,
                              child: RoomThingView(
                                item: item,
                                light: light,
                                scale: scale,
                                alive: false,
                              ),
                            ),
                          ),
                          const SizedBox(height: 22),
                          Text(
                            item.name,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.body(
                              fontSize: 15,
                              height: 1.2,
                              fontWeight: FontWeight.w600,
                            ).copyWith(color: p.ink),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Something with a ground of its own that starts near the foot of the first
/// screen. A strip of it behind the tab bar would look like a mistake, so it is
/// there only once enough of it is.
class _ComesUp extends StatefulWidget {
  const _ComesUp({required this.child});
  final Widget child;

  @override
  State<_ComesUp> createState() => _ComesUpState();
}

class _ComesUpState extends State<_ComesUp> {
  final ValueNotifier<double> _shown = ValueNotifier(0);
  ScrollPosition? _position;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _position?.removeListener(_look);
    _position = Scrollable.maybeOf(context)?.position?..addListener(_look);
    MediaQuery.sizeOf(context);
    WidgetsBinding.instance.addPostFrameCallback((_) => _look());
  }

  void _look() {
    if (!mounted) return;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return;
    final top = box.localToGlobal(Offset.zero).dy;
    final seen =
        MediaQuery.sizeOf(context).height -
        MediaQuery.paddingOf(context).bottom -
        top;
    _shown.value = ((seen - 110) / 90).clamp(0.0, 1.0);
  }

  @override
  void dispose() {
    _position?.removeListener(_look);
    _shown.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: _shown,
    child: widget.child,
    builder: (context, shown, child) =>
        Opacity(opacity: shown, alwaysIncludeSemantics: true, child: child),
  );
}

/// The lake across the page, with one way into it.
class TimeForTwoBand extends StatelessWidget {
  const TimeForTwoBand({
    super.key,
    required this.onTap,
    this.text = 'A few cards, one phone, the two of you.',
  });
  final VoidCallback onTap;
  final String text;

  @override
  Widget build(BuildContext context) {
    // The evening lies there at any hour: it is where they could go.
    final light = RoomScope.of(context) == RoomLight.night
        ? RoomLight.night
        : RoomLight.dusk;
    final p = RoomPalette.of(light);
    return SpringPressable(
      onTap: onTap,
      growth: -4,
      semanticLabel: 'Time for two. $text',
      excludeChildSemantics: true,
      child: Stack(
        children: [
          Positioned.fill(child: RoomLake(light: light, water: 74)),
          // The words end above the hills, on the darkest of the sky.
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 26, 16, 178),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Time for two',
                        style: AppTextStyles.heading(
                          fontSize: 31,
                          height: 1.1,
                          letterSpacing: -.9,
                        ).copyWith(color: p.skyInk),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        text,
                        style: AppTextStyles.body(
                          fontSize: 16,
                          height: 1.35,
                        ).copyWith(color: p.skyInk),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withValues(alpha: .18),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: .55),
                    ),
                  ),
                  child: const SizedBox.square(
                    dimension: 48,
                    child: Icon(
                      AppIcons.forward,
                      size: 20,
                      color: Colors.white,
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

/// One thing to read, the same for everybody on this date.
class _ReadRow extends StatelessWidget {
  const _ReadRow({required this.read});
  final RoomRead read;

  @override
  Widget build(BuildContext context) {
    final p = RoomPalette.of(RoomScope.of(context));
    final article = read.article == null ? null : articleById(read.article!);
    final topic = partnerTopics.where((t) => t.id == read.topic).firstOrNull;
    final minutes =
        article?.readMinutes ??
        (topic == null ? 5 : partnerTopicMinutes(topic));
    void open() => article != null
        ? Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => ArticleReaderScreen(article: article),
            ),
          )
        : PartnerTopicScreen.open(context, topic!);
    return SpringPressable(
      key: const ValueKey('partner-read'),
      onTap: open,
      growth: -4,
      semanticLabel: '${read.title}. $minutes minutes to read',
      excludeChildSemantics: true,
      child: Row(
        children: [
          AppSymbol(article?.symbol ?? topic!.symbol, size: 72),
          const SizedBox(width: AppSpacing.lg),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                RoomText.muted('$minutes minutes to read', size: 14),
                Text(
                  read.title,
                  style: AppTextStyles.heading(
                    fontSize: 22,
                    height: 1.2,
                  ).copyWith(color: p.ink),
                ),
              ],
            ),
          ),
          Icon(AppIcons.forward, size: 18, color: p.muted),
        ],
      ),
    );
  }
}
