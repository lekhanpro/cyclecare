import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/today_provider.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/calendar_day.dart';
import '../../../widgets/widgets.dart';
import '../../partner/application/partner_together.dart';
import '../../partner/room/room_light.dart';
import '../../partner/room/room_page.dart';
import '../../partner/room/room_parts.dart';
import '../../partner/room/room_shelf.dart';
import '../../partner/room/room_things.dart';
import '../../partner/room/room_view.dart';
import '../application/together_access.dart';
import '../application/together_controller.dart';
import '../domain/together_card.dart';
import '../domain/together_records.dart';
import 'plans_screen.dart' show planLine;
import 'together_ask.dart';
import 'together_kit.dart';
import 'together_paths.dart';

/// The way into Together, for a page that is a room: Time for two, five decks on a
/// shelf, things to do, what is coming up and what they kept.
///
/// Works with no partner connected. [name] is the name they typed for the other
/// person, or empty. It draws nothing at all where Together does not exist, see
/// [togetherOpenProvider]. It brings its own margins.
class TogetherSection extends ConsumerWidget {
  const TogetherSection({super.key, required this.name});

  final String name;

  static const _doings = [
    (RoomItem.guess, 'Pass the phone', TogetherPaths.guess),
    (RoomItem.tickets, 'Only what you both like', TogetherPaths.tonight),
    (RoomItem.lantern, 'Hands and breath', TogetherPaths.hands),
    (RoomItem.listening, 'Talk, then swap', TogetherPaths.listen),
    (RoomItem.warmth, 'Ask first', TogetherPaths.warmth),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(togetherOpenProvider)) return const SizedBox.shrink();
    final hold = ref.watch(togetherHoldProvider);
    if (hold == TogetherHold.ask) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        child: TogetherAsk(),
      );
    }
    // Not known yet: the way in is there, and nothing of what is kept.
    final records = hold == TogetherHold.loading
        ? const TogetherRecords()
        : ref.watch(togetherProvider).valueOrNull ?? const TogetherRecords();
    final today = ref.watch(todayProvider);
    final ahead = records.comingUp(today).firstOrNull;
    final roomy = roomIsRoomy(context);
    void go(String path) => context.push(path);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: _TimePane(onTap: () => go(TogetherPaths.time)),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(24, 32, 24, 8),
          child: RoomHeading('Cards for two'),
        ),
        for (final row in roomy ? [CardDeck.values] : _oneEach(CardDeck.values))
          Padding(
            padding: EdgeInsets.only(bottom: roomy ? 0 : AppSpacing.lg),
            child: ThingShelf(
              across: row.length,
              high: roomy ? 126 : 118,
              things: [
                for (final deck in row)
                  ShelfThing(
                    RoomItem.deck(deck),
                    () => go(TogetherPaths.deck(deck)),
                    key: ValueKey('together-deck-${deck.name}'),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 30),
        PaintedPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text(
                  'Something to do',
                  style: AppTextStyles.heading(
                    fontSize: 22,
                  ).copyWith(color: PaintedPanel.inkOf(context)),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              for (final row in [
                if (roomy) ...[
                  _doings.sublist(0, 3),
                  _doings.sublist(3),
                ] else
                  ..._oneEach(_doings),
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xl),
                  child: DefaultTextStyle.merge(
                    style: TextStyle(color: PaintedPanel.inkOf(context)),
                    child: ThingShelf(
                      across: row.length,
                      high: 96,
                      board: false,
                      things: [
                        for (final (item, line, path) in row)
                          ShelfThing(
                            item,
                            () => go(path),
                            key: ValueKey('together-go-$path'),
                            line: line,
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 28, 16, 0),
          child: GlassGroup(
            children: [
              ListRow(
                key: const ValueKey('together-plans'),
                leading: _TearOff(plan: ahead, today: today),
                title: 'Coming up',
                subtitle: ahead == null
                    ? 'Pick a day'
                    : '${ahead.name}. ${planLine(ahead, today)}',
                showDivider: false,
                showChevron: true,
                onTap: () => go(TogetherPaths.plans),
              ),
              ListRow(
                key: const ValueKey('together-kept'),
                symbol: 'keepsake_box',
                title: 'Kept',
                subtitle: records.kept.isEmpty
                    ? 'Lines and cards worth keeping'
                    : records.kept.first.text,
                showDivider: false,
                showChevron: true,
                onTap: () => go(TogetherPaths.kept),
              ),
            ],
          ),
        ),
      ],
    );
  }

  static List<List<T>> _oneEach<T>(List<T> all) => [
    for (final one in all) [one],
  ];
}

/// The one everything starts with, under the table.
class _TimePane extends StatelessWidget {
  const _TimePane({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
    borderRadius: BorderRadius.circular(30),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Time for two',
          style: AppTextStyles.heading(
            fontSize: 25,
            height: 1.15,
            letterSpacing: -.7,
          ).copyWith(color: context.inkColor),
        ),
        const SizedBox(height: 2),
        Text(
          'Ten minutes or a whole evening. No clock runs.',
          style: AppTextStyles.body(
            fontSize: 15.5,
            height: 1.35,
          ).copyWith(color: context.mutedColor),
        ),
        const SizedBox(height: AppSpacing.lg),
        PrimaryButton(
          key: const ValueKey('together-go-time'),
          label: 'Choose an evening',
          onPressed: onTap,
        ),
      ],
    ),
  );
}

/// The top leaf of a calendar: the days until the next thing they typed.
class _TearOff extends StatelessWidget {
  const _TearOff({required this.plan, required this.today});
  final SharedPlan? plan;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final next = plan?.nextFrom(today);
    final days = next == null ? null : calendarDaysBetween(today, next);
    return ExcludeSemantics(
      child: Container(
        width: 44,
        height: 48,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: const Color(0xFFFFFBF4),
          borderRadius: BorderRadius.circular(9),
          boxShadow: const [
            BoxShadow(
              color: Color(0x33301810),
              blurRadius: 6,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          children: [
            Container(height: 12, color: const Color(0xFFC9604C)),
            Expanded(
              child: Center(
                child: MediaQuery.withNoTextScaling(
                  child: Text(
                    switch (days) {
                      null => '+',
                      0 => 'now',
                      final n when n > 999 => '∞',
                      final n => '$n',
                    },
                    style: AppTextStyles.heading(
                      fontSize: days == 0 || (days ?? 0) >= 100 ? 14 : 20,
                      height: 1,
                    ).copyWith(color: const Color(0xFF332D31)),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The table for two at the top of a page: two chairs, a candle, the lake at dusk
/// behind the window. Always evening here, whatever the hour.
class TogetherTable extends ConsumerWidget {
  const TogetherTable({
    super.key,
    required this.title,
    this.scroll,
    this.onBack,
    this.trailing,
  });
  final String title;
  final ValueNotifier<double>? scroll;
  final VoidCallback? onBack;
  final Widget? trailing;

  /// It is evening at the table at any hour: dusk, or night after nightfall and in
  /// the dark appearance.
  static RoomLight light(RoomLight hour) =>
      hour == RoomLight.night ? RoomLight.night : RoomLight.dusk;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final light = RoomScope.of(context);
    final p = RoomPalette.of(light);
    final top = MediaQuery.paddingOf(context).top;
    final header = Row(
      children: [
        if (onBack case final back?) ...[
          RoomRoundButton(
            key: const ValueKey('room-back'),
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
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textScaler: MediaQuery.textScalerOf(
                context,
              ).clamp(maxScaleFactor: 1.4),
              style: AppTextStyles.heading(
                fontSize: 26,
                height: 1.12,
                letterSpacing: -.6,
              ).copyWith(color: p.ink),
            ),
          ),
        ),
        ?trailing,
      ],
    );
    final inset = EdgeInsets.fromLTRB(onBack == null ? 24 : 12, 4, 16, 0);
    if (!roomIsRoomy(context)) {
      return Column(
        children: [
          SizedBox(height: top),
          Padding(padding: inset, child: header),
          const SizedBox(height: AppSpacing.md),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: RoomVignette(light: light, room: 'us'),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
      );
    }
    final wide = MediaQuery.sizeOf(context).width;
    final width = wide.clamp(0.0, 560.0);
    final frame = RoomView.frameOf('us');
    final k = RoomView.scaleOf(width);
    final candle = frame.candle;
    return SizedBox(
      // The pane under it lies over the rug.
      height: (frame.size.height - 34) * k,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          Positioned(
            top: 0,
            child: RoomView(
              light: light,
              width: width,
              room: 'us',
              scroll: scroll,
              children: [
                if (candle != null)
                  Positioned(
                    left: candle.dx * k - 45 * .62 * k,
                    top: candle.dy * k - 104 * .62 * k,
                    child: RoomFlameView(scale: .62 * k),
                  ),
              ],
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: top,
            child: Padding(padding: inset, child: header),
          ),
        ],
      ),
    );
  }
}

/// Together as a page of its own.
class TogetherScreen extends StatelessWidget {
  const TogetherScreen({super.key, this.name = ''});
  final String name;

  @override
  Widget build(BuildContext context) {
    final who = name.trim();
    return RoomSurface(
      room: 'us',
      light: TogetherTable.light,
      builder: (context, _) => Scaffold(
        backgroundColor: Colors.transparent,
        body: RoomScroll(
          roomHeight: 420,
          builder: (context, scroll) => [
            TogetherTable(
              title: who.isEmpty ? 'You two' : 'You and $who',
              scroll: scroll,
              onBack: () => Navigator.of(context).maybePop(),
            ),
            TogetherSection(name: name),
            const Padding(
              padding: EdgeInsets.fromLTRB(24, 24, 24, 0),
              child: RoomText.muted(
                'All of this works on one phone, side by side, without a '
                'connection. It never looks at anything you track.',
                size: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Lets a page of Together open only where Together exists. An old link lands
/// on a page that says so and nothing else.
class TogetherGate extends ConsumerWidget {
  const TogetherGate({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(togetherOpenProvider)) {
      return GlassPageScaffold(
        title: 'Together',
        children: [
          EmptyState(
            symbol: 'compass',
            title: 'Not part of the app right now',
            message: 'This page is not here with the settings on this phone.',
            actionLabel: 'Go back',
            onAction: () => leaveTogether(context),
          ),
        ],
      );
    }
    // The first page asks by itself, see [TogetherSection].
    if (child is TogetherScreen) return child;
    return switch (ref.watch(togetherHoldProvider)) {
      TogetherHold.none => child,
      TogetherHold.ask => const GlassPageScaffold(
        title: 'Together',
        children: [TogetherAsk()],
      ),
      TogetherHold.loading => const GlassPageScaffold(
        title: 'Together',
        children: [SkeletonListRows()],
      ),
    };
  }
}
