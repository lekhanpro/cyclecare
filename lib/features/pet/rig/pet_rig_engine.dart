// CycleCare living companion: rig, deformer and behaviour. Pure Dart (no Flutter
// import) so the shipped maths can be unit tested and rendered offline.
//
// Space: original artwork pixels, 1024 x 1024, y down. Angles are radians.
// +yaw = face turns to screen right. +pitch = looks down. +roll = clockwise.
// With a zeroed PetPose every vertex sits exactly on the original artwork.
import 'dart:math' as math;
import 'dart:typed_data';

const double kPetSpace = 1024;
double _clamp(double v, double a, double b) => v < a ? a : (v > b ? b : v);
double _lerp(double a, double b, double t) => a + (b - a) * t;
double smooth01(double t) {
  t = _clamp(t, 0, 1);
  return t * t * (3 - 2 * t);
}

/// Eases in over [a] seconds, holds, eases out over the last [b] of [dur].
double envelope(double t, double dur, double a, double b) =>
    smooth01(t / a) * (1 - smooth01((t - (dur - b)) / b));

// ───────────────────────────── rig data ─────────────────────────────

class PetLayer {
  PetLayer(this.name, this.start, this.count, this.w, this.spine);
  final String name;
  final int start, count; // vertex range in the shared buffers
  final Map<String, Float32List> w;
  final Float32List? spine; // x,y pairs, px
  Float32List? su, lat, tan; // strand binding in the spine's local frame
}

class PetEye {
  PetEye(this.cx, this.cy, this.rx, this.ry, this.box, this.uv, this.start);
  final double cx, cy, rx, ry;
  final List<double> box, uv;
  final int start;
}

class PetRig {
  PetRig._();
  static const eyeCols = 10, mouthCols = 12;

  late final String id, species;
  late final double atlasW, atlasH;
  late final Float32List rest, uv; // canvas px, atlas px
  late final Uint16List indices;

  /// First index of the arms. Draw a held object between the two halves.
  late final int armIndexStart;
  late final Map<String, PetLayer> layers;
  late final List<PetEye> eyes;
  late final int mouthStart;
  late final List<double> mouthBox, mouthUv;
  late final Float32List mouthLine;
  late final double gx, gy, neckX, neckY, hx, hy, hrx, hry;
  late final double mzx, mzy, mzrx, mzry, noseX, noseY, knotX, knotY;
  late final double topX, topY, chestX, chestY, bellyX, bellyY;

  /// cheeks: x,y. arms: rootX,rootY,handX,handY,r. feet: x,y,rx,ry,heelX,heelY.
  late final List<List<double>> cheeks, arms, feet;
  late final int ink, cheekColor;
  int get vertexCount => rest.length >> 1;

  static int _hex(String s) =>
      0xff000000 | int.parse(s.substring(1), radix: 16);
  static List<double> _px(dynamic l) => [
    for (final v in l as List) (v as num).toDouble() * kPetSpace,
  ];
  static List<double> _nums(dynamic l) => [
    for (final v in l as List) (v as num).toDouble(),
  ];

  factory PetRig.fromJson(Map<String, dynamic> j) {
    final r = PetRig._();
    final lm = j['landmarks'] as Map<String, dynamic>;
    r.id = j['id'] as String;
    r.species = j['type'] as String;
    r.atlasW = (j['atlas']['w'] as num).toDouble();
    r.atlasH = (j['atlas']['h'] as num).toDouble();
    final pos = <double>[], uv = <double>[], idx = <int>[];
    r.layers = {};
    r.eyes = [];
    void quad(List<double> box, List<double> t, int cols) {
      final base = pos.length >> 1;
      for (var row = 0; row < 2; row++) {
        for (var c = 0; c <= cols; c++) {
          final f = c / cols;
          pos
            ..add(_lerp(box[0], box[2], f))
            ..add(row == 0 ? box[1] : box[3]);
          uv
            ..add(t[0] + t[2] * f)
            ..add(t[1] + t[3] * row);
        }
      }
      for (var c = 0; c < cols; c++) {
        final a = base + c, d = base + cols + 1 + c;
        idx.addAll([a, a + 1, d, a + 1, d + 1, d]);
      }
    }

    final face = j['face'] as Map<String, dynamic>;
    // One index buffer, back to front, so the whole pet is one drawVertices.
    for (final name in (j['order'] as List).cast<String>()) {
      if (name == 'armL') r.armIndexStart = idx.length;
      if (name == 'face') {
        for (var i = 0; i < 2; i++) {
          final f = face[i == 0 ? 'eyeL' : 'eyeR'], e = lm['eyes'][i];
          final c = _px(e['c']), q = _px(e['r']), b = _px(f['box']);
          final t = _nums(f['uv']);
          r.eyes.add(PetEye(c[0], c[1], q[0], q[1], b, t, pos.length >> 1));
          quad(b, t, eyeCols);
        }
        r.mouthStart = pos.length >> 1;
        r.mouthBox = _px(face['mouth']['box']);
        r.mouthUv = _nums(face['mouth']['uv']);
        quad(r.mouthBox, r.mouthUv, mouthCols);
        continue;
      }
      final l = (j['layers'] as Map)[name] as Map<String, dynamic>?;
      if (l == null) continue;
      final base = pos.length >> 1, v = _px(l['v']);
      pos.addAll(v);
      uv.addAll(_nums(l['uv']));
      for (final i in (l['i'] as List).cast<int>()) {
        idx.add(base + i);
      }
      r.layers[name] = PetLayer(
        name,
        base,
        v.length >> 1,
        {
          for (final e in (l['w'] as Map<String, dynamic>).entries)
            e.key: Float32List.fromList(_nums(e.value)),
        },
        l['spine'] == null ? null : Float32List.fromList(_px(l['spine'])),
      );
    }
    r.rest = Float32List.fromList(pos);
    r.uv = Float32List.fromList(uv);
    r.indices = Uint16List.fromList(idx);
    List<double> p(String k) => _px(lm[k]);
    r.gx = p('ground')[0];
    r.gy = p('ground')[1];
    r.neckX = p('neck')[0];
    r.neckY = p('neck')[1];
    final h = p('head'), m = p('muzzle');
    r.hx = h[0];
    r.hy = h[1];
    r.hrx = h[2];
    r.hry = h[3];
    r.mzx = m[0];
    r.mzy = m[1];
    r.mzrx = m[2];
    r.mzry = m[3];
    r.noseX = p('nose')[0];
    r.noseY = p('nose')[1];
    r.knotX = p('knot')[0];
    r.knotY = p('knot')[1];
    r.topX = p('headTop')[0];
    r.topY = p('headTop')[1];
    r.chestX = p('chest')[0];
    r.chestY = p('chest')[1];
    r.bellyX = p('belly')[0];
    r.bellyY = p('belly')[1];
    r.cheeks = [for (final c in lm['cheeks'] as List) _px(c)];
    r.arms = [
      for (final c in lm['arms'] as List)
        [
          ..._px(c['root']),
          ..._px(c['hand']),
          (c['r'] as num).toDouble() * kPetSpace,
        ],
    ];
    r.feet = [
      for (final c in lm['feet'] as List)
        [..._px(c['c']), ..._px(c['r']), ..._px(c['heel'])],
    ];
    r.mouthLine = Float32List.fromList([
      for (final q in lm['mouth']['line'] as List) ..._px(q),
    ]);
    r.ink = _hex(lm['ink'] as String);
    r.cheekColor = _hex(lm['cheekColor'] as String);
    for (final l in r.layers.values) {
      if (l.spine != null && l.w.containsKey('s')) r._bind(l);
    }
    return r;
  }

  /// Express each strand vertex in the frame of the spine at its parameter:
  /// the rest pose reconstructs exactly and bends never pinch.
  void _bind(PetLayer l) {
    final s = l.spine!, n = (s.length >> 1) - 1, w = l.w['s']!;
    l.su = Float32List(l.count);
    l.lat = Float32List(l.count);
    l.tan = Float32List(l.count);
    for (var i = 0; i < l.count; i++) {
      final u = _clamp(w[i], 0, 1), f = u * n;
      final k = math.min(f.floor(), n - 1), t = f - k;
      final cx = _lerp(s[2 * k], s[2 * k + 2], t);
      final cy = _lerp(s[2 * k + 1], s[2 * k + 3], t);
      final a = _restAngle(s, u, n);
      final dx = rest[2 * (l.start + i)] - cx;
      final dy = rest[2 * (l.start + i) + 1] - cy;
      l.su![i] = u;
      l.tan![i] = dx * math.cos(a) + dy * math.sin(a);
      l.lat![i] = -dx * math.sin(a) + dy * math.cos(a);
    }
  }

