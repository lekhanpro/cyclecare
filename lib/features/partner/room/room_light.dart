import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/today_provider.dart';

/// The four lights the room is drawn in.
enum RoomLight {
  day,
  golden,
  dusk,
  night;

  /// The hour on this phone and its appearance decide, and nothing else may: not
  /// a record, a link, an update or a name. Never add a parameter here. A room
  /// that knew more would tell the other person something.
  static RoomLight of(DateTime now, Brightness appearance) =>
      appearance == Brightness.dark
      ? night
      : switch (now.hour) {
          >= 5 && < 8 => golden,
          >= 8 && < 16 => day,
          >= 16 && < 19 => golden,
          >= 19 && < 21 => dusk,
          _ => night,
        };

  /// Lamps and candles burn, and the wall is dark enough for light words.
  bool get lit => this == dusk || this == night;
  bool get dark => lit;
}

/// The hour it is now. Changes on the hour, and when the app comes back.
final roomHourProvider = NotifierProvider<RoomHour, DateTime>(RoomHour.new);

class RoomHour extends Notifier<DateTime> with WidgetsBindingObserver {
  @override
  DateTime build() {
    WidgetsBinding.instance.addObserver(this);
    ref.onDispose(() => WidgetsBinding.instance.removeObserver(this));
    return _hour();
  }

  DateTime _hour() {
    final now = ref.read(clockProvider)();
    return DateTime(now.year, now.month, now.day, now.hour);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }

  /// Asked for by a room in sight, now and then. There is no timer of its own.
  void refresh() {
    final hour = _hour();
    if (hour != state) state = hour;
  }
}

/// The colours of one light: what is painted where there is no picture, and the
/// ink that stands on the sky and on the wall.
class RoomPalette {
  const RoomPalette({
    required this.sky,
    required this.sun,
    required this.cloud,
    required this.far,
    required this.mid,
    required this.near,
    required this.water,
    required this.tree,
    required this.roof,
    required this.house,
    required this.pane,
    required this.wall,
    required this.frame,
    required this.frameDark,
    required this.channel,
    required this.wood,
    required this.woodDark,
    required this.cloth,
    required this.clothDark,
    required this.skyInk,
    required this.ink,
    required this.muted,
    required this.accent,
  });

  /// Top, middle, foot.
  final List<Color> sky;
  final Color sun, cloud, far, mid, near, water, tree, roof, house, pane;

  /// Top to foot. The page goes on in the last one.
  final List<Color> wall;
  final Color frame, frameDark, channel, wood, woodDark, cloth, clothDark;

  /// Words on the sky, words on the wall, small words on the wall, and links.
  final Color skyInk, ink, muted, accent;

  static RoomPalette of(RoomLight light) => switch (light) {
    RoomLight.day => _day,
    RoomLight.golden => _golden,
    RoomLight.dusk => _dusk,
    RoomLight.night => _night,
  };

  static const _day = RoomPalette(
    sky: [Color(0xFF93C5EA), Color(0xFFBFE0F3), Color(0xFFE9F4F4)],
    sun: Color(0xFFFFF3CF),
    cloud: Color(0xFFFFFFFF),
    far: Color(0xFFA9AFC6),
    mid: Color(0xFFA9C3AA),
    near: Color(0xFF93B391),
    water: Color(0xFFAAC3D3),
    tree: Color(0xFF5F9374),
    roof: Color(0xFFD9765A),
    house: Color(0xFFF7EFE2),
    pane: Color(0xFF6E8296),
    wall: [Color(0xFFF3E5D4), Color(0xFFF0DEC9), Color(0xFFF2E4D5)],
    frame: Color(0xFFE2AE73),
    frameDark: Color(0xFFB97F48),
    channel: Color(0xFFF6EEE3),
    wood: Color(0xFFDDAF7C),
    woodDark: Color(0xFFB57F4F),
    cloth: Color(0xFFDDAE9E),
    clothDark: Color(0xFFBE8877),
    skyInk: Color(0xFF26303F),
    ink: Color(0xFF332D31),
    muted: Color(0xFF5B4C55),
    accent: Color(0xFF793F58),
  );

