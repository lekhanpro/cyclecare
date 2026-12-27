import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/haptics.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../partner/room/room_light.dart';
import '../../partner/room/room_page.dart';
import '../../partner/room/room_parts.dart';
import '../../partner/room/room_sill.dart';
import '../../partner/room/room_things.dart';
import '../../partner/room/room_view.dart';
import '../application/together_controller.dart';
import '../domain/evening.dart';
import '../domain/together_card.dart';
import '../domain/together_records.dart';
import 'evening_lake.dart';
import 'hands_screen.dart';
import 'together_kit.dart';

/// The cards of one Time for two, one at a time, on a lake that both can read: the
/// phone lies between two people, and each has the card the right way up. Nothing
/// about it is stored, unless they write a line at the end.
class EveningScreen extends ConsumerStatefulWidget {
  const EveningScreen({super.key, required this.hand, required this.feel});

  final List<EveningCard> hand;
  final EveningFeel feel;

  @override
  ConsumerState<EveningScreen> createState() => _EveningScreenState();
}

class _EveningScreenState extends ConsumerState<EveningScreen> {
  int _at = 0;
  bool _done = false;

  /// One side only, for large words: which of the two it is for.
  bool _turned = false;

  final Stopwatch _since = Stopwatch()..start();
  bool? _side;

  /// Skip and Next are the same step, so a card that was passed over looks like any
  /// other. Two hands at once, one on each side, count once.
  void _advance({required bool far}) {
    if (_side != null && _side != far && _since.elapsedMilliseconds < 400) {
      return;
    }
    _side = far;
    _since.reset();
    Haptics.selection();
    setState(() {
      if (_at + 1 == widget.hand.length) {
        _done = true;
      } else {
        _at++;
      }
    });
  }

  void _finish() => setState(() => _done = true);

  double get _share =>
      widget.hand.length < 2 ? 0 : _at / (widget.hand.length - 1);

  /// How far along they are is only how late it is on the lake.
  static RoomLight _lightAt(double share, {required bool dark}) => share > .8
      ? RoomLight.night
      : dark || share > .3
      ? RoomLight.dusk
      : RoomLight.golden;