  static double _segAngle(Float32List s, int k) =>
      math.atan2(s[2 * k + 3] - s[2 * k + 1], s[2 * k + 2] - s[2 * k]);

  static double _restAngle(Float32List s, double u, int n) {
    final f = _clamp(u * n - .5, 0, n - 1.0);
    final k = math.min(f.floor(), n - 2), t = f - k;
    final a = _segAngle(s, k);
    var b = _segAngle(s, k + 1);
    while (b - a > math.pi) {
      b -= 2 * math.pi;
    }
    while (b - a < -math.pi) {
      b += 2 * math.pi;
    }
    return a + (b - a) * t;
  }
}

// ─────────────────────────────── pose ───────────────────────────────

class PetPose {
  double breath = 0, squash = 0, lean = 0, hop = 0;
  double yaw = 0, pitch = 0, roll = 0, headX = 0, headY = 0;
  final earA = Float64List(2), earB = Float64List(2); // base, tip bend
  final tail = Float64List(3);
  double knot = 0, knotY = 0;

  /// 0..1 raises the paw; [armA] swings it about the shoulder, + = outward.
  final armLift = Float64List(2), armA = Float64List(2);
  final foot = Float64List(2);
  final open = Float64List.fromList([1, 1]);
  double happy = 0, gazeX = 0, gazeY = 0;
  double smile = 0, mouthOpen = 0, nose = 0, blush = 0, puff = 0;
  double dentX = 0, dentY = 0, dent = 0, dentDx = 0, dentDy = 0;
}

/// Vector details drawn over the mesh, in the same 1024 space.
class PetFaceOut {
  static const lashN = 13, mouthN = 9;
  final lash = [Float32List(lashN * 2), Float32List(lashN * 2)];
  final lashAlpha = Float64List(2), lashWidth = Float64List(2);
  final mouth = Float32List(mouthN * 4); // closed outline
  final tongue = Float32List(4); // centre x,y, rx, ry
  double mouthAlpha = 0;
  final cheeks = Float32List(4);
  double blush = 0;
  double shadowW = 0, shadowA = 0;
  double tipX = 0, tipY = 0; // top of the head, particle origin
  /// Where a held object sits (centre), its size and tilt.
  double holdX = 0, holdY = 0, holdS = 1, holdR = 0;
}

class PetDeformer {
  PetDeformer(this.rig)
    : pos = Float32List.fromList(rig.rest),
      uv = Float32List.fromList(rig.uv);
  final PetRig rig;
  final Float32List pos, uv; // reused every frame
  final face = PetFaceOut();
  late PetPose _p;
  double _cy = 1, _sy = 0, _cp = 1, _sp = 0, _cr = 1, _sr = 0;
  double _ox = 0, _oy = 0;

  /// Implied depth of the flat artwork: a skull dome plus a muzzle bump.
  double _z(double x, double y) {
    final a = (x - rig.hx) / rig.hrx, b = (y - rig.hy) / rig.hry;
    final m = (x - rig.mzx) / rig.mzrx, n = (y - rig.mzy) / rig.mzry;
    return _clamp(1 - a * a - b * b, 0, 1) * .86 +
        .2 * math.exp(-m * m - n * n);
  }

  /// Whole pet: squash/stretch about the ground contact, curved lean, hop.
  void _global(double x, double y) {
    final h = rig.gy - y, sq = _p.squash, u = h > 0 ? h / 700 : 0.0;
    _ox = rig.gx + (x - rig.gx) * (1 - sq * .62) + _p.lean * u * u;
    _oy = rig.gy - h * (1 + sq) - _p.hop;
  }

  static const breathRise = 9.5;

  void _headRigid(double x, double y) {
    final dx = x - rig.neckX, dy = y - rig.neckY;
    _global(
      rig.neckX + dx * _cr - dy * _sr + _p.headX,
      rig.neckY + dx * _sr + dy * _cr + _p.headY - _p.breath * breathRise,
    );
  }

  /// Turn of the skull in depth: x' = c + dx cos(yaw) + z R sin(yaw).
  void _head(double x, double y, double z) {
    final p = _p;
    if (p.dent != 0 || p.dentDx != 0 || p.dentDy != 0) {
      final a = (x - p.dentX) / 88, b = (y - p.dentY) / 78;
      final g = math.exp(-a * a - b * b);
      x += g * (p.dentDx - a * 4 * p.dent);
      y += g * (p.dentDy + 8 * p.dent);
    }
    final rz = rig.hrx * .60;
    _headRigid(
      rig.hx + (x - rig.hx) * _cy + z * rz * _sy,
      rig.hy + (y - rig.hy) * _cp + z * rz * _sp,
    );
  }

  /// Chest and shoulders follow the head a little; the seat stays planted.
  void _torso(double x, double y, double rise, double belly) {
    final p = _p, br = p.breath;
    _global(
      x +
          (x - rig.gx) * .042 * br * belly +
          (p.headX * .3 + p.roll * 26) * rise,
      y - breathRise * br * rise + p.headY * .22 * rise,
    );
  }

  double _riseAt(double y) =>
      smooth01((rig.gy - y - 70) / (rig.gy - rig.neckY - 90));

  void apply(PetPose p) {
    _p = p;
    _cy = math.cos(p.yaw);
    _sy = math.sin(p.yaw);
    _cp = math.cos(p.pitch);
    _sp = math.sin(p.pitch);
    _cr = math.cos(p.roll);
    _sr = math.sin(p.roll);
    final r = rig, rest = r.rest;
    final body = r.layers['body']!;
    final rise = body.w['rise']!, belly = body.w['belly']!;
    final fl = body.w['footL']!, fr = body.w['footR']!;
    final c0 = math.cos(p.foot[0]) - 1, s0 = math.sin(p.foot[0]);
    final c1 = math.cos(p.foot[1]) - 1, s1 = math.sin(p.foot[1]);
    for (var i = 0; i < body.count; i++) {
      final v = 2 * (body.start + i);
      var x = rest[v], y = rest[v + 1];
      if (fl[i] > 0) {
        final dx = x - r.feet[0][4], dy = y - r.feet[0][5];
        x += fl[i] * (dx * c0 - dy * s0);
        y += fl[i] * (dx * s0 + dy * c0);
      }
      if (fr[i] > 0) {
        final dx = x - r.feet[1][4], dy = y - r.feet[1][5];
        x += fr[i] * (dx * c1 - dy * s1);
        y += fr[i] * (dx * s1 + dy * c1);
      }
      _torso(x, y, rise[i], belly[i]);
      pos[v] = _ox;
      pos[v + 1] = _oy;
    }
    _arm(r.layers['armL']!, 0);
    _arm(r.layers['armR']!, 1);
    final head = r.layers['head']!;
    final hz = head.w['z']!, hn = head.w['nose']!, hj = head.w['jaw']!;
    final hl = head.w['cheekL']!, hr = head.w['cheekR']!;
    final puff = p.puff + math.max(0, p.smile) * .4;
    for (var i = 0; i < head.count; i++) {
      final v = 2 * (head.start + i);
      var x = rest[v], y = rest[v + 1];
      y += -p.nose * 4.5 * hn[i] + p.mouthOpen * 8 * hj[i];
      x += p.nose * (x - r.noseX) * .08 * hn[i];
      y -= puff * 5 * (hl[i] + hr[i]);
      _head(x, y, hz[i]);
      pos[v] = _ox;
      pos[v + 1] = _oy;
    }
    _ear(r.layers['earL']!, 0);
    _ear(r.layers['earR']!, 1);
    final tail = r.layers['tail'];
    if (tail != null) _tail(tail);
    final knot = r.layers['knot']!, kw = knot.w['s']!;
    final hangX = p.headX * .35 + p.roll * 28;
    final hangY = -breathRise * p.breath + p.headY * .35;
    for (var i = 0; i < knot.count; i++) {
      final v = 2 * (knot.start + i), w = kw[i];
      final a = p.knot * (.2 + .8 * w), c = math.cos(a), s = math.sin(a);
      final dx = rest[v] - r.knotX, dy = rest[v + 1] - r.knotY;
      _global(
        r.knotX + dx * c - dy * s + hangX,
        r.knotY + dx * s + dy * c + hangY + p.knotY * w,
      );
      pos[v] = _ox;
      pos[v + 1] = _oy;
    }
    _face();
    final up = _clamp(p.hop / 110, 0, 1);
    face.shadowW = (r.feet[1][0] - r.feet[0][0]) * .5 + r.feet[0][2] + 26;
    face.shadowW *= (1 - .28 * up) * (1 - p.squash * .5);
    face.shadowA = 1 - .62 * up;
    final l = (p.armLift[0] + p.armLift[1]) / 2;
    final h0 = r.arms[0], h1 = r.arms[1];
    final hx = (h0[2] + h1[2]) / 2, hy = (h0[3] + h1[3]) / 2;
    final reach = (h0[3] + h1[3] - h0[1] - h1[1]) / 2;
    _torso(
      hx,
      hy - reach * (reach < 90 ? .10 : .66) - reach * .34 * l,
      _riseAt(hy - reach * .5),
      .6,
    );
    face
      ..holdX = _ox
      ..holdY = _oy
      ..holdR = p.roll * .35;
  }

