// The drawn pictures, and the story reader. Layout evidence only.
//
//   flutter test --dart-define=SHOTS=true test/shots/stories_shots_test.dart
import 'package:cyclecare/core/theme/cyclecare_theme.dart';
import 'package:cyclecare/features/stories/domain/story.dart';
import 'package:cyclecare/features/stories/presentation/story_art.dart';
import 'package:cyclecare/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'shot_harness.dart';

const _tones = [
  AppTone.violet, AppTone.rose, AppTone.sage, AppTone.violet, AppTone.clay, //
  AppTone.blue, AppTone.honey, AppTone.honey, AppTone.blue, AppTone.teal,
  AppTone.honey, AppTone.violet, AppTone.blue, AppTone.teal, AppTone.clay,
  AppTone.sage, AppTone.peach, AppTone.sage, AppTone.teal, AppTone.rose,
  AppTone.rose, AppTone.honey, AppTone.magenta, AppTone.peach, AppTone.blue,
  AppTone.magenta, AppTone.teal, AppTone.sage,
];

void main() {
  for (final dark in [false, true]) {
    testShot('pictures ${dark ? 'dark' : 'light'}', (tester) async {
      await pumpShotScreen(
        tester,
        Scaffold(
          body: SafeArea(
            child: Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final art in StoryArt.values)
                  PictureCard(
                    eyebrow: 'Day 23',
                    title: art.name,
                    tone: _tones[art.index],
                    picture: StoryPicture(art: art, tone: _tones[art.index]),
                    onTap: () {},
                  ),
              ],
            ),
          ),
        ),
        dark: dark,
        width: 860,
        height: 980,
      );
      await captureShot(tester, 'story-art-${dark ? 'dark' : 'light'}');
      expect(tester.takeException(), isNull);
    });
  }
}
