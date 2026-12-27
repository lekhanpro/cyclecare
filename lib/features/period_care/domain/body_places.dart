import 'package:flutter/foundation.dart' show immutable;

// ─────────────────────────────────────────────────────────────────────────────
// Places on the body
//
// Ovals on the page of `body_art.dart`. The ids are stored: places are added,
// never renamed or removed. Left and right are the person's own, so on the front
// her left is on the right of the page.
// ─────────────────────────────────────────────────────────────────────────────

enum BodySide {
  front('Front'),
  back('Back');

  const BodySide(this.label);
  final String label;
}

/// Headings for the list of places. Where a period hurts comes first.
enum BodyArea {
  belly('Belly and hips'),
  back('Back and bottom'),
  chest('Head and chest'),
  limbs('Arms and legs');

  const BodyArea(this.label);
  final String label;
}

@immutable
class BodyPlace {
  const BodyPlace(
    this.id,
    this.label,
    this.side,
    this.area,
    this.x,
    this.y,
    this.rx,
    this.ry,
  );

  final String id;
  final String label;
  final BodySide side;
  final BodyArea area;
  final double x;
  final double y;
  final double rx;
  final double ry;

  /// 0 in the middle, 1 on the edge.
  double reach(double px, double py) {
    final dx = (px - x) / rx, dy = (py - y) / ry;
    return dx * dx + dy * dy;
  }

  static BodyPlace? byId(String id) => _byId[id];
}

List<BodyPlace> _pair(
  String id,
  String label,
  BodySide side,
  BodyArea area,
  double out,
  double y,
  double rx,
  double ry,
) {
  final left = side == BodySide.front ? 100 + out : 100 - out;
  return [
    BodyPlace('${id}_left', 'Left $label', side, area, left, y, rx, ry),
    BodyPlace('${id}_right', 'Right $label', side, area, 200 - left, y, rx, ry),
  ];
}

const _f = BodySide.front, _b = BodySide.back;

final List<BodyPlace> bodyPlaces = [
  const BodyPlace(
    'lower_belly',
    'Lower belly',
    _f,
    BodyArea.belly,
    100,
    190,
    12,
    11,
  ),
  ..._pair(
    'lower_belly',
    'side of lower belly',
    _f,
    BodyArea.belly,
    22,
    189,
    9,
    11,
  ),
  const BodyPlace(
    'belly',
    'Around the belly button',
    _f,
    BodyArea.belly,
    100,
    170,
    21,
    9,
  ),
  const BodyPlace(
    'upper_belly',
    'Upper belly',
    _f,
    BodyArea.belly,
    100,
    151,
    22,
    10,
  ),
  const BodyPlace(
    'vulva',
    'Vulva or vagina',
    _f,
    BodyArea.belly,
    100,
    214,
    9,
    12,
  ),
  ..._pair('hip', 'hip', _f, BodyArea.belly, 29, 211, 9, 13),

  const BodyPlace(
    'lower_back',
    'Lower back',
    _b,
    BodyArea.back,
    100,
    176,
    22,
    12,
  ),
  const BodyPlace(
    'middle_back',
    'Middle back',
    _b,
    BodyArea.back,
    100,
    150,
    22,
    13,
  ),
  const BodyPlace(
    'upper_back',
    'Upper back',
    _b,
    BodyArea.back,
    100,
    116,
    18,
    18,
  ),
  const BodyPlace('tailbone', 'Tailbone', _b, BodyArea.back, 100, 200, 10, 9),
  const BodyPlace(
    'back_passage',
    'Back passage',
    _b,
    BodyArea.back,
    100,
    222,
    7,
    10,
  ),
  ..._pair('buttock', 'buttock', _b, BodyArea.back, 21, 214, 14, 17),

  const BodyPlace('head', 'Head', _f, BodyArea.chest, 100, 28, 19, 14),
  const BodyPlace('face', 'Face or jaw', _f, BodyArea.chest, 100, 55, 14, 11),
  const BodyPlace('neck', 'Neck', _f, BodyArea.chest, 100, 78, 10, 9),
  const BodyPlace('chest', 'Chest', _f, BodyArea.chest, 100, 101, 13, 9),
  ..._pair('breast', 'breast', _f, BodyArea.chest, 17, 119, 13, 13),
  const BodyPlace(
    'head_back',
    'Back of the head',
    _b,
    BodyArea.chest,
    100,
    38,
    20,
    22,
  ),
  const BodyPlace(
    'neck_back',
    'Back of the neck',
    _b,
    BodyArea.chest,
    100,
    80,
    13,
    10,
  ),

  ..._pair('shoulder', 'shoulder', _f, BodyArea.limbs, 37, 100, 9, 10),
  ..._pair('upper_arm', 'upper arm', _f, BodyArea.limbs, 41, 133, 7, 18),
  ..._pair('forearm', 'forearm', _f, BodyArea.limbs, 50, 179, 7, 21),
  ..._pair('hand', 'hand or wrist', _f, BodyArea.limbs, 60, 220, 8, 15),
  ..._pair('thigh', 'thigh', _f, BodyArea.limbs, 20, 262, 13, 26),
  ..._pair('knee', 'knee', _f, BodyArea.limbs, 19.5, 304, 10, 12),
  ..._pair('shin', 'shin', _f, BodyArea.limbs, 19.5, 347, 9, 27),
  ..._pair('foot', 'foot or ankle', _f, BodyArea.limbs, 19, 404, 9, 14),
  ..._pair(
    'shoulder_back',
    'shoulder blade',
    _b,
    BodyArea.limbs,
    33,
    101,
    11,
    11,
  ),
  ..._pair('elbow', 'elbow', _b, BodyArea.limbs, 45, 160, 7, 18),
  ..._pair('thigh_back', 'back of thigh', _b, BodyArea.limbs, 20, 266, 13, 26),
  ..._pair('calf', 'calf', _b, BodyArea.limbs, 19.5, 338, 10, 28),
  ..._pair('heel', 'heel', _b, BodyArea.limbs, 17, 407, 8, 11),
];

final Map<String, BodyPlace> _byId = {
  for (final place in bodyPlaces) place.id: place,
};

/// The place at a point of the page, or the nearest within [slack]. Null where
/// there is no body.
BodyPlace? bodyPlaceAt(BodySide side, double x, double y, {double slack = 0}) {
  BodyPlace? best;
  var reach = double.infinity;
  for (final place in bodyPlaces) {
    if (place.side != side) continue;
    final wide = BodyPlace(
      place.id,
      place.label,
      side,
      place.area, //
      place.x,
      place.y,
      place.rx + slack,
      place.ry + slack,
    ).reach(x, y);
    // The one a finger is most inside of, by its real size.
    final near = place.reach(x, y);
    if (wide <= 1 && near < reach) {
      best = place;
      reach = near;
    }
  }
  return best;
}