  /// A limb foreshortens toward the viewer as it lifts (the forearm shortens,
  /// the paw keeps its size and grows a touch), then swings at the shoulder.
  void _arm(PetLayer l, int side) {
    final r = rig, s = l.spine!, lift = _p.armLift[side];
    final sg = side == 0 ? 1.0 : -1.0, ang = _p.armA[side] * sg;
    final ax = s[2] - s[0], ay = s[3] - s[1];
    final len = math.sqrt(ax * ax + ay * ay), ux = ax / len, uy = ay / len;
    final up = lift * math.min(len * .52, 118), free = l.w['m']!;
    for (var i = 0; i < l.count; i++) {
      final v = 2 * (l.start + i), x = r.rest[v], y = r.rest[v + 1];
      final dx = x - s[0], dy = y - s[1];
      final a = dx * ux + dy * uy, b = -dx * uy + dy * ux, t = a / len;
      final q = smooth01((t + .12) / .92);
      final g = 1 + .07 * lift * q;
      final aa = a - up * q + (g - 1) * (a - len), bb = b * g;
      final th = ang * smooth01((t + .10) / .55);
      final c = math.cos(th), n = math.sin(th);
      final lx = aa * ux - bb * uy, ly = aa * uy + bb * ux;
      _torso(
        x + (s[0] + lx * c - ly * n - x) * free[i],
        y + (s[1] + lx * n + ly * c - y) * free[i],
        _riseAt(y),
        .55,
      );
      pos[v] = _ox;
      pos[v + 1] = _oy;
    }
  }

  final _sx = Float64List(17), _syy = Float64List(17), _sa = Float64List(17);
  void _curve(Float32List s, int n, double Function(double) bend) {
    _sx[0] = s[0];
    _syy[0] = s[1];
    _sa[0] = bend(0);
    for (var k = 0; k < n; k++) {
      final a = bend((k + .5) / n), c = math.cos(a), q = math.sin(a);
      final dx = s[2 * k + 2] - s[2 * k], dy = s[2 * k + 3] - s[2 * k + 1];
      _sx[k + 1] = _sx[k] + dx * c - dy * q;
      _syy[k + 1] = _syy[k] + dx * q + dy * c;
      _sa[k + 1] = bend((k + 1) / n);
    }
  }

  void _strand(PetLayer l, int i, int n, double latScale) {
    final u = l.su![i], f = u * n, k = math.min(f.floor(), n - 1), t = f - k;
    final a = PetRig._restAngle(l.spine!, u, n) + _lerp(_sa[k], _sa[k + 1], t);
    final c = math.cos(a), s = math.sin(a);
    final la = l.lat![i] * latScale, ta = l.tan![i];
    _ox = _lerp(_sx[k], _sx[k + 1], t) + ta * c - la * s;
    _oy = _lerp(_syy[k], _syy[k + 1], t) + ta * s + la * c;
  }

  void _ear(PetLayer l, int side) {
    final a = _p.earA[side], b = _p.earB[side], sg = side == 0 ? -1.0 : 1.0;
    final n = (l.spine!.length >> 1) - 1;
    _curve(l.spine!, n, (u) => a * smooth01(u * 1.7) + b * u * u);
    // The ear the face turns toward foreshortens; both sit behind the skull
    // centre so they counter-shift.
    final width = 1 - _clamp(sg * _sy, -.35, .35) * .42;
    final ox = -.10 * rig.hrx * _sy, oy = -.10 * rig.hry * _sp;
    for (var i = 0; i < l.count; i++) {
      _strand(l, i, n, _lerp(1, width, smooth01(l.su![i] * 1.1)));
      final v = 2 * (l.start + i), q = smooth01(l.su![i] * 2.5);
      _headRigid(
        rig.hx + (_ox - rig.hx) * _cy + ox * q,
        rig.hy + (_oy - rig.hy) * _cp + oy * q,
      );
      pos[v] = _ox;
      pos[v + 1] = _oy;
    }
  }

  void _tail(PetLayer l) {
    final t = _p.tail, n = (l.spine!.length >> 1) - 1;
    _curve(
      l.spine!,
      n,
      (u) =>
          t[0] * smooth01(u / .40) +
          t[1] * smooth01((u - .28) / .42) +
          t[2] * smooth01((u - .60) / .40),
    );
    for (var i = 0; i < l.count; i++) {
      _strand(l, i, n, 1);
      final v = 2 * (l.start + i);
      _global(_ox, _oy);
      pos[v] = _ox;
      pos[v + 1] = _oy;
    }
  }

  // Affine frame of the head surface at a face feature.
  double _fx = 0, _fy = 0, _ax = 1, _ay = 0, _bx = 0, _by = 1;
  void _frame(double x, double y) {
    const e = 6.0;
    _head(x + e, y, _z(x + e, y));
    final x1 = _ox, y1 = _oy;
    _head(x - e, y, _z(x - e, y));
    _ax = (x1 - _ox) / (2 * e);
    _ay = (y1 - _oy) / (2 * e);
    _head(x, y + e, _z(x, y + e));
    final x2 = _ox, y2 = _oy;
    _head(x, y - e, _z(x, y - e));
    _bx = (x2 - _ox) / (2 * e);
    _by = (y2 - _oy) / (2 * e);
    _head(x, y, _z(x, y));
    _fx = _ox;
    _fy = _oy;
  }

  double _lineY(double f) {
    final j = math.min(f.floor(), 7), m = rig.mouthLine;
    return _lerp(m[2 * j + 1], m[2 * j + 3], f - j);
  }

