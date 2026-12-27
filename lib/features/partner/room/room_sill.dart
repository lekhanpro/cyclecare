import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../pet/pet_models.dart';
import '../../pet/pet_provider.dart';
import '../../pet/presentation/pet_actor.dart';
import '../../pet/presentation/pet_controller.dart';
import 'room_art.dart';
import 'room_light.dart';
import 'room_page.dart';
import 'room_things.dart';
import 'room_view.dart';

/// Something on the sill that can be opened.
class SillChoice {
  const SillChoice(this.item, this.onTap, {this.hint});
  final RoomItem item;
  final VoidCallback onTap;

  /// For a screen reader, after the name: "Asha chose this".
  final String? hint;
}

/// Up to three things on the sill with their names under it, and the companion
/// between them where there is one. Hand them to [RoomView.children].
List<Widget> roomSill(
  BuildContext context,
  List<SillChoice> choices, {
  required bool companion,
  RoomFrame? frame,
}) {
  final f = frame ?? RoomView.frameOf();
  final light = RoomScope.of(context);
  // With company they stand closer to the walls.
  final spots = switch (choices.length) {
    1 => [companion ? 92.0 : 206.0],
    2 => companion ? const [70.0, 332.0] : const [110.0, 302.0],
    _ => companion ? const [58.0, 150.0, 336.0] : const [70.0, 206.0, 342.0],
  };
  return [
    for (final (i, choice) in choices.take(3).indexed)
      _SillThing(
        key: ValueKey('room-${choice.item.id}'),
        choice: choice,
        frame: f,
        light: light,
        x: spots[i],
        // The middle one stands a step back and the widest things a little small,
        // so that three fit beside a rabbit.
        most: companion ? (i == 1 && choices.length > 2 ? 96 : 112) : 118,
        // Two names side by side take two lines each rather than meet.
        name: companion && choices.length > 2 && i < 2 ? 88 : 124,
        foot: f.back,
      ),
    if (companion) _Companion(frame: f),
  ];
}

class _SillThing extends StatelessWidget {
  const _SillThing({
    super.key,
    required this.choice,
    required this.frame,
    required this.light,
    required this.x,
    required this.most,
    required this.name,
    required this.foot,
  });
  final SillChoice choice;
  final RoomFrame frame;
  final RoomLight light;
  final double x, most, name, foot;

  static const double _width = 124, _above = 128;

  @override
  Widget build(BuildContext context) {
    final k = RoomScale.of(context);
    final p = RoomPalette.of(light);
    final size = roomThingSize(choice.item);
    final fit = size.width > most ? most / size.width : 1.0;
    final under = frame.size.height - foot - 4;
    final art = RoomArt.now.value.things[choice.item.id];
    // Its foot is a little above the lower edge of its picture.
    final sink = art == null ? 0.0 : (art.size.height - art.anchor.dy) * fit;
    return Positioned(
      left: (x - _width / 2) * k,
      top: (foot - _above) * k,
      width: _width * k,
      height: (_above + under) * k,
      child: SpringPressable(
        onTap: choice.onTap,
        growth: -5,
        semanticLabel: [
          choice.item.name,
          if (choice.hint != null) choice.hint!,
        ].join('. '),
        excludeChildSemantics: true,
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.topCenter,
          children: [
            Positioned(
              bottom: (under - sink) * k,
              child: Hero(
                tag: 'room-${choice.item.id}',
                child: RoomThingView(
                  item: choice.item,
                  light: light,
                  scale: fit * k,
                ),
              ),
            ),
            Positioned(
              top: (_above + frame.names - foot) * k,
              width: name * k,
              child: Text(
                choice.item.name,
                textAlign: TextAlign.center,
                maxLines: 2,
                style: AppTextStyles.body(
                  fontSize: 15.5,
                  height: 1.17,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -.2,
                ).copyWith(color: p.ink),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Whether a companion stands on the sill here. Only where it is shown everywhere:
/// "Quiet" keeps it on the Care tab.
bool roomHasCompanion(WidgetRef ref) =>
    ref.watch(petProvider).valueOrNull?.visibility == CompanionVisibility.show;

/// The companion as it is everywhere else: its own art, its own motion, its own
/// light. It answers a touch and nothing else, least of all an update.
class _Companion extends ConsumerStatefulWidget {
  const _Companion({required this.frame});
  final RoomFrame frame;

  @override
  ConsumerState<_Companion> createState() => _CompanionState();
}

class _CompanionState extends ConsumerState<_Companion> {
  final PetController _pet = PetController();

  /// How much of its box the character fills, and what is under its feet.
  static const double _fill = .80, _under = .035;

  @override
  void dispose() {
    _pet.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(petProvider).valueOrNull;
    if (state == null) return const SizedBox.shrink();
    final k = RoomScale.of(context);
    final light = RoomScope.of(context);
    final height = widget.frame.companionHeight / _fill;
    final box = height / PetActor.heightFor(1);
    final foot = widget.frame.companion;
    return Positioned(
      left: (foot.dx - box / 2) * k,
      top: (foot.dy - height * (1 - _under)) * k,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // Where it touches the wood.
          Positioned(
            left: box * .22 * k,
            right: box * .22 * k,
            bottom: height * (_under - .045) * k,
            height: height * .10 * k,
            child: const DecoratedBox(
              decoration: ShapeDecoration(
                shape: OvalBorder(),
                gradient: RadialGradient(
                  colors: [
                    Color(0x66301810),
                    Color(0x33301810),
                    Color(0x00301810),
                  ],
                  stops: [0, .55, 1],
                  transform: _Flat(),
                ),
              ),
            ),
          ),
          PetActor(
            type: state.type,
            controller: _pet,
            width: box * k,
            still: companionHoldsStill(context, state.motion),
            dark: light.dark,
          ),
        ],
      ),
    );
  }
}

/// A round gradient pressed flat into its box.
class _Flat extends GradientTransform {
  const _Flat();

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) {
    // A radial gradient takes the shorter side for its reach.
    final wide = bounds.width / bounds.height;
    return Matrix4.identity()
      ..translate(bounds.center.dx)
      ..scale(wide, 1.0)
      ..translate(-bounds.center.dx);
  }
}
