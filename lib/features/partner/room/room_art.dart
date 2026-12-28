import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'room_light.dart';

// The rendered pictures of the room: what there is, and getting them into memory.
//
// `assets/room/manifest.json` says what is there. Everything in it is optional:
// where a room, a layer or an object is missing, the room is painted by code
// (`room_painters.dart`), so a build without art is still a whole page.

/// A picture for each light, or one for all of them.
class RoomFiles {
  const RoomFiles(this._byLight, this._any);
  final Map<String, String> _byLight;
  final String? _any;

  String? of(RoomLight light, {bool lit = false}) {
    final name =
        (lit ? _byLight['${light.name}_lit'] : null) ??
        _byLight[light.name] ??
        _any?.replaceAll('{light}', light.name) ??
        // A light that was not rendered borrows the nearest that was.
        _byLight[_near[light]!.name] ??
        _byLight.values.firstOrNull;
    return name == null ? null : '${RoomArt.folder}$name';
  }

  /// One file by its own name, for a thing with more states than lights.
  String? named(String name) => switch (_byLight[name]) {
    final file? => '${RoomArt.folder}$file',
    null => null,
  };

  static const _near = {
    RoomLight.day: RoomLight.golden,
    RoomLight.golden: RoomLight.day,
    RoomLight.dusk: RoomLight.night,
    RoomLight.night: RoomLight.dusk,
  };

  static RoomFiles? read(Object? json) => switch (json) {
    final String file when file.isNotEmpty => RoomFiles(const {}, file),
    {'file': final String file} when file.isNotEmpty => RoomFiles(
      const {},
      file,
    ),
    final Map<Object?, Object?> files when files.isNotEmpty => RoomFiles({
      for (final MapEntry(:key, :value) in files.entries)
        if (key is String && value is String) key: value,
    }, null),
    _ => null,
  };
}

class RoomLayer {
  const RoomLayer(this.name, this.files, this.z, this.pace, this.rect);
  final String name;
  final RoomFiles files;
  final double z;

  /// How fast it goes by while the page scrolls: 1 is with the wall, less is
  /// farther away.
  final double pace;

  /// Where it lies, in the room's logical pixels.
  final Rect rect;
}

/// Where things are in a room, in logical pixels on a page 412 wide.
class RoomFrame {
  const RoomFrame({
    this.size = const Size(412, 620),
    this.centre = const Offset(206, 241.7),
    this.glass = 134,
    this.frame = 161,
    this.back = 439,
    this.front = 460,
    this.edge = 482.7,
    this.names = 490,
    this.companion = const Offset(229, 454),
    this.companionHeight = 113,
    this.candle,
  });

  /// The page every number here was measured on.
  static const double width = 412;

  final Size size;
  final Offset centre;
  final double glass, frame;

  /// Feet of what stands at the back and at the front of the sill, where the sill
  /// ends below, and where names begin.
  final double back, front, edge, names;
  final Offset companion;
  final double companionHeight;

  /// The wick of a candle that is part of the picture.
  final Offset? candle;
}

class RoomPlan {
  const RoomPlan(this.frame, this.layers, [this.feet = const {}]);
  final RoomFrame frame;

  /// The flat colour the wall ends in below the picture, by light.
  final Map<String, Color> feet;

  Color? footOf(RoomLight light) => feet[light.name];

  /// Back to front.
  final List<RoomLayer> layers;

  RoomLayer? layer(String name) =>
      layers.where((l) => l.name == name).firstOrNull;
}

/// One thing with its foot, its shadow and where it burns or steams, in logical
/// pixels at the size it has on a sill.
class RoomThing {
  const RoomThing({
    required this.size,
    required this.anchor,
    required this.files,
    this.shadow,
    this.shadowRect,
    this.shadowDepth = const {},
    this.flame,
    this.steams = const [],
    this.glow,
  });
  final Size size;
  final Offset anchor;
  final RoomFiles files;
  final RoomFiles? shadow;

  /// Where the shadow lies, from the top left of the thing. Null: under all of it.
  final Rect? shadowRect;

  /// How strong it is, by the name of the light.
  final Map<String, double> shadowDepth;
  final Offset? flame;

  /// Middle and half width of each thing on it that steams.
  final List<(Offset, double)> steams;

  /// Middle and reach of a lamp.
  final (Offset, double)? glow;
}

