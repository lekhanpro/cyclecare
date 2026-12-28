import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../together/domain/together_card.dart' show CardDeck;
import '../domain/partner_help.dart';
import '../domain/partner_offers.dart';
import 'room_art.dart';
import 'room_life.dart';
import 'room_light.dart';
import 'room_physics.dart';
import 'room_picture.dart';

/// A thing that stands in the room. One thing means one thing, on every page.
class RoomItem {
  const RoomItem(this.id, this.name, this.scene, this.tone, {this.symbol});

  /// In the manifest.
  final String id;

  /// What is written under it.
  final String name;

  /// For a build without its picture.
  final ArtScene scene;
  final AppTone tone;
  final String? symbol;

  static RoomItem offer(PartnerOffer offer) => _offers[offer.id]!;

  /// One of the twelve by its name, where it stands for itself.
  static RoomItem named(String offer) => _offers[offer]!;
  static RoomItem pick(HelpIdea idea) => offer(partnerOfferFor(idea));

  static const _offers = {
    'heat': RoomItem(
      'heat',
      'A heat pad',
      ArtScene.hotWaterBottle,
      AppTone.rose,
    ),
    'food': RoomItem('food', 'Food', ArtScene.bowl, AppTone.teal),
    'chores': RoomItem('chores', 'A chore', ArtScene.laundry, AppTone.sage),
    'company': RoomItem('company', 'Company', ArtScene.sofa, AppTone.teal),
    'listen': RoomItem(
      'listen',
      'Someone to listen',
      ArtScene.twoChairs,
      AppTone.peach,
    ),
    'rub': RoomItem('rub', 'A gentle rub', ArtScene.warmTowels, AppTone.violet),
    'rest': RoomItem('rest', 'A quiet evening', ArtScene.book, AppTone.violet),
    'sleep': RoomItem(
      'sleep',
      'An early night',
      ArtScene.moonHills,
      AppTone.blue,
    ),
    'space': RoomItem('space', 'Some space', ArtScene.sunWindow, AppTone.honey),
    'hug': RoomItem('hug', 'A hug', ArtScene.blanket, AppTone.magenta),
    'walk': RoomItem('walk', 'A walk', ArtScene.path, AppTone.sage),
    'stock': RoomItem('stock', 'The cupboard', ArtScene.leaves, AppTone.clay),
  };

  static const time = RoomItem(
    'candle',
    'Time for two',
    ArtScene.twoMugs,
    AppTone.honey,
  );
  static const cards = RoomItem(
    'cards',
    'Cards for two',
    ArtScene.cardFan,
    AppTone.magenta,
  );
  static const guess = RoomItem(
    'guess',
    'Guess me',
    ArtScene.hiddenCard,
    AppTone.honey,
  );
  static const tickets = RoomItem(
    'tickets',
    'Tonight?',
    ArtScene.lightsOut,
    AppTone.blue,
  );
  static const key = RoomItem(
    'key',
    'A code',
    ArtScene.notebook,
    AppTone.honey,
  );
  static const lantern = RoomItem(
    'lantern',
    'One minute',
    ArtScene.twoCircles,
    AppTone.teal,
  );
  static const listening = RoomItem(
    'mugs',
    'Ten minutes each',
    ArtScene.twoChairs,
    AppTone.clay,
  );
  static const warmth = RoomItem(
    'rub',
    'Massage and warmth',
    ArtScene.warmTowels,
    AppTone.peach,
  );
  static RoomItem deck(CardDeck deck) => RoomItem(
    'deck_${deck.name}',
    deck.title,
    ArtScene.cardFan,
    switch (deck) {
      CardDeck.easy => AppTone.sage,
      CardDeck.remember => AppTone.blue,
      CardDeck.whatIf => AppTone.honey,
      CardDeck.closer => AppTone.violet,
      CardDeck.thanks => AppTone.clay,
    },
  );

  static const plant = RoomItem('plant', '', ArtScene.leaves, AppTone.sage);
}

/// The size a thing has on a sill, in logical pixels: as rendered, or as a small
/// picture propped up in its place.
Size roomThingSize(RoomItem item) =>
    RoomArt.now.value.things[item.id]?.size ?? const Size(92, 108);

