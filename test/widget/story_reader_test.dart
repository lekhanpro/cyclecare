import 'package:cyclecare/core/router/app_router.dart';
import 'package:cyclecare/features/education/education_screen.dart';
import 'package:cyclecare/features/stories/presentation/story_reader.dart';
import 'package:cyclecare/widgets/rail.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shots/shot_harness.dart';

void main() {
  Finder key(String value) => find.byKey(ValueKey(value));

  Future<void> open(WidgetTester tester, {double textScale = 1}) async {
    await tester.runAsync(loadShotFonts);
    await pumpShotApp(
      tester,
      route: AppRoutes.home,
      height: 1200,
      textScale: textScale,
    );
    await tester.tap(key('story-bloating'));
    await settleShot(tester);
    expect(find.byType(StoryReader), findsOneWidget);
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 6));
  }

  testWidgets('taps on the sides turn pages, and nothing turns by itself', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('What can help'), findsOneWidget);
    await tester.pump(const Duration(seconds: 30));
    expect(find.text('What can help'), findsOneWidget);
    final semantics = tester.ensureSemantics();
    await tester.pump();
    expect(find.bySemanticsLabel('Page 1 of 3'), findsOneWidget);
    semantics.dispose();

    await tester.tapAt(const Offset(340, 700));
    await settleShot(tester);
    expect(find.text('See a doctor if'), findsOneWidget);
    await tester.tapAt(const Offset(40, 700));
    await settleShot(tester);
    expect(find.text('What can help'), findsOneWidget);
    // Back on the first page stays there.
    await tester.tapAt(const Offset(40, 700));
    await settleShot(tester);
    expect(find.byType(StoryReader), findsOneWidget);
    await close(tester);
  });

  testWidgets('the last page has the warning and leads to the article', (
    tester,
  ) async {
    await open(tester);
    for (var i = 0; i < 2; i++) {
      await tester.tapAt(const Offset(340, 700));
      await settleShot(tester);
    }
    expect(find.text('When to get help'), findsOneWidget);
    expect(find.textContaining('emergency'), findsOneWidget);
    await tester.tap(key('story-more'));
    await settleShot(tester);
    expect(find.byType(StoryReader), findsNothing);
    expect(find.byType(ArticleReaderScreen), findsOneWidget);
    await close(tester);
  });

  testWidgets('a pull down closes it, a short one does not', (tester) async {
    await open(tester);
    await tester.drag(key('story-page'), const Offset(0, 60));
    await settleShot(tester);
    expect(find.byType(StoryReader), findsOneWidget);
    await tester.drag(key('story-page'), const Offset(0, 320));
    await settleShot(tester);
    expect(find.byType(StoryReader), findsNothing);
    // Read for today: a tick, no count.
    expect(tester.widget<PictureCard>(key('story-bloating')).done, isTrue);
    expect(tester.widget<PictureCard>(key('story-day')).done, isFalse);
    await close(tester);
  });

  testWidgets('a screen reader gets plain buttons', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(accessibleNavigation: true);
    await tester.runAsync(loadShotFonts);
    await pumpShotApp(tester, route: AppRoutes.home, height: 1200);
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(accessibleNavigation: true);
    await settleShot(tester);
    await tester.tap(key('story-bloating'));
    await settleShot(tester);
    await tester.tap(find.text('Next'));
    await settleShot(tester);
    await tester.tap(find.text('Next'));
    await settleShot(tester);
    await tester.tap(find.text('Done'));
    await settleShot(tester);
    expect(find.byType(StoryReader), findsNothing);
    await close(tester);
  });

  testWidgets('long pages scroll at 320 points and 200% text', (tester) async {
    await tester.runAsync(loadShotFonts);
    await pumpShotApp(
      tester,
      route: AppRoutes.home,
      width: 320,
      height: 1500,
      textScale: 2,
    );
    await tester.tap(key('story-day'));
    await settleShot(tester);
    await tester.drag(key('story-page'), const Offset(0, -300));
    await settleShot(tester);
    expect(find.byType(StoryReader), findsOneWidget);
    expect(tester.takeException(), isNull);
    await close(tester);
  });
}
