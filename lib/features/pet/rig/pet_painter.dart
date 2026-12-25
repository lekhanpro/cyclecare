import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'pet_assets.dart';
import 'pet_rig_engine.dart';

/// Draws one posed character: a shadow, one `drawVertices` for the clay (two
/// while it holds something) and a few small paths. No layers and no blurs, so
/// a frame costs the same on every renderer.
class PetPainter extends CustomPainter {
  PetPainter({
    required this.assets,
    required this.deformer,
    required this.brain,
    required Listenable frame,
    required this.dark,
    this.held,
  }) : _mesh = Paint()
         ..shader = ui.ImageShader(
           assets.atlas,
           TileMode.clamp,
           TileMode.clamp,
           Matrix4.identity().storage,
           filterQuality: FilterQuality.medium,
         ),
       _back = Uint16List.sublistView(
         assets.rig.indices,
         0,
         assets.rig.armIndexStart,
       ),
       _front = Uint16List.sublistView(
         assets.rig.indices,
         assets.rig.armIndexStart,
       ),
       _blush = _softDot(_warmer(Color(assets.rig.cheekColor))),
       _shadow = _softDot(
         dark ? const Color(0xff0a0c10) : const Color(0xff4a4230),
       ),
       super(repaint: frame);

  /// The artwork is 1024 square; the view adds room for hops and ears.
  static const viewW = 1172.0, viewH = 1242.0, left = 74.0, top = 196.0;
  static const double aspect = viewW / viewH;

  /// Where the ground is, as a share of the view's height.
  static double groundShare(PetRig rig) => (rig.gy + top) / viewH;

  final PetAssets assets;
  final PetDeformer deformer;
  final PetBrain brain;
  final bool dark;

  /// Drawn between the body and the paws, about 236 art pixels across.
  final void Function(Canvas canvas, Rect box)? held;

  final Paint _mesh, _blush, _shadow;
  final Uint16List _back, _front;
  static final _fill = Paint()..isAntiAlias = true;
  static final _line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  static Color _warmer(Color c) =>
      Color.from(alpha: 1, red: c.r, green: c.g * .86, blue: c.b * .86);

  /// A round fade in [color]. Only its strength changes from frame to frame,
  /// through the paint's alpha, so the shader is made once.
  static Paint _softDot(Color color) => Paint()
    ..shader = ui.Gradient.radial(Offset.zero, 1, [
      color,
      color.withValues(alpha: 0),
    ]);

  void _dot(Canvas canvas, Offset c, double rx, double ry, Paint p, double a) {
    p.color = Color.fromRGBO(0, 0, 0, a.clamp(0, 1));
    canvas
      ..save()
      ..translate(c.dx, c.dy)
      ..scale(rx, ry)
      ..drawCircle(Offset.zero, 1, p)
      ..restore();
  }

  void _clay(Canvas canvas, Uint16List indices) {
    final v = ui.Vertices.raw(
      ui.VertexMode.triangles,
      deformer.pos,
      textureCoordinates: deformer.uv,
      indices: indices,
    );
    canvas.drawVertices(v, BlendMode.srcOver, _mesh);
    v.dispose();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final rig = assets.rig, f = deformer.face;
    canvas
      ..save()
      ..scale(size.width / viewW)
      ..translate(left, top);
    _dot(
      canvas,
      Offset(rig.gx, rig.gy - 4),
      f.shadowW,
      34,
      _shadow,
      f.shadowA * (dark ? .6 : .42),
    );
    final object = held;
    if (object != null && brain.holding) {
      _clay(canvas, _back);
      canvas
        ..save()
        ..translate(f.holdX, f.holdY)
        ..rotate(f.holdR);
      object(
        canvas,
        Rect.fromCenter(center: Offset.zero, width: 236, height: 236),
      );
      canvas.restore();
      _clay(canvas, _front);
    } else {
      _clay(canvas, rig.indices);
    }
    if (f.blush > .01) {
      for (var k = 0; k < 2; k++) {
        _dot(
          canvas,
          Offset(f.cheeks[2 * k], f.cheeks[2 * k + 1]),
          62,
          48,
          _blush,
          .42 * f.blush,
        );
      }
    }
    if (f.mouthAlpha > .01) _mouth(canvas, f);
    final ink = Color.lerp(Color(rig.ink), Colors.black, .08)!;
    final shine = Color.lerp(ink, const Color(0xffbf9980), .45)!;
    for (var k = 0; k < 2; k++) {
      final a = f.lashAlpha[k];
      if (a < .01) continue;
      final w = f.lashWidth[k];
      _taper(canvas, f.lash[k], w, 0, ink.withValues(alpha: a));
      _taper(
        canvas,
        f.lash[k],
        w * .32,
        -w * .19,
        shine.withValues(alpha: a * .55),
      );
    }
    _particles(canvas);
    canvas.restore();
  }