class RoomArt {
  const RoomArt(this.rooms, this.things);

  static const String folder = 'assets/room/';
  static const RoomArt none = RoomArt({}, {});

  final Map<String, RoomPlan> rooms;
  final Map<String, RoomThing> things;

  static final ValueNotifier<RoomArt> now = ValueNotifier(none);
  static Future<void>? _loading;

  /// Reads the manifest once. Never throws: without it the room is painted.
  static Future<void> ensureLoaded([AssetBundle? bundle]) =>
      _loading ??= () async {
        try {
          final text = await (bundle ?? rootBundle).loadString(
            '${folder}manifest.json',
          );
          now.value = RoomArt.read(jsonDecode(text));
        } catch (_) {
          now.value = none;
        }
      }();

  /// Fixes what there is. Nothing is read after this.
  @visibleForTesting
  static void pin([RoomArt art = none]) {
    _loading = Future.value();
    now.value = art;
  }

  /// Reads what it understands and leaves out the rest, entry by entry.
  factory RoomArt.read(Object? json) {
    if (json is! Map) return none;
    double? number(Object? v) => v is num && v.isFinite ? v.toDouble() : null;
    List<double>? numbers(Object? v, int count) {
      if (v is! List || v.length < count) return null;
      final all = [for (final n in v) ?number(n)];
      return all.length < count ? null : all;
    }

    // What is still being drawn is listed, and not there yet.
    bool ready(Map<Object?, Object?> entry) => entry['ready'] != false;
    double scaleOf(Map<Object?, Object?> entry) {
      final scale = number(entry['scale']) ?? 1;
      return scale > 0 ? scale : 1;
    }

    final rooms = <String, RoomPlan>{};
    if (json['rooms'] case final Map<Object?, Object?> all) {
      for (final MapEntry(:key, :value) in all.entries) {
        if (key is! String || value is! Map || !ready(value)) continue;
        final k = scaleOf(value);
        final size = numbers(value['size'], 2);
        if (size == null) continue;
        final whole = [0.0, 0.0, size[0], size[1]];
        final layers = <RoomLayer>[
          if (value['layers'] case final List<Object?> list)
            for (final (i, layer) in list.indexed)
              if (layer is Map && ready(layer))
                if (RoomFiles.read(layer['files'] ?? layer['file'])
                    case final files?)
                  RoomLayer(
                    '${layer['name'] ?? i}',
                    files,
                    number(layer['z']) ?? i.toDouble(),
                    (number(layer['parallax']) ?? 1).clamp(0.0, 1.5),
                    switch (numbers(layer['rect'], 4) ?? whole) {
                      final box => Rect.fromLTWH(
                        box[0] / k,
                        box[1] / k,
                        box[2] / k,
                        box[3] / k,
                      ),
                    },
                  ),
        ]..sort((a, b) => a.z.compareTo(b.z));
        if (layers.isEmpty) continue;
        const usual = RoomFrame();
        final window = value['window'], sill = value['sill'];
        Offset? point(Object? v) => switch (numbers(v, 2)) {
          final at? => Offset(at[0], at[1]) / k,
          null => null,
        };
        double from(Object? map, String name, double other) =>
            switch (map is Map ? number(map[name]) : null) {
              final n? => n / k,
              null => other,
            };
        final feet = numbers(value['feet'], 2);
        final pet = value['companion'];
        rooms[key] = RoomPlan(
          RoomFrame(
            size: Size(size[0], size[1]) / k,
            centre:
                point(window is Map ? window['centre'] : null) ?? usual.centre,
            glass: from(window, 'glass', usual.glass),
            frame: from(window, 'frame', usual.frame),
            back: feet == null ? from(sill, 'back', usual.back) : feet[0] / k,
            front: feet == null
                ? from(sill, 'front', usual.front)
                : feet[1] / k,
            edge: from(sill, 'edge', usual.edge),
            names: switch (numbers(value['names'], 1)) {
              final at? => at[0] / k,
              null => usual.names,
            },
            companion:
                point(pet is Map ? pet['foot'] : null) ?? usual.companion,
            companionHeight: from(pet, 'height', usual.companionHeight),
            candle: point(value['candle']),
          ),
          layers,
          {
            if (value['foot'] case final Map<Object?, Object?> feet)
              for (final MapEntry(:key, :value) in feet.entries)
                if (key is String && value is String)
                  if (int.tryParse(value.replaceFirst('#', ''), radix: 16)
                      case final rgb?)
                    key: Color(0xFF000000 | (rgb & 0xFFFFFF)),
          },
        );
      }
    }

    final things = <String, RoomThing>{};
    if (json['objects'] case final Map<Object?, Object?> all) {
      for (final MapEntry(:key, :value) in all.entries) {
        if (key is! String || value is! Map || !ready(value)) continue;
        final k = scaleOf(value);
        final size = numbers(value['size'], 2);
        final files = RoomFiles.read(value['files']);
        if (size == null || files == null || size[0] <= 0 || size[1] <= 0) {
          continue;
        }
        final foot = numbers(value['anchor'], 2);
        final flame = numbers(value['flame'], 2);
        final shade = value['shadow'];
        final under = shade is Map ? numbers(shade['rect'], 4) : null;
        final many = value['steams'];
        final glow = numbers(value['glow'], 3);
        things[key] = RoomThing(
          size: Size(size[0], size[1]) / k,
          anchor: foot == null
              ? Offset(size[0] / 2, size[1]) / k
              : Offset(foot[0], foot[1]) / k,
          files: files,
          shadow: RoomFiles.read(value['shadow']),
          flame: flame == null ? null : Offset(flame[0], flame[1]) / k,
          shadowRect: under == null
              ? null
              : Rect.fromLTWH(
                  under[0] / k,
                  under[1] / k,
                  under[2] / k,
                  under[3] / k,
                ),
          shadowDepth: {
            if (shade is Map)
              if (shade['opacity'] case final Map<Object?, Object?> depth)
                for (final MapEntry(:key, :value) in depth.entries)
                  if (number(value) case final n? when key is String)
                    key: n.clamp(0.0, 1.0),
          },
          steams: [
            for (final one in many is List ? many : [value['steam']])
              if (numbers(one, 3) case final at?)
                (Offset(at[0], at[1]) / k, at[2] / k),
          ],
          glow: glow == null
              ? null
              : (Offset(glow[0], glow[1]) / k, glow[2] / k),
        );
      }
    }
    return RoomArt(rooms, things);
  }
}

