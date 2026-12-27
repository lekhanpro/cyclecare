// The paper pictures of Together, in a card and in a wide header.
// Run with --dart-define=SHOTS=true; writes build/shots/together-art-*.png.
import 'package:cyclecare/core/theme/cyclecare_theme.dart';
import 'package:cyclecare/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'shot_harness.dart';

const _scenes = {
  ArtScene.twoMugs: AppTone.peach,
  ArtScene.cardFan: AppTone.magenta,
  ArtScene.hiddenCard: AppTone.honey,
  ArtScene.lightsOut: AppTone.blue,
  ArtScene.twoCircles: AppTone.teal,
  ArtScene.twoChairs: AppTone.clay,
  ArtScene.warmTowels: AppTone.peach,
  ArtScene.keepsakes: AppTone.magenta,
  ArtScene.dayMarked: AppTone.teal,
};

void main() {
  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';
    testShot('together art $mode', (tester) async {
      await pumpShotScreen(
        tester,
        Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(20),
            child: Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final MapEntry(key: scene, value: tone) in _scenes.entries)
                  PictureCard(
                    title: scene.name,
                    tone: tone,
                    picture: PaperArt(scene, tone: tone),
                    width: 148,
                    height: 184,
                    onTap: () {},
                  ),
                for (final scene in [
                  ArtScene.twoMugs,
                  ArtScene.lightsOut,
                  ArtScene.dayMarked,
                ])
                  SizedBox(
                    width: 342,
                    height: 150,
                    child: PaperArt(scene, tone: _scenes[scene]!),
                  ),
              ],
            ),
          ),
        ),
        dark: dark,
        width: 840,
        height: 780,
      );
      await captureShot(tester, 'together-art-$mode');
      expect(tester.takeException(), isNull);
    });
  }
}
