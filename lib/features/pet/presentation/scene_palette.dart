import 'package:flutter/painting.dart';

import '../domain/sky.dart';

/// The colours of the garden at one time of day.
class ScenePalette {
  const ScenePalette({
    required this.skyTop,
    required this.skyMid,
    required this.skyLow,
    required this.sun,
    required this.cloud,
    required this.far,
    required this.mid,
    required this.ground,
    required this.path,
    required this.stars,
    required this.lamps,
  });

  final Color skyTop, skyMid, skyLow, sun, cloud, far, mid, ground, path;

  /// 0 none, 1 a clear night.
  final double stars;

  /// How strongly windows and lamps glow.
  final double lamps;

  static const _dawn = ScenePalette(
    skyTop: Color(0xffb9c9e2),
    skyMid: Color(0xfff0d3d0),
    skyLow: Color(0xfffcebd3),
    sun: Color(0xfffff0c9),
    cloud: Color(0xfffff3ea),
    far: Color(0xffc0c8d0),
    mid: Color(0xffb4c9ae),
    ground: Color(0xffa3c092),
    path: Color(0xffecdcc0),
    stars: .12,
    lamps: .35,
  );
  static const _day = ScenePalette(
    skyTop: Color(0xff9fc8e4),
    skyMid: Color(0xffcbe3ec),
    skyLow: Color(0xfff7efda),
    sun: Color(0xfffff3cf),
    cloud: Color(0xfffffdf8),
    far: Color(0xffb1cdc6),
    mid: Color(0xffa3c79c),
    ground: Color(0xff93bd80),
    path: Color(0xfff1e2c4),
    stars: 0,
    lamps: 0,
  );
  static const _dusk = ScenePalette(
    skyTop: Color(0xff8189bb),
    skyMid: Color(0xffd9a3b0),
    skyLow: Color(0xfffad2a5),
    sun: Color(0xffffdca3),
    cloud: Color(0xfff6c9c0),
    far: Color(0xffa69dba),
    mid: Color(0xff93a99a),
    ground: Color(0xff86a57f),
    path: Color(0xffe3c9a9),
    stars: .3,
    lamps: .85,
  );
  static const _night = ScenePalette(
    skyTop: Color(0xff1f2747),
    skyMid: Color(0xff36406b),
    skyLow: Color(0xff616b98),
    sun: Color(0xfff7efd4),
    cloud: Color(0xff56608c),
    far: Color(0xff454f7a),
    mid: Color(0xff3f5a6b),
    ground: Color(0xff41645c),
    path: Color(0xff8a8a8c),
    stars: 1,
    lamps: 1,
  );

  /// [gentle] warms the light toward dusk, whatever the hour. [dark] is the
  /// app's dark appearance: the same scene with the lights turned down.
  factory ScenePalette.of(
    SkyBand band, {
    bool dark = false,
    bool gentle = false,
  }) {
    var p = switch (band) {
      SkyBand.dawn => _dawn,
      SkyBand.day => _day,
      SkyBand.dusk => _dusk,
      SkyBand.night => _night,
    };
    if (gentle && (band == SkyBand.day || band == SkyBand.dawn)) {
      p = lerp(p, _dusk, .55);
    }
    if (dark && band != SkyBand.night) p = lerp(p, _night, .42);
    return p;
  }

  static ScenePalette lerp(ScenePalette a, ScenePalette b, double t) {
    Color c(Color x, Color y) => Color.lerp(x, y, t)!;
    double n(double x, double y) => x + (y - x) * t;
    return ScenePalette(
      skyTop: c(a.skyTop, b.skyTop),
      skyMid: c(a.skyMid, b.skyMid),
      skyLow: c(a.skyLow, b.skyLow),
      sun: c(a.sun, b.sun),
      cloud: c(a.cloud, b.cloud),
      far: c(a.far, b.far),
      mid: c(a.mid, b.mid),
      ground: c(a.ground, b.ground),
      path: c(a.path, b.path),
      stars: n(a.stars, b.stars),
      lamps: n(a.lamps, b.lamps),
    );
  }

  /// Whether the scene is dark enough to need light writing and shadows.
  bool get isDark => skyTop.computeLuminance() < .22;

  /// Words standing straight on the sky.
  Color get ink => isDark ? const Color(0xfffdf6ec) : const Color(0xff2f2a35);

  @override
  bool operator ==(Object other) =>
      other is ScenePalette &&
      other.skyTop == skyTop &&
      other.ground == ground &&
      other.lamps == lamps;

  @override
  int get hashCode => Object.hash(skyTop, ground, lamps);
}
