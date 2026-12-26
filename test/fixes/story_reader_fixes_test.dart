// Review 3.1, findings 21, 23 and 25, in the story reader:
// 21: a turned page opens at its top, not where the last one was left.
// 23: a pull to close can be taken back by moving the finger up again.
// 25: while the reader covers the screen, the page under it is not drawn.

import 'package:cyclecare/core/router/app_router.dart';
import 'package:cyclecare/features/stories/presentation/story_reader.dart';
import 'package:cyclecare/features/tracking/presentation/home_screen.dart';
import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shots/shot_harness.dart';

void main() {
  Finder key(String value) => find.byKey(ValueKey(value));

  Future<void> open(
    WidgetTester tester, {
    double width = 390,
    double height = 800,
    double textScale = 1,
  }) async {
    await tester.runAsync(loadShotFonts);
    await pumpShotApp(
      tester,
      route: AppRoutes.home,
      width: width,
      height: 1200,
      textScale: 1,
    );
    await tester.tap(key('story-bloating'));
    await settleShot(tester);
    expect(find.byType(StoryReader), findsOneWidget);
    if (height != 1200 || textScale != 1) {
      tester.view.physicalSize =
          Size(width, height) * tester.view.devicePixelRatio;
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      await settleShot(tester);
    }
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 6));
    });
  }

  ScrollPosition position(WidgetTester tester) => tester
      .state<ScrollableState>(
        find.descendant(
          of: key('story-page'),
          matching: find.byType(Scrollable),
        ),
      )
      .position;

  testWidgets('21: a page turned after scrolling opens at its top', (
    tester,
  ) async {
    await open(tester, width: 360, height: 800, textScale: 2);
    final scroll = position(tester);
    expect(scroll.maxScrollExtent, greaterThan(100));
    scroll.jumpTo(scroll.maxScrollExtent);
    await tester.pump();
    final size = tester.getSize(key('story-page'));
    final at = tester.getTopLeft(key('story-page'));
    await tester.tapAt(at + Offset(size.width - 20, size.height / 2));
    await settleShot(tester);
    expect(find.text('See a doctor if'), findsOneWidget);
    expect(position(tester).pixels, 0);
  });

  testWidgets('23: a pull taken back up does not close', (tester) async {
    // Large text: the words scroll further than the pull went.
    await open(tester, width: 360, height: 640, textScale: 2);
    expect(position(tester).maxScrollExtent, greaterThan(200));
    var ms = 0;
    Duration at() => Duration(milliseconds: ms += 16);
    final finger = await tester.startGesture(
      tester.getCenter(key('story-page')),
    );
    for (var i = 0; i < 15; i++) {
      await finger.moveBy(const Offset(0, 10), timeStamp: at());
      await tester.pump(const Duration(milliseconds: 16));
    }
    for (var i = 0; i < 15; i++) {
      await finger.moveBy(const Offset(0, -10), timeStamp: at());
      await tester.pump(const Duration(milliseconds: 16));
    }
    // Back where it started, words unscrolled, and no fling.
    await tester.pump(const Duration(milliseconds: 200));
    await finger.up(timeStamp: at() + const Duration(milliseconds: 200));
    await settleShot(tester);
    expect(find.byType(StoryReader), findsOneWidget);
    // Only the touch slop, which never moved the page, scrolled the words.
    expect(position(tester).pixels, lessThanOrEqualTo(kTouchSlop + 2));
  });

  testWidgets('23: lifting while moving up does not close', (tester) async {
    await open(tester, width: 360, height: 640);
    var ms = 0;
    Duration at() => Duration(milliseconds: ms += 16);
    final finger = await tester.startGesture(
      tester.getCenter(key('story-page')),
    );
    for (var i = 0; i < 20; i++) {
      await finger.moveBy(const Offset(0, 10), timeStamp: at());
      await tester.pump(const Duration(milliseconds: 16));
    }
    for (var i = 0; i < 3; i++) {
      await finger.moveBy(const Offset(0, -12), timeStamp: at());
      await tester.pump(const Duration(milliseconds: 16));
    }
    await finger.up(timeStamp: at());
    await settleShot(tester);
    expect(find.byType(StoryReader), findsOneWidget);
  });

  testWidgets('23: a long pull still closes', (tester) async {
    await open(tester, width: 360, height: 640);
    await tester.drag(key('story-page'), const Offset(0, 320));
    await settleShot(tester);
    expect(find.byType(StoryReader), findsNothing);
  });

  testWidgets('25: Home is not drawn under the open reader, and is again '
      'while it is pulled', (tester) async {
    await open(tester, height: 1200);
    expect(find.byType(HomeScreen), findsNothing);
    expect(find.byType(HomeScreen, skipOffstage: false), findsOneWidget);
    final finger = await tester.startGesture(
      tester.getCenter(key('story-page')),
    );
    for (var i = 0; i < 6; i++) {
      await finger.moveBy(const Offset(0, 12));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(find.byType(HomeScreen), findsOneWidget);
    for (var i = 0; i < 6; i++) {
      await finger.moveBy(const Offset(0, -12));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await finger.up();
    await settleShot(tester);
    expect(find.byType(StoryReader), findsOneWidget);
    expect(find.byType(HomeScreen), findsNothing);
    await tester.tap(key('story-close'));
    await settleShot(tester);
    expect(find.byType(HomeScreen), findsOneWidget);
  });
}