/// Decoded pictures, together never more than [budget]. The oldest go first, and
/// all of them when the phone asks for memory.
class RoomImages with WidgetsBindingObserver {
  RoomImages._();
  static final RoomImages instance = RoomImages._();

  static const int budget = 38 << 20;

  final LinkedHashMap<String, ui.Image> _held = LinkedHashMap();
  final Map<String, Future<ui.Image?>> _coming = {};
  bool _watching = false;

  static int _bytes(ui.Image image) => image.width * image.height * 4;

  int get bytes => _held.values.fold(0, (sum, image) => sum + _bytes(image));

  /// A copy to draw and to dispose. Null where there is no such picture.
  Future<ui.Image?> open(String path, {int? width}) async {
    if (!_watching) {
      _watching = true;
      WidgetsBinding.instance.addObserver(this);
    }
    final key = '$path@${width ?? 0}';
    final held = _held.remove(key);
    if (held != null) return (_held[key] = held).clone();
    final image = await (_coming[key] ??= _decode(path, width));
    if (_coming.remove(key) != null && image != null) {
      _held[key] = image;
      _trim();
    }
    final kept = _held[key];
    return kept?.clone();
  }

  Future<ui.Image?> _decode(String path, int? width) async {
    try {
      final data = await rootBundle.load(path);
      final codec = await ui.instantiateImageCodecFromBuffer(
        await ui.ImmutableBuffer.fromUint8List(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        ),
        // Safari hands Flutter a picture it has made smaller with its see-through
        // parts wrong: white edges, and a glare over the whole window.
        targetWidth: kIsWeb ? null : width,
        allowUpscaling: false,
      );
      final frame = await codec.getNextFrame();
      codec.dispose();
      return frame.image;
    } catch (_) {
      return null;
    }
  }

  void _trim() {
    var total = bytes;
    while (total > budget && _held.length > 1) {
      final first = _held.remove(_held.keys.first)!;
      total -= _bytes(first);
      first.dispose();
    }
  }

  @override
  void didHaveMemoryPressure() => drop();

  /// What is on the screen keeps its own copy.
  void drop() {
    for (final image in _held.values) {
      image.dispose();
    }
    _held.clear();
  }
}