/// How far what a thing stands on is from the middle of its picture: a spoon or a
/// handle on one side does not move the name away from under the bowl.
double roomThingLean(RoomItem item) {
  final thing = RoomArt.now.value.things[item.id];
  return thing == null
      ? 0
      : (thing.size.width / 2 - thing.anchor.dx).clamp(-10.0, 10.0);
}

/// One thing with its shadow, its light and what moves on it. It stands on the
/// lower edge of its box.
class RoomThingView extends StatelessWidget {
  const RoomThingView({
    super.key,
    required this.item,
    required this.light,
    this.scale = 1,
    this.alive = true,
    this.lit,
  });

  final RoomItem item;
  final RoomLight light;
  final double scale;

  /// False leaves out flame and steam, for a thing in flight or in a list.
  final bool alive;

  /// Whether what can burn on it does. Null: after sunset.
  final bool? lit;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: RoomArt.now,
    builder: (context, art, _) {
      final thing = art.things[item.id];
      if (thing == null) {
        return _Propped(item: item, light: light, scale: scale);
      }
      final size = thing.size * scale;
      final burns = lit ?? light.lit;
      final glow = burns ? thing.glow : null;
      return SizedBox.fromSize(
        size: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            if (thing.shadow case final shadow?)
              Positioned(
                left: (thing.shadowRect?.left ?? 0) * scale,
                top: (thing.shadowRect?.top ?? 0) * scale,
                child: Opacity(
                  opacity: thing.shadowDepth[light.name] ?? 1,
                  child: RoomPicture(
                    file: shadow.of(light),
                    size: (thing.shadowRect?.size ?? thing.size) * scale,
                    // Soft all over, so half as fine is enough.
                    sharpness: 1.2,
                  ),
                ),
              ),
            RoomPicture(
              file: thing.files.of(light, lit: burns),
              size: size,
              orElse: (_) => _Propped(item: item, light: light, scale: scale),
            ),
            if (glow case (final at, final reach))
              Positioned.fromRect(
                rect: Rect.fromCircle(
                  center: at * scale,
                  radius: reach * scale,
                ),
                child: const IgnorePointer(child: RoomGlow()),
              ),
            if (thing.flame case final wick? when burns)
              Positioned(
                left: wick.dx * scale - 45 * scale * .62,
                top: wick.dy * scale - 104 * scale * .62,
                child: RoomFlameView(scale: scale * .62, alive: alive),
              ),
            if (alive)
              for (final (at, half) in thing.steams)
                Positioned(
                  left: (at.dx - 58) * scale,
                  top: (at.dy - 104) * scale,
                  child: RoomSteamView(
                    size: Size(116, 104) * scale,
                    mouth: half * scale,
                    tint: light.lit
                        ? const Color(0xFFFFE9D6)
                        : const Color(0xFFFFFFFF),
                  ),
                ),
          ],
        ),
      );
    },
  );
}

/// In place of a picture that is not there: the cut-paper scene of the same thing,
/// in a small wooden frame that stands on the sill.
class _Propped extends StatelessWidget {
  const _Propped({
    required this.item,
    required this.light,
    required this.scale,
  });
  final RoomItem item;
  final RoomLight light;
  final double scale;

  @override
  Widget build(BuildContext context) {
    final p = RoomPalette.of(light);
    final roles = item.tone.of(context);
    return Container(
      width: 92 * scale,
      height: 108 * scale,
      padding: EdgeInsets.all(5.5 * scale),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(17 * scale),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(p.frame, Colors.white, .25)!,
            p.frame,
            p.frameDark,
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF3A1E14).withValues(alpha: .30),
            blurRadius: 9 * scale,
            offset: Offset(2 * scale, 5 * scale),
          ),
        ],
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12 * scale),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: roles.wash,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12 * scale),
          child: Padding(
            padding: EdgeInsets.only(top: 12 * scale),
            child: PaperArt(item.scene, tone: item.tone),
          ),
        ),
      ),
    );
  }
}

/// Warm light in the air round a lamp, added to what is behind it.
class RoomGlow extends StatelessWidget {
  const RoomGlow({super.key, this.strength = 1});
  final double strength;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _GlowPainter(strength), size: Size.infinite);
}