  void _face() {
    final p = _p, f = face, r = rig;
    for (var k = 0; k < 2; k++) {
      final e = r.eyes[k], o = _clamp(p.open[k], 0, 1.12), h = p.happy;
      final ox = p.gazeX * 7, oy = p.gazeY * 5.5;
      _frame(e.cx + ox, e.cy + oy);
      final o1 = math.min(o, 1.0), big = 1 + math.max(0, o - 1) * .8;
      // Lid line: height yc at the corners, bowed by `bow` at the centre.
      // Shut and calm sags (∪); shut and happy arches (∩).
      final yc = _lerp(_lerp(e.ry * .10, e.ry * .26, h), -e.ry * 1.10, o1);
      final bowShut = _lerp(e.ry * .24, -e.ry * .50, h);
      // Half-shut lids keep the eye's own curve: a flat line reads as annoyed.
      final bow = _lerp(bowShut, -e.ry * .35, smooth01(o1 / .22));
      final q = _clamp(yc / e.ry, -1, 1);
      final chord = e.rx * math.sqrt(math.max(0, 1 - q * q));
      final extra = e.rx * _lerp(.40, .66, h) * (1 - smooth01(o1 / .16));
      final wl = math.max(chord + extra + 1, 3.0);
      for (var c = 0; c <= PetRig.eyeCols; c++) {
        final x = _lerp(e.box[0], e.box[2], c / PetRig.eyeCols) - e.cx;
        final t = e.box[1] - e.cy, b = e.box[3] - e.cy;
        final u = _clamp(x / wl, -1, 1);
        final top = o1 > .985
            ? t
            : (o1 < .04 ? b : _clamp(yc + bow * (1 - u * u), t, b));
        for (var row = 0; row < 2; row++) {
          final y = row == 0 ? top : b;
          final i = e.start + row * (PetRig.eyeCols + 1) + c;
          final dx = x * big, dy = y * big;
          pos[2 * i] = _fx + dx * _ax + dy * _bx;
          pos[2 * i + 1] = _fy + dx * _ay + dy * _by;
          uv[2 * i + 1] = e.uv[1] + (y - t) / (b - t) * e.uv[3];
        }
      }
      for (var i = 0; i < PetFaceOut.lashN; i++) {
        final u = i / (PetFaceOut.lashN - 1) * 2 - 1;
        final dx = u * wl, dy = yc + bow * (1 - u * u);
        f.lash[k][2 * i] = _fx + dx * _ax + dy * _bx;
        f.lash[k][2 * i + 1] = _fy + dx * _ay + dy * _by;
      }
      f.lashAlpha[k] = 1 - smooth01((o1 - .82) / .14);
      f.lashWidth[k] = _lerp(e.ry * .24, e.ry * .15, smooth01(o1 * 1.5));
    }
    // Mouth: the original clay line with its corners raised or lowered.
    final b = r.mouthBox, cx = (b[0] + b[2]) / 2, cy = (b[1] + b[3]) / 2;
    _frame(cx, cy);
    final half = (b[2] - b[0]) / 2;
    final narrow = 1 - .14 * _clamp(p.mouthOpen, 0, 1);
    double wx(double d) => d * (1 + .07 * p.smile) * narrow;
    double wy(double d) => -p.smile * 5.5 * ((d / half) * (d / half) - .3);
    for (var c = 0; c <= PetRig.mouthCols; c++) {
      final x = _lerp(b[0], b[2], c / PetRig.mouthCols) - cx;
      for (var row = 0; row < 2; row++) {
        final y = (row == 0 ? b[1] : b[3]) - cy + wy(x), dx = wx(x);
        final i = r.mouthStart + row * (PetRig.mouthCols + 1) + c;
        pos[2 * i] = _fx + dx * _ax + y * _bx;
        pos[2 * i + 1] = _fy + dx * _ay + y * _by;
      }
    }
    final mo = _clamp(p.mouthOpen, 0, 1.2), n = PetFaceOut.mouthN;
    f.mouthAlpha = smooth01(mo / .10);
    // Cat and bunny open below the cusp; bear and fox open the whole smile.
    final cusp = r.species == 'cat' || r.species == 'bunny';
    final span = cusp
        ? _lerp(.40, .56, smooth01(mo * 1.4))
        : _lerp(.60, .74, smooth01(mo * 1.4));
    final depth = 5 + mo * half * (cusp ? .72 : .66);
    final m0 = r.mouthLine;
    // Lower lip: half an ellipse hung from the corners of the opening.
    final yEnd = _lineY((1 - span) * 4) - cy + wy(half * span);
    final drop = math.max(0, m0[9] - cy + wy(0) - yEnd) + depth * mo;
    for (var i = 0; i < n; i++) {
      final u = i / (n - 1) * 2 - 1;
      // The opening hangs from the original mouth line.
      final fx = ((u * span + 1) / 2) * 8, j = math.min(fx.floor(), 7);
      final lx = _lerp(m0[2 * j], m0[2 * j + 2], fx - j) - cx;
      final ly = _lerp(m0[2 * j + 1], m0[2 * j + 3], fx - j) - cy + wy(lx);
      final x = wx(lx);
      f.mouth[2 * i] = _fx + x * _ax + ly * _bx;
      f.mouth[2 * i + 1] = _fy + x * _ay + ly * _by;
      final o = 2 * (2 * n - 1 - i);
      final yy = math.max(ly, yEnd + drop * math.pow(1 - u * u, .56));
      f.mouth[o] = _fx + x * .96 * _ax + yy * _bx;
      f.mouth[o + 1] = _fy + x * .96 * _ay + yy * _by;
    }
    final ty = yEnd + drop - depth * mo * .16;
    f.tongue[0] = _fx + ty * _bx;
    f.tongue[1] = _fy + ty * _by;
    f.tongue[2] = half * span * .60;
    f.tongue[3] = depth * mo * .34;
    for (var k = 0; k < 2; k++) {
      final x = r.cheeks[k][0], y = r.cheeks[k][1];
      _head(x, y - p.puff * 4, _z(x, y));
      f.cheeks[2 * k] = _ox;
      f.cheeks[2 * k + 1] = _oy;
    }
    f.blush = p.blush;
    _head(r.topX, r.topY, 0);
    f.tipX = _ox;
    f.tipY = _oy;
  }
}

// ───────────────────────────── springs ──────────────────────────────

/// Damped oscillator, semi-implicit Euler. [w] natural frequency (rad/s),
/// [z] damping ratio: 1 = no overshoot, .3 = floppy.
class PetSpring {
  PetSpring(this.w, this.z);
  double w, z, x = 0, v = 0;
  void step(double target, double dt) {
    v += (w * w * (target - x) - 2 * z * w * v) * dt;
    x += v * dt;
  }
}

// ──────────────────────────── behaviour ─────────────────────────────

enum PetGesture {
  earTwitch,
  tailFlick,
  lookAround,
  headTilt,
  sigh,
  weightShift,
  yawn,
  shake,
  nuzzle,
  toeWiggle,
  knead,
  sniff,
  stretch,
  wave,
  nod,
  hop,
  giggle,
  perk,
}

enum PetRegion { head, cheek, nose, chin, ear, belly, paw, foot, tail, none }

enum PetMood { calm, happy, sleepy, asleep, tender }

enum PetParticleKind { heart, sparkle, zzz }

class PetParticle {
  bool alive = false;
  PetParticleKind kind = PetParticleKind.heart;
  double x = 0, y = 0, vx = 0, vy = 0, age = 0, life = 1, size = 1, phase = 0;
}

class _Playing {
  _Playing(this.g, this.dur, this.side, this.amp);
  final PetGesture g;
  final double dur, side, amp;
  double t = 0, fade = 1;
  bool fired = false, cancelled = false;
}

class PetTraits {
  const PetTraits({
    required this.earW,
    required this.earZ,
    required this.earGain,
    required this.tailW,
    required this.tailIdle,
    required this.tailHz,
    required this.hop,
    required this.bag,
  });
  final double earW, earZ, earGain, tailW, tailIdle, tailHz, hop;
  final Map<PetGesture, double> bag;

  static PetTraits of(String species) => switch (species) {
    'bunny' => const PetTraits(
      earW: 10,
      earZ: .30,
      earGain: 1.3,
      tailW: 20,
      tailIdle: .02,
      tailHz: .5,
      hop: 86,
      bag: {
        PetGesture.sniff: 5,
        PetGesture.earTwitch: 4,
        PetGesture.lookAround: 3,
        PetGesture.headTilt: 2,
        PetGesture.toeWiggle: 2,
        PetGesture.tailFlick: 1.5,
        PetGesture.sigh: 1,
        PetGesture.weightShift: 2,
        PetGesture.shake: .6,
        PetGesture.yawn: .5,
        PetGesture.nuzzle: 1,
        PetGesture.perk: 1.2,
        PetGesture.wave: .4,
      },
    ),
    'cat' => const PetTraits(
      earW: 19,
      earZ: .42,
      earGain: .7,
      tailW: 5.2,
      tailIdle: .15,
      tailHz: .19,
      hop: 70,
      bag: {
        PetGesture.earTwitch: 4,
        PetGesture.tailFlick: 3,
        PetGesture.knead: 2,
        PetGesture.lookAround: 3,
        PetGesture.headTilt: 2,
        PetGesture.sigh: 1,
        PetGesture.weightShift: 2,
        PetGesture.yawn: 1,
        PetGesture.nuzzle: 1.6,
        PetGesture.shake: .5,
        PetGesture.stretch: .7,
        PetGesture.sniff: 1,
      },
    ),
    'bear' => const PetTraits(
      earW: 23,
      earZ: .5,
      earGain: .45,
      tailW: 10,
      tailIdle: 0,
      tailHz: .2,
      hop: 50,
      bag: {
        PetGesture.sigh: 2.4,
        PetGesture.weightShift: 3,
        PetGesture.toeWiggle: 3,
        PetGesture.lookAround: 3,
        PetGesture.headTilt: 3,
        PetGesture.yawn: 1.2,
        PetGesture.earTwitch: 2,
        PetGesture.nuzzle: 1.4,
        PetGesture.nod: 1,
        PetGesture.stretch: 1,
        PetGesture.sniff: 1.2,
        PetGesture.wave: .4,
      },
    ),
    _ => const PetTraits(
      earW: 17,
      earZ: .36,
      earGain: .8,
      tailW: 5.8,
      tailIdle: .075,
      tailHz: .27,
      hop: 78,
      bag: {
        PetGesture.earTwitch: 4,
        PetGesture.tailFlick: 3.2,
        PetGesture.perk: 2,
        PetGesture.headTilt: 3,
        PetGesture.lookAround: 4,
        PetGesture.sniff: 2,
        PetGesture.sigh: 1,
        PetGesture.weightShift: 2,
        PetGesture.shake: .8,
        PetGesture.yawn: .8,
        PetGesture.toeWiggle: 1,
        PetGesture.nuzzle: 1,
      },
    ),
  };
}

class PetBrain {
  PetBrain(this.rig, {int? seed})
    : traits = PetTraits.of(rig.species),
      _r = math.Random(seed) {
    for (var i = 0; i < 2; i++) {
      _ear[i]
        ..w = traits.earW
        ..z = traits.earZ;
      _earTip[i]
        ..w = traits.earW * .82
        ..z = traits.earZ * .8;
    }
    for (var i = 0; i < 3; i++) {
      _tail[i]
        ..w = traits.tailW * (1.5 - .28 * i)
        ..z = .55 - .08 * i;
    }
    _nextBlink = 1 + _exp(2.5);
  }
  final PetRig rig;
  final PetTraits traits;
  final math.Random _r;
  final pose = PetPose();
  final particles = List.generate(14, (_) => PetParticle());
  PetMood mood = PetMood.calm;

