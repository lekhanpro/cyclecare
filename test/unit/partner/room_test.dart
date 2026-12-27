import 'dart:convert';
import 'dart:io';

import 'package:cyclecare/core/providers/today_provider.dart';
import 'package:cyclecare/features/partner/domain/partner_offers.dart';
import 'package:cyclecare/features/partner/room/room_art.dart';
import 'package:cyclecare/features/partner/room/room_edition.dart';
import 'package:cyclecare/features/partner/room/room_light.dart';
import 'package:cyclecare/features/partner/room/room_physics.dart';
import 'package:cyclecare/features/partner/room/room_things.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

double _contrast(Color a, Color b) {
  final x = a.computeLuminance() + .05, y = b.computeLuminance() + .05;
  return x > y ? x / y : y / x;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the light follows the hour and the appearance', () {
    RoomLight at(int hour) =>
        RoomLight.of(DateTime(2026, 12, 27, hour, 30), Brightness.light);
    expect(
      [for (var h = 0; h < 24; h++) at(h)],
      [
        for (var h = 0; h < 5; h++) RoomLight.night,
        for (var h = 5; h < 8; h++) RoomLight.golden,
        for (var h = 8; h < 16; h++) RoomLight.day,
        for (var h = 16; h < 19; h++) RoomLight.golden,
        for (var h = 19; h < 21; h++) RoomLight.dusk,
        for (var h = 21; h < 24; h++) RoomLight.night,
      ],
    );
    // The same all year, and always night in the dark appearance.
    expect(
      RoomLight.of(DateTime(2026, 6, 1, 20), Brightness.light),
      RoomLight.dusk,
    );
    for (var h = 0; h < 24; h++) {
      expect(
        RoomLight.of(DateTime(2026, 1, 1, h), Brightness.dark).dark,
        isTrue,
      );
    }
  });

  test('nothing about a person can reach the light or the day’s words', () {
    // Read as text: a new parameter here has to be argued for.
    final light = File(
      'lib/features/partner/room/room_light.dart',
    ).readAsStringSync();
    expect(
      light,
      contains('static RoomLight of(DateTime now, Brightness appearance)'),
    );
    final edition = File(
      'lib/features/partner/room/room_edition.dart',
    ).readAsStringSync();
    expect(edition, contains('factory RoomEdition.of(DateTime day)'));
    for (final file in Directory('lib/features/partner/room').listSync()) {
      final text = File(file.path).readAsStringSync();
      for (final inside in [
        'partner_day.dart',
        'partner_link.dart',
        'partner_share_code.dart',
        'partner_live_controller.dart',
        'features/tracking',
      ]) {
        expect(text, isNot(contains(inside)), reason: file.path);
      }
    }
  });

  test('an open page hears of a new hour without a timer', () {
    var now = DateTime(2026, 12, 27, 18, 59);
    final container = ProviderContainer(
      overrides: [clockProvider.overrideWithValue(() => now)],
    );
    addTearDown(container.dispose);
    expect(container.read(roomHourProvider).hour, 18);
    now = DateTime(2026, 12, 27, 19, 1);
    expect(container.read(roomHourProvider).hour, 18);
    container.read(roomHourProvider.notifier).refresh();
    expect(container.read(roomHourProvider).hour, 19);
  });

  test('words can be read on every sky and every wall', () {
    for (final light in RoomLight.values) {
      final p = RoomPalette.of(light);
      // Words end above half height.
      for (final sky in p.sky.take(2)) {
        expect(
          _contrast(p.skyInk, sky),
          greaterThanOrEqualTo(4.5),
          reason: '$light, sky $sky',
        );
      }
      final art = jsonDecode(
        File('assets/room/manifest.json').readAsStringSync(),
      );
      final rendered = RoomArt.read(art).rooms['today']?.footOf(light);
      for (final wall in [...p.wall, ?rendered]) {
        expect(
          _contrast(p.ink, wall),
          greaterThanOrEqualTo(4.5),
          reason: '$light, wall $wall',
        );
        expect(
          _contrast(p.muted, wall),
          greaterThanOrEqualTo(4.5),
          reason: '$light, small words on $wall',
        );
      }
    }
  });

  test('a manifest is read entry by entry, and anything may be missing', () {
    for (final odd in [
      null,
      4,
      [],
      {},
      {'rooms': 3, 'objects': []},
    ]) {
      expect(RoomArt.read(odd).rooms, isEmpty);
      expect(RoomArt.read(odd).things, isEmpty);
    }
    final art = RoomArt.read({
      'rooms': {
        'today': {
          'size': [1236, 1860],
          'scale': 3,
          'window': {
            'centre': [618, 725],
            'glass': 402,
            'frame': 483,
          },
          'feet': [1317, 1380],
          'foot': {'day': '#E5D7C3'},
          'layers': [
            {'name': 'wall', 'file': 'w_{light}.webp', 'z': 6},
            {'name': 'late', 'file': 'x.webp', 'ready': false},
            {
              'name': 'sky',
              'files': {'day': 'd.webp', 'night': 'n.webp'},
              'z': 0,
            },
            'nonsense',
          ],
        },
        'us': {
          'size': [10, 10],
          'layers': [
            {'file': 'a.webp'},
          ],
          'ready': false,
        },
      },
      'objects': {
        'heat': {
          'size': [460, 580],
          'scale': 5,
          'anchor': [230, 560],
          'files': {'day': 'h.webp', 'night_lit': 'l.webp', 'night': 'n.webp'},
          'shadow': {
            'file': 's.webp',
            'rect': [-10, 60, 120, 40],
            'opacity': {'night': .8},
          },
          'steams': [
            [20, 10, 8],
            [60, 12, 8],
          ],
        },
        'food': {'size': 'big', 'files': {}},
        'walk': {
          'size': [10, 10],
          'files': {'day': 'w.webp'},
          'ready': false,
        },
      },
    });
    final today = art.rooms['today']!;
    expect(art.rooms.keys, ['today']);
    expect([for (final l in today.layers) l.name], ['sky', 'wall']);
    expect(today.frame.size, const Size(412, 620));
    expect(today.frame.back, 439);
    expect(today.footOf(RoomLight.day), const Color(0xFFE5D7C3));
    expect(today.footOf(RoomLight.night), isNull);
    expect(
      today.layer('wall')!.files.of(RoomLight.dusk),
      'assets/room/w_dusk.webp',
    );
    // A light that was not rendered borrows the nearest one.
    expect(
      today.layer('sky')!.files.of(RoomLight.golden),
      'assets/room/d.webp',
    );
    expect(art.things.keys, ['heat']);
    final heat = art.things['heat']!;
    expect(heat.size, const Size(92, 116));
    expect(heat.files.of(RoomLight.night, lit: true), endsWith('l.webp'));
    expect(heat.files.of(RoomLight.night), endsWith('n.webp'));
    expect(heat.shadow!.of(RoomLight.day), endsWith('s.webp'));
  });

  test('every file the shipped manifest names is there, under 6 MB', () {
    final manifest = jsonDecode(
      File('assets/room/manifest.json').readAsStringSync(),
    );
    final art = RoomArt.read(manifest);
    // Us is an evening room and the lake has no day: each says its lights.
    bool lit(String room, RoomLight light) =>
        ((manifest as Map)['rooms'][room]['light'] as List?)?.contains(
          light.name,
        ) ??
        true;
    final files = <String>{
      for (final MapEntry(key: name, value: room) in art.rooms.entries)
        for (final layer in room.layers)
          for (final light in RoomLight.values)
            if (lit(name, light)) ?layer.files.of(light),
      for (final thing in art.things.values)
        for (final light in RoomLight.values) ...[
          ?thing.files.of(light, lit: light.lit),
          ?thing.shadow?.of(light),
        ],
    };
    var total = 0;
    for (final file in files) {
      expect(File(file).existsSync(), isTrue, reason: file);
      total += File(file).lengthSync();
    }
    expect(total, lessThan(6300000));
  });

  test('every offer has a thing of its own, with a name', () {
    final ids = {for (final o in partnerOffers) RoomItem.offer(o).id};
    expect(ids, hasLength(partnerOffers.length));
    for (final o in partnerOffers) {
      expect(RoomItem.offer(o).name, isNotEmpty);
    }
  });

  test('the day’s question changes with the date and fits a window', () {
    final first = RoomEdition.of(DateTime(2026, 12, 27));
    expect(
      first.question(),
      RoomEdition.of(DateTime(2026, 12, 27, 23)).question(),
    );
    expect(
      first.question(1),
      RoomEdition.of(DateTime(2026, 12, 28)).question(),
    );
    expect(RoomEdition.questions.length, greaterThan(14));
    expect(RoomEdition.askAt(DateTime(2026, 1, 1, 8)), 'To ask at breakfast');
    expect(RoomEdition.askAt(DateTime(2026, 1, 1, 23)), 'To ask before bed');
  });

  test('a scene falls asleep by itself, and its flame never flashes', () {
    final wake = RoomWake()..poke(RoomWake.afterOpen);
    final flame = RoomFlame();
    var low = 9.0, high = 0.0, seconds = 0.0;
    while (!wake.asleep && seconds < 30) {
      wake.step(roomStep);
      flame.step(roomStep * wake.rate, wake.t);
      low = low < flame.light ? low : flame.light;
      high = high > flame.light ? high : flame.light;
      seconds += roomStep;
    }
    expect(seconds, inInclusiveRange(6, 12));
    expect(high - low, lessThan(.12));
    // A push of air bends it and it comes back.
    flame.blow(40);
    for (var i = 0; i < 60; i++) {
      flame.step(roomStep, 1);
    }
    expect(flame.lean.abs(), greaterThan(3));
    for (var i = 0; i < 240 * 5; i++) {
      flame.step(roomStep, 1);
    }
    expect(flame.lean.abs(), lessThan(3));
  });
}