class _GlowPainter extends CustomPainter {
  const _GlowPainter(this.strength);
  final double strength;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    canvas.drawCircle(
      box.center,
      size.shortestSide / 2,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = RadialGradient(
          colors: [
            Color.fromRGBO(255, 160, 80, .34 * strength),
            Color.fromRGBO(255, 150, 72, .13 * strength),
            const Color.fromRGBO(255, 150, 72, 0),
          ],
          stops: const [0, .38, 1],
        ).createShader(box),
    );
  }

  @override
  bool shouldRepaint(_GlowPainter old) => old.strength != strength;
}

/// The two small programs of the room and the noise one of them reads. Null until
/// they are ready, and for good where they cannot be.
abstract final class RoomShaders {
  static final ValueNotifier<ui.FragmentProgram?> flame = ValueNotifier(null);
  static final ValueNotifier<ui.FragmentProgram?> steam = ValueNotifier(null);
  static final ValueNotifier<ui.Image?> noise = ValueNotifier(null);
  static bool _asked = false;

  static void ensureLoaded() {
    if (_asked) return;
    _asked = true;
    for (final (asset, slot) in [
      ('shaders/room_flame.frag', flame),
      ('shaders/room_steam.frag', steam),
    ]) {
      unawaited(
        ui.FragmentProgram.fromAsset(
          asset,
        ).then<void>((p) => slot.value = p, onError: (Object _) {}),
      );
    }
    unawaited(() async {
      try {
        final data = await rootBundle.load('${RoomArt.folder}noise.png');
        final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
        noise.value = (await codec.getNextFrame()).image;
        codec.dispose();
      } catch (_) {
        // No steam then.
      }
    }());
  }
}

/// A candle flame, its foot at (45, 104) of a box 90 by 130.
class RoomFlameView extends StatefulWidget {
  const RoomFlameView({super.key, this.scale = 1, this.alive = true});
  final double scale;
  final bool alive;

  @override
  State<RoomFlameView> createState() => _RoomFlameViewState();
}

class _RoomFlameViewState extends State<RoomFlameView> {
  final RoomFlame _flame = RoomFlame();
  RoomClock? _clock;

  @override
  void initState() {
    super.initState();
    RoomShaders.ensureLoaded();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final clock = widget.alive ? RoomLife.maybeOf(context) : null;
    if (clock == _clock) return;
    _clock?.remove(_flame.step);
    _clock = clock?..add(_flame.step);
  }

  @override
  void dispose() {
    _clock?.remove(_flame.step);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ValueListenableBuilder(
      valueListenable: RoomShaders.flame,
      builder: (context, program, _) => RepaintBoundary(
        child: CustomPaint(
          size: const Size(90, 130) * widget.scale,
          painter: _FlamePainter(_flame, _clock, program, widget.scale),
        ),
      ),
    ),
  );
}

// The shaders below live as long as their painter. A browser draws the picture
// after paint has returned and reads the numbers of the shader only then: one
// disposed of at the end of paint drew nothing at all.

class _FlamePainter extends CustomPainter {
  _FlamePainter(this.flame, this.clock, this.program, this.scale)
    : super(repaint: clock?.frame);
  final RoomFlame flame;
  final RoomClock? clock;
  final ui.FragmentProgram? program;
  final double scale;
  ui.FragmentShader? _shader;