  void _mouth(Canvas canvas, PetFaceOut f) {
    final m = f.mouth, path = Path()..moveTo(m[0], m[1]);
    for (var i = 2; i < m.length; i += 2) {
      path.lineTo(m[i], m[i + 1]);
    }
    path.close();
    canvas
      ..save()
      ..clipPath(path)
      ..drawPath(
        path,
        _fill..color = const Color(0xff5c2b26).withValues(alpha: f.mouthAlpha),
      )
      ..drawOval(
        Rect.fromCenter(
          center: Offset(f.tongue[0], f.tongue[1]),
          width: 2 * f.tongue[2],
          height: 2 * f.tongue[3],
        ),
        _fill..color = const Color(0xffd47870).withValues(alpha: f.mouthAlpha),
      )
      ..restore();
  }

  /// A soft line, thin at the ends, like the thumb-pressed line of the art.
  void _taper(Canvas canvas, Float32List q, double w, double dy, Color color) {
    final n = q.length ~/ 2, path = Path();
    final back = <Offset>[];
    for (var i = 0; i < n; i++) {
      final a = math.max(0, i - 1), b = math.min(n - 1, i + 1);
      final dx = q[2 * b] - q[2 * a], ey = q[2 * b + 1] - q[2 * a + 1];
      final l = math.max(1e-3, math.sqrt(dx * dx + ey * ey));
      final t = math.sin(math.pi * i / (n - 1)).clamp(0.0, 1.0);
      final r = w * (.55 + .45 * math.pow(t, .6)) / 2;
      final x = q[2 * i], y = q[2 * i + 1] + dy;
      final p = Offset(x - ey / l * r, y + dx / l * r);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      back.add(Offset(x + ey / l * r, y - dx / l * r));
    }
    for (final p in back.reversed) {
      path.lineTo(p.dx, p.dy);
    }
    path.close();
    _fill.color = color;
    canvas.drawPath(path, _fill);
    final r = w * .275, e = 2 * (n - 1);
    canvas
      ..drawCircle(Offset(q[0], q[1] + dy), r, _fill)
      ..drawCircle(Offset(q[e], q[e + 1] + dy), r, _fill);
  }

  void _particles(Canvas canvas) {
    for (final m in brain.particles) {
      if (!m.alive) continue;
      final u = m.age / m.life;
      final a = math.min(1.0, u * 6) * (1 - math.max(0.0, (u - .6) / .4)) * .92;
      final path = Path();
      canvas
        ..save()
        ..translate(m.x, m.y);
      switch (m.kind) {
        case PetParticleKind.heart:
          final g = m.size * (.6 + .4 * math.min(1, u * 5)) / 17 * .62;
          path
            ..moveTo(0, 17 * g)
            ..cubicTo(-22 * g, 2 * g, -15 * g, -15 * g, 0, -5 * g)
            ..cubicTo(15 * g, -15 * g, 22 * g, 2 * g, 0, 17 * g);
          canvas.drawPath(
            path,
            _fill..color = const Color(0xffd98681).withValues(alpha: a),
          );
        case PetParticleKind.sparkle:
          for (var i = 0; i < 8; i++) {
            final r = m.size * (i.isEven ? .62 : .2), t = i * math.pi / 4;
            final p = Offset(math.cos(t) * r, math.sin(t) * r);
            i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
          }
          canvas.drawPath(
            path..close(),
            _fill..color = const Color(0xffecbd6d).withValues(alpha: a),
          );
        case PetParticleKind.zzz:
          final g = m.size * .275 * (.7 + .5 * u);
          path
            ..moveTo(-g, -g)
            ..lineTo(g, -g)
            ..lineTo(-g, g)
            ..lineTo(g, g);
          canvas.drawPath(
            path,
            _line
              ..strokeWidth = g * .44
              ..color =
                  (dark ? const Color(0xffc9c3d8) : const Color(0xff8d88a0))
                      .withValues(alpha: a),
          );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(PetPainter old) =>
      old.assets != assets ||
      old.deformer != deformer ||
      old.dark != dark ||
      old.held != held;
}
