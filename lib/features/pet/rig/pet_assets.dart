import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';

import '../pet_models.dart';
import 'pet_rig_engine.dart';

/// One character ready to draw: its rig and the clay it is cut from.
class PetAssets {
  PetAssets(this.rig, this.atlas);

  final PetRig rig;
  final ui.Image atlas;

  static const _dir = 'assets/pets/rig';
  static final _loading = <PetType, Future<PetAssets>>{};
  static final _ready = <PetType, PetAssets>{};

  /// Already loaded, or null.
  static PetAssets? ready(PetType type) => _ready[type];

  /// Loads once and keeps it: about 5 MB for each character shown. A failure
  /// is not kept, so trying again can work.
  static Future<PetAssets> load(PetType type, {AssetBundle? bundle}) =>
      _loading.putIfAbsent(type, () async {
        final from = bundle ?? rootBundle;
        try {
          final json = await from.loadString('$_dir/${type.asset}.json');
          final bytes = await from.load('$_dir/${type.asset}.webp');
          final codec = await ui.instantiateImageCodec(
            bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
          );
          final frame = await codec.getNextFrame();
          codec.dispose();
          return _ready[type] = PetAssets(
            PetRig.fromJson(jsonDecode(json) as Map<String, dynamic>),
            frame.image,
          );
        } catch (_) {
          _loading.remove(type);
          rethrow;
        }
      });
}
