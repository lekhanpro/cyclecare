import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:cyclecare/features/pet/domain/found_things.dart';
import 'package:cyclecare/features/pet/domain/garden.dart';
import 'package:cyclecare/features/pet/pet_models.dart';
import 'package:cyclecare/features/pet/rig/pet_assets.dart';
import 'package:cyclecare/features/pet/rig/pet_painter.dart';
import 'package:cyclecare/features/pet/rig/pet_rig_engine.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// What one frame of a companion costs on the UI thread: simulating, bending
/// and recording it. Debug code on the test machine, so the limit only catches
/// something going badly wrong. A phone has to be profiled on its own.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final type in PetType.values) {
    test('a frame of ${type.defaultName} fits its budget', () async {
      final bytes = File(
        'assets/pets/rig/${type.asset}.webp',
      ).readAsBytesSync();
      final codec = await ui.instantiateImageCodec(bytes);
      final atlas = (await codec.getNextFrame()).image;
      final rig = PetRig.fromJson(
        jsonDecode(
              File('assets/pets/rig/${type.asset}.json').readAsStringSync(),
            )
            as Map<String, dynamic>,
      );
      expect(rig.atlasW, atlas.width);
      expect(rig.atlasH, atlas.height);
      expect(rig.id, type.asset);

      final brain = PetBrain(rig, seed: 1);
      final deformer = PetDeformer(rig);
      final painter = PetPainter(
        assets: PetAssets(rig, atlas),
        deformer: deformer,
        brain: brain,
        frame: ChangeNotifier(),
        dark: false,
      );
      const size = Size(240, 240 / PetPainter.aspect);
      final micros = <int>[];
      final watch = Stopwatch()..start();
      for (var i = 0; i < 900; i++) {
        if (i == 300) brain.delight();
        if (i == 500) brain.pointerDown(rig.hx, rig.hy);
        if (i == 700) brain.pointerUp();
        final from = watch.elapsedMicroseconds;
        brain.update(1 / 60);
        deformer.apply(brain.pose);
        final recorder = ui.PictureRecorder();
        painter.paint(Canvas(recorder), size);
        recorder.endRecording().dispose();
        if (i >= 120) micros.add(watch.elapsedMicroseconds - from);
        for (final v in deformer.pos) {
          if (!v.isFinite) fail('a vertex left the page in frame $i');
        }
      }
      micros.sort();
      final median = micros[micros.length ~/ 2];
      final p95 = micros[(micros.length * .95).floor()];
      debugPrint(
        '${type.defaultName}: median $median us, '
        'p95 $p95 us, ${rig.vertexCount} vertices',
      );
      // The slowest frames here are the machine's, shared with other work.
      expect(median, lessThan(4000));
    });
  }

  test('every plant and found thing has its picture', () {
    final art =
        jsonDecode(File('assets/pets/garden/garden.json').readAsStringSync())
            as Map<String, dynamic>;
    final items = art['items'] as Map<String, dynamic>;
    for (final kind in PlantKind.values) {
      for (var stage = 1; stage <= 3; stage++) {
        expect(items, contains('${kind.art}_$stage'));
      }
    }
    for (final thing in foundThings) {
      expect(items, contains(thing.id));
    }
    for (final atlas in (art['atlases'] as Map<String, dynamic>).values) {
      expect(
        File('assets/pets/garden/${(atlas as Map)['file']}').existsSync(),
        isTrue,
      );
    }
  });

  test('at rest it is the original artwork, vertex for vertex', () {
    for (final type in PetType.values) {
      final rig = PetRig.fromJson(
        jsonDecode(
              File('assets/pets/rig/${type.asset}.json').readAsStringSync(),
            )
            as Map<String, dynamic>,
      );
      final deformer = PetDeformer(rig)..apply(PetPose());
      final skip = rig.eyes.first.start;
      for (var i = 0; i < rig.vertexCount; i++) {
        // The eyes and mouth sit on the head's own small frame.
        if (i >= skip && i < rig.mouthStart + 2 * (PetRig.mouthCols + 1)) {
          continue;
        }
        expect(deformer.pos[2 * i], closeTo(rig.rest[2 * i], .6));
        expect(deformer.pos[2 * i + 1], closeTo(rig.rest[2 * i + 1], .6));
      }
    }
  });
}
