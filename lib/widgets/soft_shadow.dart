import 'dart:collection';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

import 'glass_outline.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Soft shadows, drawn once
//
// A shadow that must not show through its pane needs a blur for each layer and
// a clip in the pane's shape, every frame, for every card and button on the
// page. Here the whole shadow, with the pane already cut out of it, is painted
// once into a small image and stretched into place: one textured mesh, no blur
// and no clip. Cards of any size with the same corners share one image.
//
// The image is one pixel per point. A shadow is all soft edges, so a phone's
// extra pixels would only cost memory.
// ─────────────────────────────────────────────────────────────────────────────

/// Paints [shadows] around [outline], outside it only.
void paintSoftShadows(
  Canvas canvas,
  GlassOutline outline,
  List<BoxShadow> shadows,
) {
  if (shadows.isEmpty || outline.rect.isEmpty) return;
  final patch = _patchFor(outline, shadows);
  final rect = outline.shape == BoxShape.circle
      ? Rect.fromCircle(
          center: outline.rect.center,
          radius: outline.rect.shortestSide / 2,
        )
      : outline.rect;
  canvas.drawVertices(
    patch.mesh(rect),
    BlendMode.srcOver,
    Paint()..shader = patch.shader,
  );
}

@immutable
class _PatchKey {
  const _PatchKey(this.size, this.radius, this.shape, this.shadows);

  final Size size;
  final BorderRadius radius;
  final BoxShape shape;
  final List<BoxShadow> shadows;

  @override
  bool operator ==(Object other) =>
      other is _PatchKey &&
      other.size == size &&
      other.radius == radius &&
      other.shape == shape &&
      listEquals(other.shadows, shadows);

  @override
  int get hashCode => Object.hash(size, radius, shape, Object.hashAll(shadows));
}

/// Most of the app needs fewer than twenty. The cap is for a screen that
/// animates the size of something small.
const int _maxPatches = 48;
final LinkedHashMap<_PatchKey, _ShadowPatch> _patches = LinkedHashMap();

/// How many shadow images are alive, for tests.
@visibleForTesting
int get debugShadowPatchCount => _patches.length;

_ShadowPatch _patchFor(GlassOutline outline, List<BoxShadow> shadows) {
  var reach = 0.0;
  var blur = 0.0;
  for (final s in shadows) {
    reach = math.max(
      reach,
      s.blurRadius * 1.5 + s.spreadRadius + s.offset.distance,
    );
    blur = math.max(blur, s.blurRadius);
  }
  reach = (reach + 2).ceilToDouble();
  final rect = outline.rect;
  final circle = outline.shape == BoxShape.circle;
  // Past this length an edge is straight and its shadow is the same all the way
  // along, so the middle can be stretched.
  final corner = math.min(
    GlassOutline.largestRadius(outline.radius),
    rect.shortestSide / 2,
  );
  final long = ((corner + blur * 1.6) * 2 + 4).ceilToDouble();
  // In steps, so a button that grows with its label does not make an image for
  // every point on the way.
  double side(double length) => length >= long
      ? long
      : math.max((length / 4).round() * 4.0, (corner * 2).ceilToDouble());
  final size = circle
      ? Size.square(rect.shortestSide.roundToDouble())
      : Size(side(rect.width), side(rect.height));
  final key = _PatchKey(
    size,
    circle ? BorderRadius.zero : outline.radius,
    outline.shape,
    shadows,
  );
  final found = _patches.remove(key);
  if (found != null) return _patches[key] = found;
  if (_patches.length >= _maxPatches) {
    _patches.remove(_patches.keys.first)!.image.dispose();
  }
  return _patches[key] = _ShadowPatch.paint(key, reach);
}

class _ShadowPatch {
  _ShadowPatch._(this.image, this.size, this.reach)
    : shader = ui.ImageShader(
        image,
        TileMode.clamp,
        TileMode.clamp,
        Matrix4.identity().storage,
        filterQuality: FilterQuality.low,
      );

  factory _ShadowPatch.paint(_PatchKey key, double reach) {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final outline = GlassOutline(
      Offset(reach, reach) & key.size,
      key.radius,
      key.shape,
    );
    for (final shadow in key.shadows) {
      final bounds = outline.rect
          .shift(shadow.offset)
          .inflate(shadow.spreadRadius);
      final paint = Paint()
        ..color = shadow.color
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, shadow.blurSigma);
      if (key.shape == BoxShape.circle) {
        canvas.drawCircle(bounds.center, bounds.shortestSide / 2, paint);
      } else {
        canvas.drawRRect(key.radius.toRRect(bounds), paint);
      }
    }
    // Cut the pane out, a hair inside its edge so no gap shows beside the rim.
    outline
        .deflate(0.5)
        .draw(
          canvas,
          Paint()
            ..blendMode = BlendMode.dstOut
            ..color = const Color(0xFF000000),
        );
    final picture = recorder.endRecording();
    final image = picture.toImageSync(
      (key.size.width + reach * 2).round(),
      (key.size.height + reach * 2).round(),
    );
    picture.dispose();
    return _ShadowPatch._(image, key.size, reach);
  }

  final ui.Image image;
  final ui.ImageShader shader;

  /// The pane's size in the image, and the room for its shadow around it.
  final Size size;
  final double reach;

  /// The eight cells around the pane's middle, stretched to fit [rect]. The
  /// middle itself is empty and is left out.
  ui.Vertices mesh(Rect rect) {
    final outer = rect.inflate(reach);
    final cx = reach + size.width / 2;
    final cy = reach + size.height / 2;
    // Never past the middle, for a pane a point smaller than its image.
    final w = math.min(cx - 1, outer.width / 2);
    final h = math.min(cy - 1, outer.height / 2);
    final xs = [outer.left, outer.left + w, outer.right - w, outer.right];
    final ys = [outer.top, outer.top + h, outer.bottom - h, outer.bottom];
    final us = [0.0, cx - 1, cx + 1, image.width.toDouble()];
    final vs = [0.0, cy - 1, cy + 1, image.height.toDouble()];
    final positions = Float32List(32);
    final texture = Float32List(32);
    for (var i = 0; i < 16; i++) {
      positions[i * 2] = xs[i % 4];
      positions[i * 2 + 1] = ys[i ~/ 4];
      texture[i * 2] = us[i % 4];
      texture[i * 2 + 1] = vs[i ~/ 4];
    }
    return ui.Vertices.raw(
      ui.VertexMode.triangles,
      positions,
      textureCoordinates: texture,
      indices: _cells,
    );
  }

  static final Uint16List _cells = Uint16List.fromList([
    for (var row = 0; row < 3; row++)
      for (var column = 0; column < 3; column++)
        if (row != 1 || column != 1)
          for (final (dx, dy) in const [
            (0, 0), (1, 0), (0, 1), //
            (1, 0), (1, 1), (0, 1),
          ])
            (row + dy) * 4 + column + dx,
  ]);
}
