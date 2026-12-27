import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../../core/theme/app_motion.dart';
import '../domain/garden.dart';
import '../domain/sky.dart';
import '../pet_models.dart';
import 'baked_scenery.dart';
import 'garden_art.dart';
import 'pet_actor.dart';
import 'pet_controller.dart';
import 'scene_palette.dart';
import 'scenery_painter.dart';

/// The garden with the companion living in it.
///
/// Three pictures on top of each other: the land, painted once; the light in
/// the air; and the companion with today's plant beside it. The moving ones
/// all follow the companion's clock.
class GardenScene extends StatefulWidget {
  const GardenScene({
    super.key,
    required this.type,
    required this.controller,
    required this.band,
    required this.still,
    this.gentle = false,
    this.tint,
    this.plants = const [],
    this.today,
    this.growth = 0,
    this.placed = const {},
    this.held,
    this.petShare = .58,
    this.petFoot = .84,
    this.horizon = .52,
    this.sun,
    this.rounded = true,
    this.touchable = true,
    this.behindPet,
    this.semanticLabel,
    this.semanticActions = const {},
    this.onTapGround,
  });

  final PetType type;
  final PetController controller;
  final SkyBand band;
  final bool still;
  final bool gentle;
  final Color? tint;

  /// Every plant of this bed. The one for [today] is drawn apart, in front.
  final List<GardenPlant> plants;
  final DateTime? today;

  /// Raise it to watch today's plant come up again.
  final int growth;
  final Map<int, String> placed;

  /// Id of the found thing in its paws.
  final String? held;

  /// Width of the companion as a share of the scene.
  final double petShare;

  /// Where it stands, from the top.
  final double petFoot;
  final double horizon;

  /// Where the sun or moon is. Null for its usual place.
  final Offset? sun;
  final bool rounded;
  final bool touchable;

  /// Between the land and the companion, such as the breathing ring.
  final Widget? behindPet;
  final String? semanticLabel;
  final Map<CustomSemanticsAction, VoidCallback> semanticActions;
  final VoidCallback? onTapGround;

  @override
  State<GardenScene> createState() => _GardenSceneState();
}

class _GardenSceneState extends State<GardenScene> with UsesGardenArt {
  /// The clock when today's plant began to grow, or null once it has.
  double? _growing;

  @override
  void didUpdateWidget(GardenScene old) {
    super.didUpdateWidget(old);
    if (old.growth != widget.growth && !widget.still) {
      _growing = widget.controller.time;
    }
  }

  /// One closure per thing held, so the companion is not rebuilt for it.
  String? _heldFor;
  GardenArt? _heldArt;
  void Function(Canvas, Rect)? _held;

  void Function(Canvas, Rect)? _heldPainter() {
    final id = widget.held;
    if (id == null) return null;
    if (id != _heldFor || art != _heldArt) {
      final from = art;
      _heldFor = id;
      _heldArt = from;
      _held = (canvas, box) => from.thing(canvas, id, box);
    }
    return _held;
  }