  /// Reduced motion: no autonomous movement, hops, particles or overshoot.
  bool reduced = false;

  /// Off while a breathing exercise or authored sequence owns the pet.
  bool idleGestures = true;

  /// External breathing guide, 0 = empty, 1 = full. Null = natural breath.
  double? breatheLevel;

  /// True while the app shows an object in the paws.
  bool holding = false;

  void Function(PetGesture g)? onGesture;
  void Function()? onLand;

  double time = 0;
  final _yaw = PetSpring(8.5, .74), _pitch = PetSpring(8.5, .70);
  final _roll = PetSpring(7.2, .66), _hxs = PetSpring(9, .8);
  final _hys = PetSpring(11, .55), _lean = PetSpring(4.2, .85);
  final _squash = PetSpring(19, .34), _gx = PetSpring(46, 1);
  final _gy = PetSpring(46, 1), _knot = PetSpring(12.5, .24);
  final _knotY = PetSpring(15, .28), _dent = PetSpring(20, .62);
  final _dx = PetSpring(16, .7), _dy = PetSpring(16, .7);
  final _lift = [PetSpring(14, .62), PetSpring(14, .62)];
  final _armA = [PetSpring(15, .5), PetSpring(15, .5)];
  final _foot = [PetSpring(15, .42), PetSpring(15, .42)];
  final _ear = [PetSpring(15, .35), PetSpring(15, .35)];
  final _earTip = [PetSpring(12, .3), PetSpring(12, .3)];
  final _tail = [PetSpring(6, .5), PetSpring(5, .45), PetSpring(4, .4)];
  final _mouth = PetSpring(17, .8), _smile = PetSpring(9, .9);
  final _nose = PetSpring(30, .55), _guide = PetSpring(7, 1);

  double _breathPhase = 0, _breathRate = .24, _breathAmp = 1, _guided = 0;
  double _nextBlink = 2, _blinkT = 9, _blinkLen = 1;
  int _blinkQueue = 0;
  double _nextGaze = .8, _gazeTX = 0, _gazeTY = 0, _headTX = 0, _headTY = 0;
  double _nextGesture = 2.2, _leanT = 0, _happy = 0, _open = 1, _blush = 0;
  double _tailPhase = 0, _tailBoost = 0, _delight = 0;
  final _playing = <_Playing>[];
  PetGesture? _last;
  double _hopY = 0, _hopV = 0, _crouch = 0, _hopPower = 1;
  bool _air = false;
  int _hopQueue = 0;

  bool touching = false;
  PetRegion region = PetRegion.none;
  double _tx = 0, _ty = 0, _pathLen = 0, _touchAge = 0, _stroke = 0;
  double _sinceTouch = 99, _afterglow = 0, _heartClock = 0, _zClock = 0;
  int _side = 1, _taps = 0;

  double _exp(double mean) => -mean * math.log(1 - _r.nextDouble() * .98);
  double _rand(double a, double b) => a + (b - a) * _r.nextDouble();

  // Incommensurate sines: smooth drift that never visibly repeats.
  double _drift(double seed, double f) =>
      (math.sin(time * f + seed) +
          math.sin(time * f * 1.618 + seed * 2.3) * .6 +
          math.sin(time * f * .577 + seed * 4.1) * .8) /
      2.4;

  // ── public controls ──

  static const _dur = {
    PetGesture.earTwitch: .5,
    PetGesture.tailFlick: 1.0,
    PetGesture.lookAround: 3.0,
    PetGesture.headTilt: 2.2,
    PetGesture.sigh: 3.2,
    PetGesture.weightShift: .1,
    PetGesture.yawn: 3.2,
    PetGesture.shake: .95,
    PetGesture.nuzzle: 2.2,
    PetGesture.toeWiggle: 1.5,
    PetGesture.knead: 3.4,
    PetGesture.sniff: 1.3,
    PetGesture.stretch: 2.8,
    PetGesture.wave: 1.9,
    PetGesture.nod: .9,
    PetGesture.giggle: 1.2,
    PetGesture.perk: 1.6,
  };

  void play(PetGesture g, {double side = 0, double amp = 1}) {
    if (reduced && g != PetGesture.nod) return;
    if (_playing.any((p) => p.g == g && !p.cancelled && p.t < p.dur * .5)) {
      return;
    }
    if (g == PetGesture.hop) {
      _hopQueue = math.min(_hopQueue + 1, 3);
      _hopPower = amp;
      onGesture?.call(g);
      return;
    }
    final s = side != 0 ? side : (_r.nextBool() ? 1.0 : -1.0);
    _playing.add(_Playing(g, _dur[g]!, s, amp));
    onGesture?.call(g);
  }

  /// Winds every running gesture down over ~200 ms; springs carry the rest.
  void calmDown() {
    for (final g in _playing) {
      g.cancelled = true;
    }
    _hopQueue = 0;
  }

  /// The person saved a log: ears up, a breath, one hop, a warm smile.
  void delight() {
    if (mood == PetMood.asleep) mood = PetMood.calm;
    calmDown();
    _delight = 2.4;
    if (reduced) return;
    play(PetGesture.perk, amp: .9);
    play(PetGesture.hop);
    burst(PetParticleKind.sparkle, 6);
  }

  void blink([int n = 1]) {
    if (_blinkT > .3) {
      _blinkT = 0;
      _blinkLen = _rand(.9, 1.15);
      _blinkQueue = n - 1;
    }
  }

  /// Rest-pose hit regions; pose offsets are small next to a fingertip.
  PetRegion hit(double x, double y) {
    bool el(double cx, double cy, double rx, double ry) {
      final a = (x - cx) / rx, b = (y - cy) / ry;
      return a * a + b * b < 1;
    }

    final r = rig;
    if (el(r.noseX, r.noseY, 36, 28)) return PetRegion.nose;
    for (final n in const ['earL', 'earR']) {
      final s = r.layers[n]!.spine!, e = s.length;
      final vx = s[e - 2] - s[0], vy = s[e - 1] - s[1], q = vx * vx + vy * vy;
      final u = ((x - s[0]) * vx + (y - s[1]) * vy) / q;
      final d = ((x - s[0]) * vy - (y - s[1]) * vx).abs() / math.sqrt(q);
      if (u > .15 && u < 1.25 && d < 92) return PetRegion.ear;
    }
    if (el(r.hx, r.hy, r.hrx, r.hry)) {
      if (y > r.mzy + r.mzry * .55 && (x - r.hx).abs() < r.hrx * .5) {
        return PetRegion.chin;
      }
      for (final c in r.cheeks) {
        if (el(c[0], c[1], 66, 58)) return PetRegion.cheek;
      }
      return PetRegion.head;
    }
    for (final a in r.arms) {
      if (el(a[2], a[3], a[4] * 1.25, a[4] * 1.25)) return PetRegion.paw;
    }
    for (final p in r.feet) {
      if (el(p[0], p[1], p[2] * 1.05, p[3] * 1.05)) return PetRegion.foot;
    }
    final t = r.layers['tail'];
    if (t != null) {
      final s = t.spine!;
      for (var i = 2; i < s.length; i += 2) {
        if (el(s[i], s[i + 1], 74, 74)) return PetRegion.tail;
      }
    }
    if (y > r.neckY && y < r.gy && (x - r.gx).abs() < 300) {
      return PetRegion.belly;
    }
    return PetRegion.none;
  }

  void pointerDown(double x, double y) {
    touching = true;
    _tx = x;
    _ty = y;
    _pathLen = 0;
    _touchAge = 0;
    _stroke = 0;
    _taps = _sinceTouch < .45 ? _taps + 1 : 1;
    _sinceTouch = 0;
    region = hit(x, y);
    _side = x < rig.hx ? -1 : 1;
    if (region == PetRegion.none) return;
    calmDown();
    pose
      ..dentX = x
      ..dentY = y;
    if (mood == PetMood.asleep) {
      mood = PetMood.calm;
      play(PetGesture.perk);
      blink(2);
    }
    if (reduced) return;
    switch (region) {
      case PetRegion.nose:
        blink();
        _pitch.v -= 1.5;
        _nose.v += 22;
        _squash.v -= .4;
      case PetRegion.ear:
        _ear[_side < 0 ? 0 : 1].v += _side * 5.0;
        _roll.v -= _side * .6;
        play(PetGesture.earTwitch, side: _side.toDouble());
      case PetRegion.paw:
        _lift[x < rig.gx ? 0 : 1].v += 4.5; // meets the finger with its paw
        _pitch.v += .4;
      case PetRegion.foot:
        play(PetGesture.toeWiggle, side: x < rig.gx ? -1 : 1);
      case PetRegion.belly:
        _squash.v -= .8;
        play(PetGesture.giggle);
      case PetRegion.tail:
        _tail[0].v += 1.4;
        _tail[2].v += 3;
        play(PetGesture.tailFlick, side: 1);
      case PetRegion.head || PetRegion.cheek || PetRegion.chin:
        _hys.v += 60; // sinks a little under the hand, then pushes back
        _squash.v -= .3;
      case PetRegion.none:
        break;
    }
  }