  @override
  void paint(Canvas canvas, Size size) {
    final foot = Offset(size.width / 2, size.height * .80);
    final glow = 60 * scale * flame.light;
    canvas.drawCircle(
      foot - Offset(0, 16 * scale),
      glow,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader =
            const RadialGradient(
              colors: [
                Color.fromRGBO(255, 176, 102, .50),
                Color.fromRGBO(255, 154, 72, .14),
                Color.fromRGBO(255, 154, 72, 0),
              ],
              stops: [0, .42, 1],
            ).createShader(
              Rect.fromCircle(
                center: foot - Offset(0, 16 * scale),
                radius: glow,
              ),
            ),
    );
    final program = this.program;
    if (program != null) {
      final shader = (_shader ??= program.fragmentShader())
        ..setFloat(0, 90)
        ..setFloat(1, 130)
        ..setFloat(2, flame.lean)
        ..setFloat(3, 46 * flame.tall)
        ..setFloat(4, 1)
        ..setFloat(5, clock?.time ?? 0)
        ..setFloat(6, flame.gust);
      canvas
        ..save()
        ..scale(scale)
        ..drawRect(const Rect.fromLTWH(0, 0, 90, 130), Paint()..shader = shader)
        ..restore();
      return;
    }
    final h = 40 * scale * flame.tall, w = 8.5 * scale;
    final tip = foot + Offset(flame.lean * scale, -h);
    canvas.drawPath(
      Path()
        ..moveTo(foot.dx, foot.dy)
        ..cubicTo(
          foot.dx - w * 1.5,
          foot.dy - h * .28,
          foot.dx - w * .5,
          foot.dy - h * .62,
          tip.dx,
          tip.dy,
        )
        ..cubicTo(
          foot.dx + w * .5,
          foot.dy - h * .62,
          foot.dx + w * 1.5,
          foot.dy - h * .28,
          foot.dx,
          foot.dy,
        ),
      Paint()
        ..shader =
            const LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              colors: [Color(0xFFFF9A34), Color(0xFFFFE9A8), Color(0xFFFFB347)],
            ).createShader(
              Rect.fromLTRB(foot.dx - w, tip.dy, foot.dx + w, foot.dy),
            ),
    );
  }

  @override
  bool shouldRepaint(_FlamePainter old) =>
      old.program != program || old.scale != scale || old.clock != clock;
}

/// Steam over a cup. A room that holds still shows none: a wisp that never moves
/// is a smudge.
class RoomSteamView extends StatelessWidget {
  const RoomSteamView({
    super.key,
    required this.size,
    required this.mouth,
    required this.tint,
  });
  final Size size;
  final double mouth;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    final clock = RoomLife.maybeOf(context);
    if (clock == null || RoomLife.still(context))
      return const SizedBox.shrink();
    RoomShaders.ensureLoaded();
    return IgnorePointer(
      child: ListenableBuilder(
        listenable: Listenable.merge([RoomShaders.steam, RoomShaders.noise]),
        builder: (context, _) {
          final program = RoomShaders.steam.value;
          final noise = RoomShaders.noise.value;
          if (program == null || noise == null) return const SizedBox.shrink();
          return RepaintBoundary(
            child: CustomPaint(
              size: size,
              painter: _SteamPainter(clock, program, noise, mouth, tint),
            ),
          );
        },
      ),
    );
  }
}

class _SteamPainter extends CustomPainter {
  _SteamPainter(this.clock, this.program, this.noise, this.mouth, this.tint)
    : super(repaint: clock.frame);
  final RoomClock clock;
  final ui.FragmentProgram program;
  final ui.Image noise;
  final double mouth;
  final Color tint;
  ui.FragmentShader? _shader;

  @override
  void paint(Canvas canvas, Size size) {
    // The program is drawn at the size it was judged at.
    const h = 210.0;
    final k = size.height / h;
    final w = size.width / k;
    // It rises as the room wakes and thins out as it falls asleep.
    final amount = .55 * math.min(1, clock.wake.rate);
    if (amount < .01) return;
    final shader = (_shader ??= program.fragmentShader())
      ..setFloat(0, w)
      ..setFloat(1, h)
      ..setFloat(2, clock.time)
      ..setFloat(3, amount)
      ..setFloat(4, 3 * roomNoise(clock.time * .2))
      ..setFloat(5, mouth / k);
    // No whirls and no finger: x, y, turn, radius.
    var at = 6;
    for (var i = 0; i < 3; i++) {
      for (final v in const [0.0, -400.0, 0.0, 30.0]) {
        shader.setFloat(at++, v);
      }
    }
    shader
      ..setFloat(18, tint.r)
      ..setFloat(19, tint.g)
      ..setFloat(20, tint.b)
      ..setImageSampler(0, noise);
    canvas
      ..save()
      ..scale(k)
      ..drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..shader = shader)
      ..restore();
  }

  @override
  bool shouldRepaint(_SteamPainter old) =>
      old.program != program || old.mouth != mouth || old.tint != tint;
}
