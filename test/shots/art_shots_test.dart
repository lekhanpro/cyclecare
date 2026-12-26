// Every paper picture in a card and in a wide header, light and dark.
// Run with --dart-define=SHOTS=true; writes build/shots/art-*.png.
import 'package:cyclecare/core/theme/cyclecare_theme.dart';
import 'package:cyclecare/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'shot_harness.dart';

void main() {
  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';
    testShot('paper art $mode', (tester) async {
      await pumpShotScreen(
        tester,
        Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(20),
            child: Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final (i, scene) in ArtScene.values.indexed)
                  PictureCard(
                    title: scene.name,
                    tone: AppTone.values[i % AppTone.values.length],
                    picture: PaperArt(
                      scene,
                      tone: AppTone.values[i % AppTone.values.length],
                    ),
                    onTap: () {},
                  ),
                for (final scene in [ArtScene.moonHills, ArtScene.teaCup])
                  SizedBox(
                    width: 342,
                    height: 190,
                    child: PaperArt(scene, tone: AppTone.violet),
                  ),
              ],
            ),
          ),
        ),
        dark: dark,
        width: 760,
        height: 1080,
      );
      await captureShot(tester, 'art-$mode');
      expect(tester.takeException(), isNull);
    });
  }
}