  void pointerMove(double x, double y) {
    if (!touching) return;
    final dx = x - _tx, dy = y - _ty;
    _pathLen += math.sqrt(dx * dx + dy * dy);
    _tx = x;
    _ty = y;
    _sinceTouch = 0;
    if (_pathLen > 36) {
      final now = hit(x, y);
      if (now != PetRegion.none) region = now;
    }
  }

  void pointerUp() {
    if (!touching) return;
    touching = false;
    _sinceTouch = 0;
    if (_stroke > .5) {
      _afterglow = 1.6;
      if (_r.nextDouble() < .4) play(PetGesture.shake, amp: .5);
    } else if (_touchAge < .3 && region != PetRegion.none) {
      _afterglow = .8;
      if (_taps >= 3) {
        play(PetGesture.hop);
      } else if (region == PetRegion.head) {
        play(PetGesture.nod);
      }
    }
    region = PetRegion.none;
  }

  void _emit(PetParticleKind k, double x, double y) {
    if (reduced) return;
    for (final p in particles) {
      if (p.alive) continue;
      p
        ..alive = true
        ..kind = k
        ..x = x
        ..y = y
        ..age = 0
        ..phase = _rand(0, 6.28)
        ..vx = _rand(-26, 26)
        ..vy = k == PetParticleKind.zzz ? -46 : _rand(-120, -84)
        ..life = k == PetParticleKind.zzz ? 2.6 : _rand(1.1, 1.6)
        ..size = k == PetParticleKind.sparkle ? _rand(12, 20) : _rand(20, 32);
      return;
    }
  }

  void burst(PetParticleKind k, [int n = 5]) {
    for (var i = 0; i < n; i++) {
      _emit(
        k,
        rig.topX + (i.isEven ? 1 : -1) * _rand(120, 330),
        rig.topY + _rand(60, 330),
      );
    }
  }

  // ── simulation ──