  static const _golden = RoomPalette(
    sky: [Color(0xFFF3A5A0), Color(0xFFFDC496), Color(0xFFFFE6AC)],
    sun: Color(0xFFFFF0B8),
    cloud: Color(0xFFFFDCC8),
    far: Color(0xFFB98BA0),
    mid: Color(0xFFB79C86),
    near: Color(0xFF9C9672),
    water: Color(0xFFF2BE97),
    tree: Color(0xFF6E7F61),
    roof: Color(0xFFC9604C),
    house: Color(0xFFFFE9CD),
    pane: Color(0xFFFFD98A),
    wall: [Color(0xFFF7DDC2), Color(0xFFF2CFAF), Color(0xFFF6DDC6)],
    frame: Color(0xFFDD9E62),
    frameDark: Color(0xFFA96A3B),
    channel: Color(0xFFFAE6D0),
    wood: Color(0xFFD69C66),
    woodDark: Color(0xFFA76B3E),
    cloth: Color(0xFFDB9C86),
    clothDark: Color(0xFFB4705D),
    skyInk: Color(0xFF321A28),
    ink: Color(0xFF24171B),
    muted: Color(0xFF331F24),
    accent: Color(0xFF6A3149),
  );

  static const _dusk = RoomPalette(
    sky: [Color(0xFF453F7E), Color(0xFF6C5291), Color(0xFFE79A8C)],
    sun: Color(0xFFFFC79A),
    cloud: Color(0xFFA583B0),
    far: Color(0xFF6A5588),
    mid: Color(0xFF574A74),
    near: Color(0xFF443E5F),
    water: Color(0xFF8C6C95),
    tree: Color(0xFF39395A),
    roof: Color(0xFF7B4A5E),
    house: Color(0xFFB79AA8),
    pane: Color(0xFFFFD27A),
    wall: [Color(0xFF8E6562), Color(0xFF865D63), Color(0xFF7C525E)],
    frame: Color(0xFFC0814F),
    frameDark: Color(0xFF85502F),
    channel: Color(0xFFB08A82),
    wood: Color(0xFFBC8151),
    woodDark: Color(0xFF875332),
    cloth: Color(0xFFB87A78),
    clothDark: Color(0xFF8C5359),
    skyInk: Color(0xFFFFFFFF),
    ink: Color(0xFFFFFFFF),
    muted: Color(0xFFFFF9F7),
    accent: Color(0xFFFFD3DD),
  );

  static const _night = RoomPalette(
    sky: [Color(0xFF171A3E), Color(0xFF2A2E63), Color(0xFF4B4785)],
    sun: Color(0xFFFFF4D2),
    cloud: Color(0xFF454A7F),
    far: Color(0xFF353A68),
    mid: Color(0xFF2B3158),
    near: Color(0xFF232A4A),
    water: Color(0xFF343C78),
    tree: Color(0xFF192038),
    roof: Color(0xFF38283F),
    house: Color(0xFF55537A),
    pane: Color(0xFFFFD98C),
    wall: [Color(0xFF5C3D42), Color(0xFF503439), Color(0xFF3A2730)],
    frame: Color(0xFF98593A),
    frameDark: Color(0xFF5B3123),
    channel: Color(0xFF7A5552),
    wood: Color(0xFF8E5638),
    woodDark: Color(0xFF5A3324),
    cloth: Color(0xFF6B4750),
    clothDark: Color(0xFF452C37),
    skyInk: Color(0xFFFFFFFF),
    ink: Color(0xFFFFF4EC),
    muted: Color(0xFFE5CFC9),
    accent: Color(0xFFFFC6D3),
  );
}