  @override
  Widget build(BuildContext context) {
    final palette = ScenePalette.of(
      widget.band,
      dark: Theme.of(context).brightness == Brightness.dark,
      gentle: widget.gentle,
    );
    GardenPlant? today;
    final others = <GardenPlant>[];
    for (final plant in widget.plants) {
      plant.date == widget.today ? today = plant : others.add(plant);
    }
    return LayoutBuilder(
      builder: (context, box) {
        final size = box.biggest;
        // On a wide screen the companion keeps to the height it has room for.
        final width = math.min(
          size.width * widget.petShare,
          size.height * .66 * 1172 / 1242,
        );
        final petHeight = PetActor.heightFor(width);
        // The artwork stands a little above the bottom edge of its own box.
        final top = size.height * widget.petFoot - petHeight * .955;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onTap: widget.onTapGround,
                child: BakedScenery(
                  painter: SceneryPainter(
                    palette: palette,
                    art: art,
                    tint: widget.tint,
                    plants: others,
                    placed: widget.placed,
                    horizon: widget.horizon,
                    sun: widget.sun ?? SceneryPainter.usualSun,
                    rounded: widget.rounded,
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _AirPainter(
                      controller: widget.controller,
                      band: widget.band,
                      dark: palette.isDark,
                    ),
                  ),
                ),
              ),
            ),
            if (widget.behindPet case final behind?)
              Positioned.fill(child: behind),
            Positioned(
              left: (size.width - width) / 2,
              top: top,
              child: PetActor(
                type: widget.type,
                controller: widget.controller,
                width: width,
                still: widget.still,
                touchable: widget.touchable,
                dark: palette.isDark,
                held: _heldPainter(),
                semanticLabel: widget.semanticLabel,
                semanticActions: widget.semanticActions,
              ),
            ),
            if (today != null)
              Positioned.fill(
                child: IgnorePointer(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: _TodayPainter(
                        controller: widget.controller,
                        art: art,
                        plant: today,
                        growing: _growing,
                        still: widget.still,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Today's plant, in front on the right: it comes up when the day is recorded,
/// then only moves with the air.
class _TodayPainter extends CustomPainter {
  _TodayPainter({
    required this.controller,
    required this.art,
    required this.plant,
    required this.growing,
    required this.still,
  }) : super(repaint: controller.frame);

  final PetController controller;
  final GardenArt art;
  final GardenPlant plant;
  final double? growing;
  final bool still;

  static const _stageSeconds = .55;

  @override
  void paint(Canvas canvas, Size size) {
    var stage = 3;
    var swell = 1.0;
    final from = growing;
    if (from != null && !still) {
      // Waits for the hop, then sprout, half grown, whole.
      final t = math.max(0.0, controller.time - from - .5);
      if (t < _stageSeconds * 3) {
        stage = 1 + t ~/ _stageSeconds;
        swell =
            .55 + .45 * AppCurves.springy.transform((t / _stageSeconds) % 1);
      }
    }
    final sway = still ? 0.0 : math.sin(controller.time * 1.1) * .022;
    art.plant(
      canvas,
      plant.kind,
      foot: Offset(size.width * .88, size.height * .915),
      height: size.height * .23 * plant.scale * swell,
      stage: stage,
      lean: plant.lean * math.pi / 180 * .5 + sway,
    );
  }

  @override
  bool shouldRepaint(_TodayPainter old) =>
      old.plant.date != plant.date ||
      old.plant.kind != plant.kind ||
      old.art != art ||
      old.growing != growing ||
      old.still != still;
}

/// Seeds drifting by day, fireflies after sunset. Twelve at most.
class _AirPainter extends CustomPainter {
  _AirPainter({
    required this.controller,
    required this.band,
    required this.dark,
  }) : super(repaint: controller.frame);

  final PetController controller;
  final SkyBand band;
  final bool dark;

  static Paint _dot(Color color) => Paint()
    ..shader = ui.Gradient.radial(
      Offset.zero,
      1,
      [color, color.withValues(alpha: .5), color.withValues(alpha: 0)],
      const [0, .28, 1],
    );
  static final Paint _seed = _dot(const Color(0xfffffaf0));
  static final Paint _firefly = _dot(const Color(0xffffe08a));

  @override
  void paint(Canvas canvas, Size size) {
    final flies = dark || band == SkyBand.dusk;
    final count = flies ? 12 : 8;
    final paint = flies ? _firefly : _seed;
    final t = controller.time;
    for (var i = 0; i < count; i++) {
      final a = i * 2.399, slow = .05 + (i % 5) * .011;
      final x =
          ((i * .381966 + t * slow * (flies ? .12 : .30)) % 1.1 - .05) +
          math.sin(t * .31 + a) * .03;
      final y =
          (flies ? .44 : .20) +
          ((i * .618034) % 1) * (flies ? .42 : .52) +
          math.sin(t * .47 + a * 1.7) * .025;
      final glow = flies
          ? math.pow(.5 + .5 * math.sin(t * (.9 + i % 3 * .23) + a), 2)
          : .6 + .2 * math.sin(t * .6 + a);
      final r = flies ? 6.0 + i % 3 * 1.6 : 2.6 + i % 3 * .8;
      paint.color = Color.fromRGBO(0, 0, 0, (glow * .9).clamp(0.0, 1.0));
      canvas
        ..save()
        ..translate(x * size.width, y * size.height)
        ..scale(r)
        ..drawCircle(Offset.zero, 1, paint)
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_AirPainter old) => old.band != band || old.dark != dark;
}
