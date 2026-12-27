import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/haptics.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../partner/room/room_light.dart';
import '../../partner/room/room_page.dart';
import '../../partner/room/room_parts.dart';
import '../../partner/room/room_things.dart';
import '../../partner/room/room_view.dart';
import '../application/together_controller.dart';
import '../domain/evening.dart';
import '../domain/together_card.dart';
import 'evening_screen.dart';
import 'together_section.dart' show TogetherTable;

/// One picks a candle for how long, the other what sort of evening. Then the cards,
/// out through the window to the lake. Nothing of it is remembered.
class TimeForTwoScreen extends ConsumerStatefulWidget {
  const TimeForTwoScreen({super.key});

  @override
  ConsumerState<TimeForTwoScreen> createState() => _TimeForTwoScreenState();
}

class _TimeForTwoScreenState extends ConsumerState<TimeForTwoScreen>
    with SingleTickerProviderStateMixin {
  EveningLength _length = EveningLength.twenty;
  EveningFeel? _feel;

  /// From the room to the window, and through it.
  late final AnimationController _through;
  final ScrollController _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _through = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 560),
    );
  }

  @override
  void dispose() {
    _through.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _deal() async {
    if (_through.value > 0) return;
    final feel = _feel!;
    final hand = ref.read(eveningDealerProvider).deal(_length, feel);
    Haptics.commit();
    final near = !_scroll.hasClients || _scroll.offset < 160;
    if (!Motion.of(context).reduced && roomIsRoomy(context) && near) {
      await _through.forward();
      if (!mounted) return;
    }
    // In place of this page, so finishing goes back to where they came from.
    await Navigator.of(context).pushReplacement(
      RoomRoute<void>(
        builder: (_) => EveningScreen(hand: hand, feel: feel),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => RoomSurface(
    light: TogetherTable.light,
    builder: (context, light) {
      final roomy = roomIsRoomy(context);
      final width = MediaQuery.sizeOf(context).width.clamp(0.0, 520.0);
      final frame = RoomView.frameOf();
      final k = RoomView.scaleOf(width);
      final page = Scaffold(
        backgroundColor: Colors.transparent,
        body: Column(
          children: [
            Expanded(
              child: RoomScroll(
                controller: _scroll,
                builder: (context, scroll) => [
                  if (roomy)
                    _room(context, light, width, scroll)
                  else ...[
                    const RoomTopBar(title: 'Time for two'),
                    const Padding(
                      padding: EdgeInsets.fromLTRB(24, 12, 24, 4),
                      child: RoomText(
                        'One of you picks a candle. The other picks the '
                        'evening.',
                      ),
                    ),
                    for (final length in EveningLength.values)
                      _Row(
                        key: ValueKey('together-length-${length.minutes}'),
                        picture: SizedBox(
                          width: 64,
                          child: Center(
                            child: _Candle(
                              length: length,
                              lit: length == _length,
                              light: light,
                              scale: .62,
                            ),
                          ),
                        ),
                        title: '${length.minutes} min',
                        label: _said(length),
                        selected: length == _length,
                        onTap: () => _pickLength(length),
                      ),
                    const SizedBox(height: AppSpacing.lg),
                  ],
                  if (roomy)
                    Center(
                      child: SizedBox(
                        width: width,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 0, 12, 0),
                          child: Column(
                            children: [
                              for (var row = 0; row < 2; row++)
                                Padding(
                                  padding: EdgeInsets.only(top: row * 14),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      for (final feel
                                          in EveningFeel.values
                                              .skip(row * 3)
                                              .take(3))
                                        Expanded(
                                          child: _FeelTile(
                                            key: ValueKey(
                                              'together-feel-${feel.name}',
                                            ),
                                            feel: feel,
                                            selected: feel == _feel,
                                            onTap: () => _pickFeel(feel),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    )
                  else
                    for (final feel in EveningFeel.values)
                      _Row(
                        key: ValueKey('together-feel-${feel.name}'),
                        picture: SizedBox(
                          width: 64,
                          height: 60,
                          child: _FeelThing(
                            feel: feel,
                            room: const Size(60, 56),
                          ),
                        ),
                        title: feel.label,
                        line: feel.line,
                        label: '${feel.label}. ${feel.line}',
                        selected: feel == _feel,
                        onTap: () => _pickFeel(feel),
                      ),
                ],
              ),
            ),
            SafeArea(
              top: false,
              child: Center(
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                    child: GlassButton(
                      key: const ValueKey('together-deal'),
                      label: _feel == null
                          ? 'Pick an evening first'
                          : 'Deal the cards',
                      expand: true,
                      onPressed: _feel == null ? null : _deal,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
      return AnimatedBuilder(
        animation: _through,
        child: page,
        builder: (context, child) {
          final t = Curves.easeInOutCubic.transform(_through.value);
          if (t == 0) return child!;
          return Transform.scale(
            scale: 1 + 2.4 * t,
            alignment: Alignment.topLeft,
            origin: Offset(
              MediaQuery.sizeOf(context).width / 2,
              frame.centre.dy * k,
            ),
            child: child,
          );
        },
      );
    },
  );

  void _pickLength(EveningLength length) {
    Haptics.selection();
    setState(() => _length = length);
  }

  void _pickFeel(EveningFeel feel) {
    Haptics.selection();
    setState(() => _feel = feel);
  }

  static String _said(EveningLength length) =>
      'About ${length.minutes} minutes, ${length.cards} cards';

  Widget _room(
    BuildContext context,
    RoomLight light,
    double width,
    ValueNotifier<double> scroll,
  ) {
    final p = RoomPalette.of(light);
    final frame = RoomView.frameOf();
    final k = RoomView.scaleOf(width);
    return SizedBox(
      // The six evenings begin on the panelling.
      height: 548 * k,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          Positioned(
            top: 0,
            child: RoomView(
              light: light,
              width: width,
              scroll: scroll,
              words: const _Invitation(),
              children: [
                for (final (i, length) in EveningLength.values.indexed)
                  Positioned(
                    left: (const [84.0, 206.0, 328.0][i] - 60) * k,
                    top: (frame.back - 128) * k,
                    width: 120 * k,
                    height: (frame.names - frame.back + 128 + 40) * k,
                    child: SpringPressable(
                      key: ValueKey('together-length-${length.minutes}'),
                      onTap: () => _pickLength(length),
                      haptic: false,
                      growth: -5,
                      selected: length == _length,
                      inMutuallyExclusiveGroup: true,
                      semanticLabel: _said(length),
                      excludeChildSemantics: true,
                      child: Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.topCenter,
                        children: [
                          Positioned(
                            bottom: (frame.names - frame.back + 40 - 8) * k,
                            child: _Candle(
                              length: length,
                              lit: length == _length,
                              light: light,
                              scale: k,
                            ),
                          ),
                          Positioned(
                            top: (frame.names - frame.back + 128 - 5) * k,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(18),
                                color: length == _length
                                    ? const Color(0xFF793F58)
                                    : const Color(0x00793F58),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 6,
                                ),
                                child: Text(
                                  '${length.minutes} min',
                                  style:
                                      AppTextStyles.body(
                                        fontSize: 16.5,
                                        height: 1.2,
                                        fontWeight: FontWeight.w600,
                                      ).copyWith(
                                        color: length == _length
                                            ? Colors.white
                                            : p.ink,
                                      ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Positioned(
            left: 12,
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
    );
  }
}

/// The same candle, larger for longer.
class _Candle extends StatelessWidget {
  const _Candle({
    required this.length,
    required this.lit,
    required this.light,
    required this.scale,
  });
  final EveningLength length;
  final bool lit;
  final RoomLight light;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final size = switch (length) {
      EveningLength.ten => .74,
      EveningLength.twenty => 1.0,
      EveningLength.forty => 1.3,
    };
    return Transform.translate(
      offset: Offset(roomThingLean(RoomItem.time) * size * scale, 0),
      child: RoomThingView(
        item: RoomItem.time,
        light: light,
        scale: size * scale,
        lit: lit,
      ),
    );
  }
}

/// In the window, over the lake.
class _Invitation extends StatelessWidget {
  const _Invitation();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final ink = RoomPalette.of(RoomScope.of(context)).skyInk;
      final glass = box.maxWidth;
      return Align(
        alignment: Alignment.topCenter,
        child: Padding(
          // Clear of the moon.
          padding: EdgeInsets.only(top: glass * .095),
          child: SizedBox(
            width: glass * .85,
            height: glass * .40,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.topCenter,
              child: SizedBox(
                width: glass * .85,
                child: Column(
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        'Time for two',
                        textAlign: TextAlign.center,
                        style: AppTextStyles.heading(
                          fontSize: 29,
                          height: 1.1,
                          letterSpacing: -.9,
                        ).copyWith(color: ink),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'One of you picks a candle. The other picks the evening.',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.body(
                        fontSize: 15.5,
                        height: 1.35,
                        fontWeight: FontWeight.w500,
                      ).copyWith(color: ink),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

/// Something of the house for a sort of evening.
class _FeelThing extends StatelessWidget {
  const _FeelThing({required this.feel, required this.room});
  final EveningFeel feel;
  final Size room;

  @override
  Widget build(BuildContext context) {
    final item = switch (feel) {
      EveningFeel.easy => RoomItem.named('company'),
      EveningFeel.talk => RoomItem.named('listen'),
      EveningFeel.laugh => RoomItem.guess,
      EveningFeel.quiet => RoomItem.named('rest'),
      EveningFeel.fresh => RoomItem.named('walk'),
      EveningFeel.cosy => RoomItem.named('sleep'),
    };
    final size = roomThingSize(item);
    return Center(
      child: RoomThingView(
        item: item,
        light: RoomScope.of(context),
        scale: math.min(room.width / size.width, room.height / size.height),
        alive: false,
      ),
    );
  }
}

class _FeelTile extends StatelessWidget {
  const _FeelTile({
    super.key,
    required this.feel,
    required this.selected,
    required this.onTap,
  });
  final EveningFeel feel;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = RoomPalette.of(RoomScope.of(context));
    return SpringPressable(
      onTap: onTap,
      haptic: false,
      growth: -4,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      semanticLabel: '${feel.label}. ${feel.line}',
      excludeChildSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5),
        child: Column(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  height: 84,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.white.withValues(alpha: selected ? .26 : .15),
                        Colors.white.withValues(alpha: selected ? .16 : .06),
                      ],
                    ),
                    border: Border.all(
                      width: selected ? 3 : 1,
                      color: selected
                          ? const Color(0xFFF0A3BC)
                          : Colors.white.withValues(alpha: .22),
                    ),
                  ),
                  child: _FeelThing(feel: feel, room: const Size(94, 68)),
                ),
                if (selected)
                  const Positioned(
                    right: -3,
                    top: -5,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Color(0xFF793F58),
                        border: Border.fromBorderSide(
                          BorderSide(color: Colors.white, width: 2),
                        ),
                      ),
                      child: SizedBox.square(
                        dimension: 27,
                        child: Icon(
                          AppIcons.check,
                          size: 15,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 7),
            Text(
              feel.label,
              textAlign: TextAlign.center,
              style: AppTextStyles.body(
                fontSize: 15.5,
                height: 1.2,
                fontWeight: FontWeight.w600,
                letterSpacing: -.2,
              ).copyWith(color: p.ink),
            ),
            Text(
              feel.line,
              textAlign: TextAlign.center,
              style: AppTextStyles.body(
                fontSize: 13,
                height: 1.25,
              ).copyWith(color: p.ink.withValues(alpha: .90)),
            ),
          ],
        ),
      ),
    );
  }
}

/// A choice as a line to read, for large text and narrow phones.
class _Row extends StatelessWidget {
  const _Row({
    super.key,
    required this.picture,
    required this.title,
    required this.label,
    required this.selected,
    required this.onTap,
    this.line,
  });
  final Widget picture;
  final String title, label;
  final String? line;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
    child: SpringPressable(
      onTap: onTap,
      haptic: false,
      growth: -4,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      semanticLabel: label,
      excludeChildSemantics: true,
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadii.card),
          border: Border.all(
            width: 3,
            color: selected ? const Color(0xFFF0A3BC) : const Color(0x00F0A3BC),
          ),
        ),
        child: AppCard(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 60),
            child: Row(
              children: [
                picture,
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      RoomText(title),
                      if (line case final line?) RoomText.muted(line, size: 14),
                    ],
                  ),
                ),
                if (selected) const Icon(AppIcons.check, size: 20),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