  @override
  Widget build(BuildContext context) {
    if (_done) return const EveningEnd();
    final light = _lightAt(_share, dark: context.isDark);
    final sun = light == RoomLight.night ? 86.0 : 96 - 80 * _share;
    final card = widget.hand[_at];
    final facing =
        roomIsRoomy(context) && MediaQuery.sizeOf(context).height >= 700;
    return RoomSurface(
      light: (_) => light,
      builder: (context, light) => Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(
          fit: StackFit.expand,
          children: [
            Semantics(
              label: 'Card ${_at + 1} of ${widget.hand.length}',
              child: EveningLake(
                light: light,
                sun: facing ? sun : sun * .5,
                level: facing ? .5 : (_turned ? .74 : .26),
                lantern: facing ? 74 : 60,
              ),
            ),
            if (facing) _both(context, card, light) else _one(card, light),
          ],
        ),
      ),
    );
  }

  Widget _both(BuildContext context, EveningCard card, RoomLight light) {
    final pad = MediaQuery.viewPaddingOf(context);
    // The same on both sides, whichever has the status bar.
    final edge = (pad.top > pad.bottom ? pad.top : pad.bottom) + 10;
    Widget side({required bool far}) => Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: LayoutBuilder(
          builder: (context, box) {
            final name = far ? 'far-' : '';
            Widget button(String key, String label, VoidCallback onTap) =>
                LakeButton(
                  key: ValueKey('together-$name$key'),
                  label: label,
                  onTap: onTap,
                );
            final skip = button('skip', 'Skip', () => _advance(far: far));
            final next = button('next', 'Next', () => _advance(far: far));
            final finish = button('finish', 'Finish', _finish);
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                (box.maxHeight * .215).clamp(56.0, 100.0),
                20,
                edge,
              ),
              child: Column(
                children: [
                  Expanded(child: _card(card, light, far: far)),
                  const SizedBox(height: 14),
                  if (box.maxHeight < 420)
                    Row(
                      children: [
                        Expanded(child: skip),
                        const SizedBox(width: 8),
                        SizedBox(width: 92, child: finish),
                        const SizedBox(width: 8),
                        Expanded(child: next),
                      ],
                    )
                  else ...[
                    EvenButtons(left: skip, right: next),
                    const SizedBox(height: 12),
                    SizedBox(width: 128, child: finish),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
    return Column(
      children: [
        // The other person's. A screen reader has the words once already.
        Expanded(
          child: ExcludeSemantics(
            child: RotatedBox(quarterTurns: 2, child: side(far: true)),
          ),
        ),
        Expanded(child: side(far: false)),
      ],
    );
  }

  Widget _one(EveningCard card, RoomLight light) => RotatedBox(
    quarterTurns: _turned ? 2 : 0,
    child: SafeArea(
      child: LayoutBuilder(
        builder: (context, box) => Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Column(
                children: [
                  EvenButtons(
                    left: LakeButton(
                      key: const ValueKey('together-turn'),
                      label: 'Turn',
                      onTap: () => setState(() => _turned = !_turned),
                    ),
                    right: LakeButton(
                      key: const ValueKey('together-finish'),
                      label: 'Finish',
                      onTap: _finish,
                    ),
                  ),
                  SizedBox(height: (box.maxHeight * .18 - 16).clamp(12, 110)),
                  Expanded(
                    child: _card(card, light, far: false, scrolls: true),
                  ),
                  const SizedBox(height: 12),
                  EvenButtons(
                    left: LakeButton(
                      key: const ValueKey('together-skip'),
                      label: 'Skip',
                      onTap: () => _advance(far: false),
                    ),
                    right: LakeButton(
                      key: const ValueKey('together-next'),
                      label: 'Next',
                      onTap: () => _advance(far: false),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _card(
    EveningCard card,
    RoomLight light, {
    required bool far,
    bool scrolls = false,
  }) {
    final talk = card.kind == EveningKind.talk;
    // Who begins changes sides with every card.
    final first = _at.isEven != far;
    return _Pushed(
      onPassed: () => _advance(far: far),
      child: AnimatedSwitcher(
        duration: Motion.of(context)(const Duration(milliseconds: 420)),
        switchInCurve: const Interval(.25, 1, curve: AppCurves.out),
        switchOutCurve: const Interval(.45, 1, curve: Curves.easeIn),
        // It leaves toward the one who reads it. The next comes from the horizon.
        transitionBuilder: (child, animation) {
          final comes = child.key == ValueKey(card.id);
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween(
                begin: Offset(0, comes ? -.10 : .35),
                end: Offset.zero,
              ).animate(animation),
              child: ScaleTransition(
                scale: Tween(
                  begin: comes ? .92 : 1.0,
                  end: 1.0,
                ).animate(animation),
                child: child,
              ),
            ),
          );
        },
        child: SizedBox.expand(
          key: ValueKey(card.id),
          child: LakeCard(
            dark: light.dark,
            child: _Words(
              // With something to press on it, the card keeps to the words.
              role: card.opensCircles && !far
                  ? null
                  : !talk
                  ? 'Both of you'
                  : scrolls
                  ? 'One begins, then swap'
                  : first
                  ? 'You first'
                  : 'Listen, then swap',
              text: card.text,
              ink: LakeCard.ink(light.dark),
              scrolls: scrolls,
              below: card.opensCircles && !far
                  ? LakeButton(
                      key: const ValueKey('together-open-circles'),
                      label: 'Light the lantern',
                      onTap: () => Navigator.of(context).push(
                        RoomRoute<void>(builder: (_) => const HandsScreen()),
                      ),
                    )
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}

/// Pushed far enough to either side, a card is passed. It comes back otherwise.
class _Pushed extends StatefulWidget {
  const _Pushed({required this.onPassed, required this.child});
  final VoidCallback onPassed;
  final Widget child;

  @override
  State<_Pushed> createState() => _PushedState();
}

class _PushedState extends State<_Pushed> with SingleTickerProviderStateMixin {
  late final AnimationController _x;

  @override
  void initState() {
    super.initState();
    _x = AnimationController.unbounded(vsync: this, value: 0);
  }

  @override
  void dispose() {
    _x.dispose();
    super.dispose();
  }

  void _release(DragEndDetails details, double width) {
    final speed = details.primaryVelocity ?? 0;
    final flung = speed.abs() > 700 && speed.sign == _x.value.sign;
    if (_x.value.abs() > width * .28 || flung) {
      _x.value = 0;
      widget.onPassed();
    } else if (Motion.of(context).reduced) {
      _x.value = 0;
    } else {
      _x.animateTo(
        0,
        duration: const Duration(milliseconds: 260),
        curve: AppCurves.out,
      );
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => GestureDetector(
      excludeFromSemantics: true,
      onHorizontalDragUpdate: (details) =>
          _x.value += details.primaryDelta ?? 0,
      onHorizontalDragEnd: (details) => _release(details, box.maxWidth),
      onHorizontalDragCancel: () => _x.value = 0,
      child: AnimatedBuilder(
        animation: _x,
        child: widget.child,
        builder: (context, child) =>
            Transform.translate(offset: Offset(_x.value, 0), child: child),
      ),
    ),
  );
}

/// What a card says, in the largest words that stand on it whole.
class _Words extends StatelessWidget {
  const _Words({
    required this.role,
    required this.text,
    required this.ink,
    required this.scrolls,
    this.below,
  });
  final String? role;
  final String text;
  final Color ink;
  final bool scrolls;
  final Widget? below;

  static const _sizes = [28.0, 25.0, 23.0, 21.0, 19.0, 17.0];

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final scaler = MediaQuery.textScalerOf(context);
      final room =
          box.maxHeight -
          36 -
          (role == null ? 0 : scaler.scale(15.5) * 1.3 + 8) -
          (below == null ? 0 : 62);
      var size = !scrolls
          ? _sizes.last
          : scaler.scale(10) > 15
          ? 20.0
          : 24.0;
      if (!scrolls) {
        for (final s in _sizes) {
          final painter = TextPainter(
            text: TextSpan(text: text, style: roomSay(s, ink, height: 1.16)),
            textDirection: Directionality.of(context),
            textScaler: scaler,
          )..layout(maxWidth: box.maxWidth - 48);
          final fits = painter.height <= room;
          painter.dispose();
          if (fits) {
            size = s;
            break;
          }
        }
      }
      final words = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (role case final role?) ...[
            Text(
              role,
              textAlign: TextAlign.center,
              style: AppTextStyles.body(
                fontSize: 15.5,
                height: 1.3,
                fontWeight: FontWeight.w500,
              ).copyWith(color: ink.withValues(alpha: .84)),
            ),
            const SizedBox(height: 8),
          ],
          Semantics(
            liveRegion: true,
            child: WholeWords(
              text,
              textAlign: TextAlign.center,
              style: roomSay(size, ink, height: 1.16),
            ),
          ),
          if (below != null) ...[const SizedBox(height: 10), below!],
        ],
      );
      return Center(
        child: SingleChildScrollView(
          physics: scrolls ? null : const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: words,
        ),
      );
    },
  );
}

/// The end of an evening: the room at night, the candle out. It asks for nothing.
class EveningEnd extends ConsumerStatefulWidget {
  const EveningEnd({super.key});

  @override
  ConsumerState<EveningEnd> createState() => _EveningEndState();
}

class _EveningEndState extends ConsumerState<EveningEnd> {
  late final _closing =
      eveningClosings[ref
          .read(togetherRandomProvider)
          .nextInt(eveningClosings.length)];
  bool _kept = false;

  Future<void> _keep() async {
    final kept = await showAppSheet<bool>(
      context: context,
      title: 'A line about tonight',
      child: const _KeepLine(),
    );
    if (mounted && kept == true) setState(() => _kept = true);
  }

  Widget _room(BuildContext context, RoomLight light) => LayoutBuilder(
    builder: (context, box) {
      final width = box.maxWidth.clamp(0.0, 520.0);
      final frame = RoomView.frameOf();
      Widget thing(RoomItem item, double x, double scale) => RoomPlace(
        foot: Offset(x, frame.back + 7),
        size: roomThingSize(item) * scale,
        child: RoomThingView(
          item: item,
          light: light,
          scale: scale * RoomView.scaleOf(width),
          lit: false,
        ),
      );
      return Center(
        child: RoomView(
          light: light,
          width: width,
          words: WindowWords(words: _closing.title),
          children: [
            thing(RoomItem.time, 92, 1),
            if (roomHasCompanion(ref))
              ...roomSill(context, const [], companion: true)
            else
              thing(RoomItem.listening, 312, .9),
          ],
        ),
      );
    },
  );

  @override
  Widget build(BuildContext context) => RoomSurface(
    light: (_) => RoomLight.night,
    builder: (context, light) => Scaffold(
      backgroundColor: Colors.transparent,
      body: Reveal(
        child: Column(
          children: [
            Expanded(
              child: RoomScroll(
                builder: (context, _) => [
                  if (roomIsRoomy(context))
                    _room(context, light)
                  else ...[
                    SizedBox(height: MediaQuery.paddingOf(context).top + 16),
                    // A small screen is for the words.
                    if (MediaQuery.sizeOf(context).height >= 760)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: RoomVignette(light: light),
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                      child: Text(
                        _closing.title,
                        textAlign: TextAlign.center,
                        style: roomSay(
                          28,
                          RoomPalette.of(light).ink,
                          height: 1.16,
                        ),
                      ),
                    ),
                  ],
                  Padding(
                    padding: const EdgeInsets.fromLTRB(28, 0, 28, 0),
                    child: RoomText(_closing.line, align: TextAlign.center),
                  ),
                ],
              ),
            ),
            SafeArea(
              top: false,
              child: Center(
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                    child: Column(
                      children: [
                        GlassButton(
                          key: const ValueKey('together-done'),
                          label: 'Done',
                          expand: true,
                          onPressed: () => leaveTogether(context),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        if (_kept)
                          const Padding(
                            padding: EdgeInsets.symmetric(
                              vertical: AppSpacing.md,
                            ),
                            child: SmallPrint(
                              'Kept, on this phone.',
                              align: TextAlign.center,
                            ),
                          )
                        else
                          GlassButton(
                            key: const ValueKey('together-keep-line'),
                            label: 'Keep a line about tonight',
                            kind: GlassButtonKind.glass,
                            expand: true,
                            onPressed: _keep,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _KeepLine extends ConsumerStatefulWidget {
  const _KeepLine();

  @override
  ConsumerState<_KeepLine> createState() => _KeepLineState();
}

class _KeepLineState extends ConsumerState<_KeepLine> {
  final _line = TextEditingController();

  @override
  void dispose() {
    _line.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_line.text.trim().isEmpty) return;
    final saved = await saveTogether(
      context,
      () => ref.read(togetherProvider.notifier).keepLine(_line.text),
    );
    if (saved && mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      LineField(
        controller: _line,
        label: 'One line',
        limit: lineLimit,
        autofocus: true,
        onSubmitted: _save,
      ),
      const SizedBox(height: AppSpacing.md),
      const SmallPrint(
        'It is kept on this phone, under Kept. Anyone who can open the app here '
        'can read it, and you can remove it there at any time.',
      ),
      const SizedBox(height: AppSpacing.lg),
      ListenableBuilder(
        listenable: _line,
        builder: (context, _) => GlassButton(
          key: const ValueKey('together-save-line'),
          label: 'Keep it',
          expand: true,
          onPressed: _line.text.trim().isEmpty ? null : _save,
        ),
      ),
    ],
  );
}
