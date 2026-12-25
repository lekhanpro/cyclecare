import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../domain/garden.dart';
import 'drawn_plants.dart';

/// One picture in the garden art.
class _Sprite {
  const _Sprite(this.image, this.src, this.anchor, this.unit);

  final ui.Image image;
  final Rect src;

  /// Where it stands, in pixels from the corner of [src].
  final Offset anchor;

  /// Pixels to one unit of the scene it was rendered in. All plants share it, so
  /// a sprout and a bush keep their sizes beside each other.
  final double unit;
}

/// The rendered plants and found things, with drawn ones to stand in.
class GardenArt {
  const GardenArt._(this._sprites);

  /// Nothing loaded: every picture is drawn in code.
  static const GardenArt drawn = GardenArt._({});

  static const _dir = 'assets/pets/garden';
  static Future<GardenArt>? _loading;
  static GardenArt? _ready;

  final Map<String, _Sprite> _sprites;

  static GardenArt get ready => _ready ?? drawn;

  /// Loads once. Never fails: without the art it answers with [drawn], and
  /// tries again the next time.
  static Future<GardenArt> load({AssetBundle? bundle}) =>
      _loading ??= _read(bundle ?? rootBundle)
          .then<GardenArt>((art) => _ready = art)
          .catchError((Object _) {
            _loading = null;
            return drawn;
          });

  static Future<GardenArt> _read(AssetBundle bundle) async {
    final json =
        jsonDecode(await bundle.loadString('$_dir/garden.json'))
            as Map<String, dynamic>;
    final images = <String, ui.Image>{};
    for (final e in (json['atlases'] as Map<String, dynamic>).entries) {
      final file = (e.value as Map<String, dynamic>)['file'];
      final bytes = await bundle.load('$_dir/$file');
      final codec = await ui.instantiateImageCodec(
        bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
      );
      images[e.key] = (await codec.getNextFrame()).image;
      codec.dispose();
    }
    List<double> numbers(Object? list) => [
      for (final n in list! as List) (n as num).toDouble(),
    ];
    _Sprite sprite(Map<String, dynamic> item) {
      final [x, y, w, h] = numbers(item['rect']);
      final [ax, ay] = numbers(item['anchor']);
      return _Sprite(
        images[item['atlas']]!,
        Rect.fromLTWH(x, y, w, h),
        Offset(ax, ay),
        (item['pxPerUnit'] as num?)?.toDouble() ?? 1,
      );
    }

    return GardenArt._({
      for (final e in (json['items'] as Map<String, dynamic>).entries)
        e.key: sprite(e.value as Map<String, dynamic>),
    });
  }

  static final Paint _shade = Paint()
    ..shader = ui.Gradient.radial(Offset.zero, 1, const [
      Color(0x4d352c3c),
      Color(0x00352c3c),
    ]);

  /// The art casts no shadow of its own.
  static void _ground(Canvas canvas, double r) => canvas
    ..save()
    ..scale(r * 1.5, r * .42)
    ..drawCircle(Offset.zero, 1, _shade)
    ..restore();

  static final Paint _paint = Paint()..filterQuality = FilterQuality.medium;

  /// How tall a full plant is in the units of the render.
  static const double _plantUnits = 1.35;

  /// Draws a plant standing on [foot]. [height] is that of a full-grown one;
  /// younger stages come out smaller. [lean] is in radians.
  void plant(
    Canvas canvas,
    PlantKind kind, {
    required Offset foot,
    required double height,
    int stage = 3,
    double lean = 0,
  }) {
    canvas
      ..save()
      ..translate(foot.dx, foot.dy);
    _ground(canvas, height * (stage == 3 ? .22 : .15));
    if (lean != 0) canvas.rotate(lean);
    final sprite = _sprites['${kind.art}_$stage'];
    if (sprite != null) {
      final s = height / _plantUnits / sprite.unit;
      canvas.drawImageRect(
        sprite.image,
        sprite.src,
        -sprite.anchor * s & sprite.src.size * s,
        _paint,
      );
    } else {
      canvas
        ..scale(height / 100)
        ..translate(-drawnPlantFoot.dx, -drawnPlantFoot.dy);
      paintDrawnPlant(canvas, kind, stage);
    }
    canvas.restore();
  }

  /// Draws a found thing, whole, inside [box], resting on its lower edge.
  void thing(Canvas canvas, String id, Rect box) {
    final sprite = _sprites[id];
    if (sprite != null) {
      final fit = applyBoxFit(BoxFit.contain, sprite.src.size, box.size);
      canvas.drawImageRect(
        sprite.image,
        sprite.src,
        Alignment.bottomCenter.inscribe(fit.destination, box),
        _paint,
      );
      return;
    }
    canvas
      ..save()
      ..translate(box.left, box.top)
      ..scale(box.width, box.height);
    paintDrawnParcel(canvas);
    canvas.restore();
  }

  /// A piece of scenery, such as a lantern post. False when there is no art for it:
  /// scenery is left out rather than drawn some other way.
  bool prop(
    Canvas canvas,
    String id, {
    required Offset foot,
    required double height,
  }) {
    final sprite = _sprites[id];
    if (sprite == null) return false;
    final s = height / sprite.src.height;
    canvas.drawImageRect(
      sprite.image,
      sprite.src,
      foot - sprite.anchor * s & sprite.src.size * s,
      _paint,
    );
    return true;
  }
}

/// A plant or a found thing as a widget, repainted once the art has loaded.
class GardenPicture extends StatefulWidget {
  const GardenPicture.plant(PlantKind this.kind, {super.key, this.size = 48})
    : thing = null;
  const GardenPicture.thing(String this.thing, {super.key, this.size = 48})
    : kind = null;

  final PlantKind? kind;
  final String? thing;
  final double size;

  @override
  State<GardenPicture> createState() => _GardenPictureState();
}

class _GardenPictureState extends State<GardenPicture> with UsesGardenArt {
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size.square(widget.size),
      painter: _PicturePainter(art, widget.kind, widget.thing),
    ),
  );
}

/// Keeps [art] up to date in a widget that draws with it.
mixin UsesGardenArt<T extends StatefulWidget> on State<T> {
  GardenArt art = GardenArt.ready;

  @override
  void initState() {
    super.initState();
    GardenArt.load().then((loaded) {
      if (mounted && loaded != art) setState(() => art = loaded);
    });
  }
}

class _PicturePainter extends CustomPainter {
  const _PicturePainter(this.art, this.kind, this.thing);
  final GardenArt art;
  final PlantKind? kind;
  final String? thing;

  @override
  void paint(Canvas canvas, Size size) {
    if (kind case final kind?) {
      art.plant(
        canvas,
        kind,
        foot: Offset(size.width / 2, size.height * .94),
        height: size.height * .9,
      );
    }
    if (thing case final thing?) art.thing(canvas, thing, Offset.zero & size);
  }

  @override
  bool shouldRepaint(_PicturePainter old) =>
      old.art != art || old.kind != kind || old.thing != thing;
}