  void update(double dt) {
    dt = _clamp(dt, 0, .05);
    if (dt == 0) return;
    time += dt;
    _sinceTouch += dt;
    _afterglow = math.max(0, _afterglow - dt);
    _delight = math.max(0, _delight - dt);
    final p = pose, asleep = mood == PetMood.asleep;
    final sleepy = mood == PetMood.sleepy, guided = breatheLevel != null;

    var yaw = 0.0, pitch = 0.0, roll = 0.0, hx = 0.0, hy = 0.0, sq = 0.0;
    var mouth = 0.0, nose = 0.0, puff = 0.0;
    var smile = mood == PetMood.happy ? .5 : 0.0;
    var open = sleepy ? .66 : (asleep ? 0.0 : 1.0);
    var happy = 0.0, blush = mood == PetMood.happy ? .3 : 0.0;
    final earA = [0.0, 0.0], earB = [0.0, 0.0]; // + = outward on both sides
    final lift = [0.0, 0.0], arm = [0.0, 0.0], foot = [0.0, 0.0];
    var t0 = 0.0, t1 = 0.0, t2 = 0.0, breathGain = 1.0;

    // 1 ─ autonomic: posture drift, blinks, saccades
    if (!reduced) {
      yaw += _drift(1.3, .43) * .030;
      pitch += _drift(4.7, .37) * .020;
      roll += _drift(8.1, .29) * .018;
      hx += _drift(2.2, .31) * 3;
      _nextBlink -= dt;
      if (_nextBlink <= 0 && !asleep && !guided) {
        blink(_r.nextDouble() < .16 ? 2 : 1);
        _nextBlink = .9 + _exp(sleepy ? 2.2 : 3.6);
      }
      if (guided) {
        _gazeTX = _gazeTY = _headTX = _headTY = 0;
      } else if (!touching && !asleep) {
        _nextGaze -= dt;
        if (_nextGaze <= 0) {
          final wide = _r.nextDouble() < .24, was = _gazeTX;
          if (_r.nextDouble() < .42) {
            _gazeTX = _rand(-.12, .12); // back to the person
            _gazeTY = _rand(-.1, .1);
          } else {
            _gazeTX = _rand(-1, 1) * (wide ? 1 : .5);
            _gazeTY = _rand(-.6, .6) * (wide ? 1 : .55);
          }
          if ((_gazeTX - was).abs() > .8 && _r.nextDouble() < .45) blink();
          _headTX = _gazeTX * (wide ? .78 : .36);
          _headTY = _gazeTY * .5;
          _nextGaze = _rand(.7, 1.4) + _exp(1.5);
        }
      }
    }
    _blinkT += dt;

    // 2 ─ gestures
    if (idleGestures && !reduced && !touching && !asleep && !guided) {
      _nextGesture -= dt;
      if (_nextGesture <= 0) {
        _nextGesture = _rand(1.8, 3.2) + _exp(sleepy ? 4.5 : 2.6);
        if (sleepy) {
          play(_r.nextBool() ? PetGesture.yawn : PetGesture.sigh);
        } else {
          var total = 0.0;
          for (final e in traits.bag.entries) {
            if (e.key != _last) total += e.value;
          }
          var pick = _r.nextDouble() * total;
          for (final e in traits.bag.entries) {
            if (e.key == _last) continue;
            pick -= e.value;
            if (pick <= 0) {
              _last = e.key;
              play(e.key);
              break;
            }
          }
        }
      }
    }
    for (final g in _playing) {
      g.t += dt;
      if (g.cancelled) g.fade = math.max(0, g.fade - dt / .2);
      final t = g.t, d = g.dur, s = g.side, a = g.amp * g.fade;
      final k = s < 0 ? 0 : 1;
      double pulse(double at, double w) {
        final q = (t - at) / w;
        return q <= 0 || q >= 1 ? 0 : math.sin(q * math.pi);
      }

      switch (g.g) {
        case PetGesture.earTwitch:
          final e = (pulse(0, .13) + .7 * pulse(.19, .14)) * a;
          earA[k] += .30 * e;
          earB[k] += .26 * e;
        case PetGesture.tailFlick:
          final e = envelope(t, d, .12, .5) * a;
          t1 += math.sin(t * 13) * .15 * e;
          t2 += math.sin(t * 13 - 1.1) * .34 * e;
          t0 += .05 * e;
        case PetGesture.lookAround:
          final e = envelope(t, d, .35, .6) * a;
          final way = t < d * .5 ? s : -s * .8; // one side, a beat, the other
          yaw += way * .23 * e;
          pitch += -.045 * e;
          _gazeTX = way * .9 * e;
          _headTX = 0;
          earA[way > 0 ? 1 : 0] -= .06 * e;
          _nextGaze = math.max(_nextGaze, .5);
          if (!g.fired && t > d * .5) {
            g.fired = true;
            blink();
          }
        case PetGesture.headTilt:
          final e = envelope(t, d, .30, .55) * a;
          roll += s * .135 * e;
          yaw -= s * .05 * e;
          hx += s * 7 * e;
          earA[1 - k] -= .10 * e;
          earA[k] += .07 * e;
          _gazeTX = 0;
          _gazeTY = -.15 * e;
        case PetGesture.sigh:
          final inn = smooth01(t / .9) * (1 - smooth01((t - 1.15) / 1.3));
          final out = envelope(t - 1.15, d - 1.15, .7, .8);
          breathGain += 1.1 * inn * a;
          pitch += (-.05 * inn + .075 * out) * a;
          hy += (-3 * inn + 8 * out) * a;
          sq += (-.014 * out) * a;
          open -= .24 * out * a;
          earA[0] += .09 * out * a;
          earA[1] += .09 * out * a;
        case PetGesture.weightShift:
          if (!g.fired) {
            g.fired = true;
            _leanT = _leanT.abs() > 4 ? 0 : s * _rand(10, 18);
            _squash.v -= .10;
          }
        case PetGesture.yawn:
          final e = envelope(t, d, .8, .9) * a;
          final wide = envelope(t - .3, d - .9, .8, .6) * a;
          pitch += -.13 * e;
          roll += s * .045 * e;
          hy += -6 * e;
          mouth += wide * .85;
          open -= 1.25 * envelope(t - .3, d - .6, .6, .6) * a;
          earA[0] += .18 * e;
          earA[1] += .18 * e;
          breathGain += .9 * e;
          sq += .016 * e;
          if (!g.fired && t > d - .25) {
            g.fired = true;
            blink(2);
          }
        case PetGesture.shake:
          final e = envelope(t, d, .14, .45) * a;
          yaw += math.sin(t * 2 * math.pi * 4.2) * .17 * e;
          roll += math.cos(t * 2 * math.pi * 4.2) * .045 * e;
          open -= 1.2 * e;
          pitch += .04 * e;
        case PetGesture.nuzzle:
          final e = envelope(t, d, .4, .5) * a;
          roll += s * (.11 + .03 * math.sin(t * 9)) * e;
          hx += s * (9 + 4 * math.sin(t * 9)) * e;
          hy += 5 * e;
          happy += e;
          puff += .7 * e;
          earA[k] += .14 * e;
        case PetGesture.toeWiggle:
          final e = envelope(t, d, .15, .4) * a;
          foot[k] += s * math.sin(t * 11) * .075 * e;
          foot[1 - k] -= s * math.sin(t * 11 - .9) * .05 * e;
        case PetGesture.knead:
          final e = envelope(t, d, .35, .5) * a, q = math.sin(t * 5.0);
          lift[0] += math.max(0, q) * .28 * e;
          lift[1] += math.max(0, -q) * .28 * e;
          roll += q * .018 * e;
          happy += .9 * smooth01((t - .5) / .5) * e;
        case PetGesture.sniff:
          final e = envelope(t, d, .15, .3) * a;
          nose += math.sin(t * 27) * .8 * e;
          pitch -= .06 * e;
          puff += .2 * math.sin(t * 27).abs() * e;
        case PetGesture.stretch:
          final crouch = envelope(t, .7, .3, .35) * a;
          final e = envelope(t - .45, d - .45, .6, .7) * a;
          sq += -.045 * crouch + .055 * e;
          pitch += .05 * crouch - .11 * e;
          open -= 1.2 * e;
          earA[0] += .13 * e;
          earA[1] += .13 * e;
          for (var i = 0; i < 2; i++) {
            lift[i] += .16 * e;
            arm[i] += .10 * e;
          }
          foot[0] -= .06 * e;
          foot[1] += .06 * e;
        case PetGesture.wave:
          // small dip (anticipation), up, three soft waves, down
          final dip = pulse(0, .22) * a;
          final e = envelope(t - .12, d - .12, .32, .45) * a;
          final beat = math.sin((t - .3) * 13);
          if (rig.species == 'bear') {
            // Her elbow rests behind her foot, so the forearm swings up from
            // it and the shoulders join in.
            lift[k] += -.08 * dip + .10 * e;
            arm[k] += .10 * dip - (.62 + .17 * beat) * e;
            roll += (-s * .075 + .034 * beat) * e;
            hx += (-s * 6 + 5 * beat) * e;
            hy -= 4 * e;
          } else {
            lift[k] += -.10 * dip + .86 * e;
            arm[k] += (.20 + .17 * beat) * e;
            roll += -s * .06 * e;
            hx -= s * 4 * e;
          }
          smile += .7 * e;
          happy += smooth01((t - .45) / .25) * e;
        case PetGesture.nod:
          pitch += (.13 * pulse(0, .36) + .08 * pulse(.40, .36)) * a;
          hy += (7 * pulse(0, .36) + 4 * pulse(.40, .36)) * a;
          smile += .5 * envelope(t, d, .15, .3) * a;

        case PetGesture.giggle:
          final e = envelope(t, d, .10, .5) * a;
          sq += math.sin(t * 2 * math.pi * 4.6) * .018 * e;
          roll += math.sin(t * 2 * math.pi * 2.3) * .040 * e;
          happy += e;
          mouth += .40 * e;
          for (var i = 0; i < 2; i++) {
            lift[i] += (.24 + .06 * math.sin(t * 29 + i * 2)) * e;
          }
          blush += .6 * e;
          foot[0] -= .07 * e;
          foot[1] += .07 * e;
        case PetGesture.perk:
          final e = envelope(t, d, .10, .6) * a;
          earA[0] -= .12 * e;
          earA[1] -= .12 * e;
          open += .10 * e;
          pitch -= .055 * e;
          hy -= 6 * e;
          sq += .012 * e;
        case PetGesture.hop:
          break;
      }
    }
    _playing.removeWhere((g) => g.t >= g.dur || g.fade <= 0);

    // 3 ─ mood
    if (mood == PetMood.tender) {
      roll += .05;
      pitch += .03;
      open -= .16;
      earA[0] += .08;
      earA[1] += .08;
    }
    if (sleepy) {
      final nod = reduced ? 0.0 : math.max(0.0, _drift(3.3, .62));
      pitch += .05 + .11 * nod; // head sinks, then it catches itself
      hy += 4 + 8 * nod;
      if (nod > .55) open = 0; // eyes slip shut at the bottom of the nod
      earA[0] += .12;
      earA[1] += .12;
    }
    if (asleep) {
      pitch += .13;
      roll += .075;
      hy += 13;
      hx += 5;
      sq -= .014;
      earA[0] += .19;
      earA[1] += .16;
      _leanT = 6;
      _gazeTX = _gazeTY = _headTX = _headTY = 0;
      _zClock -= dt;
      if (_zClock <= 0) {
        _zClock = 1.7;
        _emit(PetParticleKind.zzz, rig.topX + 190, rig.topY + 70);
      }
    }
    if (holding) {
      for (var i = 0; i < 2; i++) {
        lift[i] += .42;
        arm[i] -= .05;
      }
      if (!touching) _headTY = math.max(_headTY, .25);
      smile += .35;
    }

    // 4 ─ touch
    var dent = 0.0, ddx = 0.0, ddy = 0.0;
    if (touching && region != PetRegion.none) {
      _touchAge += dt;
      final headish =
          region == PetRegion.head ||
          region == PetRegion.cheek ||
          region == PetRegion.chin ||
          (region == PetRegion.ear && _pathLen > 50);
      _gazeTX = _clamp((_tx - rig.hx) / 300, -1, 1);
      _gazeTY = _clamp((_ty - rig.hy) / 330, -1, 1);
      _headTX = _gazeTX * .55;
      _headTY = _gazeTY * .45;
      dent = headish || region == PetRegion.belly ? 1 : .5;
      if (headish) {
        final moving = _pathLen > 26, held = _touchAge > .55;
        if (moving || held) _stroke = math.min(1, _stroke + dt / .45);
        final e = smooth01(_stroke), side = _clamp((_tx - rig.hx) / 190, -1, 1);
        // Leans INTO the hand and rises to meet it.
        roll += side * .11 * e;
        hx += side * 14 * e;
        hy += (region == PetRegion.chin ? -13 : -5) * e;
        pitch += (region == PetRegion.chin ? -.11 : .05) * e;
        happy += smooth01((_stroke - .35) / .4);
        smile += .7 * e;
        blush += .8 * e;
        puff += .5 * e;
        earA[0] += .19 * e;
        earA[1] += .19 * e;
        breathGain += .25 * e;
        p.dentX += (_tx - p.dentX) * math.min(1, dt * 14);
        p.dentY += (_ty - p.dentY) * math.min(1, dt * 14);
        ddx = _clamp((_tx - p.dentX) * .10, -6, 6);
        ddy = _clamp((_ty - p.dentY) * .10, -5, 5);
        _heartClock -= dt;
        if (_stroke > .85 && _heartClock <= 0 && moving) {
          _heartClock = .7;
          _emit(PetParticleKind.heart, _tx + _rand(-60, 60), _ty - 50);
        }
      } else if (region == PetRegion.ear) {
        earA[_side < 0 ? 0 : 1] += .17;
        roll -= _side * .05;
      } else if (region == PetRegion.paw) {
        lift[_tx < rig.gx ? 0 : 1] += .55;
        smile += .5;
        pitch += .05;
      } else if (region == PetRegion.nose) {
        nose += .5;
        open -= .12;
      } else if (region == PetRegion.belly) {
        happy += .9;
        mouth += .28;
        blush += .4;
      } else if (region == PetRegion.tail) {
        yaw += .14;
        roll += .04;
      }
    }
    if (!touching && _afterglow > 0) {
      final e = smooth01(_afterglow / .8);
      happy += e * (_afterglow > .3 ? 1 : .4);
      smile += .6 * e;
      blush += .6 * e;
    }
    if (_delight > 0) {
      final e = smooth01(_delight / .7);
      smile += .9 * e;
      happy += e * smooth01((2.1 - _delight) / .3);
      blush += .7 * e;
      if (!reduced) mouth += .34 * e;
    }

    // 5 ─ hop: crouch, ballistic flight, landing impulse
    if (!_air && _hopQueue > 0) {
      _crouch += dt;
      final e = smooth01(_crouch / .17);
      sq -= .10 * e;
      pitch += .06 * e;
      earA[0] += .16 * e;
      earA[1] += .16 * e;
      if (_crouch > .20) {
        _crouch = 0;
        _hopQueue--;
        _air = true;
        _hopV = math.sqrt(2 * _g * traits.hop * _hopPower);
        _squash.v = 1.15;
      }
    }
    if (_air) {
      _hopV -= _g * dt;
      _hopY += _hopV * dt;
      sq += .03;
      happy += .8;
      for (var i = 0; i < 2; i++) {
        lift[i] += .30;
        arm[i] += .10;
      }
      if (_hopY <= 0) {
        _hopY = 0;
        _air = false;
        _squash.v = -1.75 * math.sqrt(_hopPower); // absorbs the landing
        _hys.v += 140;
        _afterglow = math.max(_afterglow, .7);
        onLand?.call();
      }
    }

    // 6 ─ guided breathing
    _guide.step(guided ? _clamp(breatheLevel!, 0, 1) : 0, dt);
    _guided += ((guided ? 1.0 : 0.0) - _guided) * math.min(1, dt * 2.5);
    final gl = _guide.x * _guided;
    if (_guided > .01) {
      open = _lerp(open, 0, _guided); // eyes rest closed
      happy *= 1 - _guided;
      sq += .026 * gl;
      pitch += (.05 - .10 * gl) * _guided;
      earA[0] += .05 * _guided - .05 * gl;
      earA[1] += .05 * _guided - .05 * gl;
      for (var i = 0; i < 2; i++) {
        arm[i] += .05 * gl;
      }
      smile += .3 * _guided;
    }

    // 7 ─ integrate at a fixed 240 Hz so the feel is frame-rate independent
    final gain = traits.earGain;
    _tailBoost +=
        ((happy > .5 || mood == PetMood.happy ? 1.0 : 0.0) - _tailBoost) *
        math.min(1, dt * 2.5);
    _tailPhase += dt * 2 * math.pi * traits.tailHz * (1 + _tailBoost * 2);
    if (!reduced && traits.tailIdle > 0) {
      final amp =
          traits.tailIdle *
          (asleep || guided ? .3 : 1) *
          (1 + .4 * _tailBoost) *
          (.75 + .4 * _drift(6.6, .21));
      t0 += math.sin(_tailPhase) * amp * .75;
      t1 += math.sin(_tailPhase - .9) * amp;
      t2 += math.sin(_tailPhase - 1.9) * amp * 1.35;
    }
    if (rig.species == 'bunny' && _tailBoost > .3 && !reduced) {
      t0 += math.sin(time * 24) * .06 * _tailBoost;
    }
    final steps = math.max(1, (dt * 240).ceil()), h = dt / steps;
    for (var i = 0; i < steps; i++) {
      final yv = _yaw.v, rv = _roll.v, hyv = _hys.v;
      _yaw.step(yaw + _headTX * .26, h);
      _pitch.step(pitch + _headTY * .16, h);
      _roll.step(roll + _headTX * .025, h);
      _hxs.step(hx, h);
      _hys.step(hy, h);
      _lean.step(_leanT, h);
      _squash.step(sq, h);
      _gx.step(_gazeTX, h);
      _gy.step(_gazeTY, h);
      _dent.step(dent, h);
      _dx.step(ddx, h);
      _dy.step(ddy, h);
      // Follow-through: root acceleration drags the soft parts behind it.
      final ax = _clamp((_yaw.v - yv) / h * .55 + (_roll.v - rv) / h, -60, 60);
      final drag = -ax * .5;
      final flop =
          _clamp((_hys.v - hyv) / h * .008, -18, 18) +
          (_air ? _clamp(-_hopV * .024, -16, 16) : 0);
      for (var k = 0; k < 2; k++) {
        final sg = k == 0 ? -1.0 : 1.0;
        _ear[k].v += (drag + sg * flop * .8) * gain * h;
        _earTip[k].v += (drag * 1.7 + sg * flop * 1.5) * gain * h;
        _ear[k].step(sg * earA[k], h);
        _earTip[k].step(sg * earB[k] + (_ear[k].x - sg * earA[k]) * .6, h);
        _lift[k].step(lift[k], h);
        _armA[k].step(arm[k], h);
        _foot[k].step(foot[k], h);
      }
      _tail[0].step(t0, h);
      _tail[1].step(t1 + (_tail[0].x - t0) * .5 - _tail[0].v * .02, h);
      _tail[2].step(t2 + (_tail[1].x - t1) * .5 - _tail[1].v * .03, h);
      if (_air) _tail[2].v += _hopV * .05 * h;
      _knot.v += ax * .7 * h;
      _knot.step(0, h);
      _knotY.step(_air ? -_clamp(_hopV * .03, -16, 16) : 0, h);
      _mouth.step(mouth, h);
      _smile.step(smile, h);
      _nose.step(nose, h);
    }

    // 8 ─ breath: inhale, longer exhale, short rest
    final rate = asleep ? .15 : (sleepy ? .18 : (_tailBoost > .5 ? .30 : .22));
    _breathRate += (rate - _breathRate) * math.min(1, dt * .8);
    _breathAmp +=
        ((asleep ? 1.5 : 1.0) * breathGain - _breathAmp) * math.min(1, dt * 3);
    _breathPhase = (_breathPhase + dt * _breathRate) % 1;
    final q = _breathPhase;
    final wave = q < .40
        ? smooth01(q / .40)
        : (q < .90 ? 1 - smooth01((q - .40) / .50) : 0.0);
    p.breath = _lerp(reduced ? .35 : wave * _breathAmp, gl * 2.3, _guided);

    // 9 ─ face
    // Eyes are either open, resting shut, or smiling: decide, then move
    // quickly, so no half-closed expression lingers by accident.
    final glad = happy > .5 ? 1.0 : 0.0;
    final want = open < .34 ? 0.0 : _clamp(open, 0, 1.12);
    _happy += (glad - _happy) * math.min(1, dt * 15);
    _open += (want - _open) * math.min(1, dt * 14);
    _blush += (_clamp(blush, 0, 1) - _blush) * math.min(1, dt * 3.5);
    for (var k = 0; k < 2; k++) {
      // 65 ms down, 35 ms shut, 150 ms up; the right eye trails by 8 ms.
      final t = (_blinkT - k * .008) / _blinkLen;
      var b = 0.0;
      if (t > 0 && t < .065) b = smooth01(t / .065);
      if (t >= .065 && t < .10) b = 1;
      if (t >= .10 && t < .25) b = 1 - smooth01((t - .10) / .15);
      p.open[k] = _open * (1 - _happy) * (1 - b);
    }
    if (_blinkT > .30 && _blinkQueue > 0) {
      _blinkT = 0;
      _blinkQueue--;
    }
    p
      ..happy = _happy
      ..blush = _blush
      ..yaw = _clamp(_yaw.x, -.32, .32)
      ..pitch = _clamp(_pitch.x, -.21, .23)
      ..roll = _clamp(_roll.x, -.20, .20)
      ..headX = _hxs.x
      ..headY = _clamp(_hys.x, -18, 24)
      ..lean = _lean.x
      ..squash = _clamp(_squash.x, -.15, .13)
      ..hop = _hopY
      ..gazeX = _clamp(_gx.x, -1, 1)
      ..gazeY = _clamp(_gy.x, -1, 1)
      ..knot = _clamp(_knot.x, -.20, .20)
      ..knotY = _clamp(_knotY.x, -12, 16)
      ..dent = _dent.x
      ..dentDx = _dx.x
      ..dentDy = _dy.x
      ..smile = _smile.x
      ..mouthOpen = _clamp(_mouth.x, 0, 1)
      ..nose = _nose.x
      ..puff = puff;
    for (var k = 0; k < 2; k++) {
      p.earA[k] = _clamp(_ear[k].x, -.42, .42);
      p.earB[k] = _clamp(_earTip[k].x, -.5, .5);
      p.armLift[k] = _clamp(_lift[k].x, -.12, 1);
      p.armA[k] = _clamp(_armA[k].x, -1.15, .55);
      p.foot[k] = _foot[k].x;
    }
    for (var k = 0; k < 3; k++) {
      p.tail[k] = _clamp(_tail[k].x, -.5, .5);
    }

    // 10 ─ particles
    for (final m in particles) {
      if (!m.alive) continue;
      m.age += dt;
      if (m.age >= m.life) {
        m.alive = false;
        continue;
      }
      m.vy *= 1 - .9 * dt;
      m.x += (m.vx + math.sin(m.age * 3.4 + m.phase) * 26) * dt;
      m.y += m.vy * dt;
    }
  }

  static const double _g = 2400; // art px / s²: a soft toy, not a rock
}
