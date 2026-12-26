// The drawn pictures, and the story reader. Layout evidence only.
//
//   flutter test --dart-define=SHOTS=true test/shots/stories_shots_test.dart
import 'package:cyclecare/core/router/app_router.dart';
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
    testShot('reader ${dark ? 'dark' : 'light'}', (tester) async {
      await pumpShotApp(tester, route: AppRoutes.home, dark: dark);
      for (final (id, pages) in const [('day', 2), ('bloating', 3)]) {
        await tester.tap(find.byKey(ValueKey('story-$id')));
        await settleShot(tester);
        for (var i = 1; i <= pages; i++) {
          await captureShot(
            tester,
            'story-$id-$i-${dark ? 'dark' : 'light'}',
          );
          if (i < pages) await tester.tapAt(const Offset(330, 600));
          await settleShot(tester);
        }
        await tester.tap(find.byKey(const ValueKey('story-close')));
        await settleShot(tester);
      }
      await captureShot(tester, 'story-read-${dark ? 'dark' : 'light'}');
      expect(tester.takeException(), isNull);
    });
  }

  testShot('reader at 320 and 200 percent', (tester) async {
    await pumpShotApp(
      tester,
      route: AppRoutes.home,
      width: 320,
      height: 760,
      textScale: 2,
    );
    final card = find.byKey(const ValueKey('story-day'));
    final page = tester
        .state<ScrollableState>(
          find
              .byWidgetPredicate(
                (w) => w is Scrollable && w.axis == Axis.vertical,
              )
              .first,
        )
        .position;
    for (var at = 300.0; card.evaluate().isEmpty; at += 200) {
      page.jumpTo(at);
      await tester.pump();
    }
    await Scrollable.ensureVisible(tester.element(card), alignment: 0.5);
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('story-day')));
    await settleShot(tester);
    await captureShot(tester, 'story-320-large');
    expect(tester.takeException(), isNull);
  });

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
