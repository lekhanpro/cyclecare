import 'package:cyclecare/core/theme/app_theme.dart';
import 'package:cyclecare/features/pregnancy/pregnancy_content.dart';
import 'package:cyclecare/features/pregnancy/presentation/week_guide.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pump(
    WidgetTester tester, {
    int week = 24,
    double scale = 1,
    double width = 390,
    bool reduced = true,
  }) async {
    tester.view.physicalSize = Size(width, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(const Color(0xff79516a)),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(scale),
            disableAnimations: reduced,
          ),
          child: child!,
        ),
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                WeekGuide(currentWeek: week),
                const Text('After the guide'),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  void expectWeek(WidgetTester tester, int week) {
    final entry = PregnancyContent.forWeek(week);
    expect(find.text(entry.babyUpdate), findsOneWidget);
    expect(find.text(entry.bodyUpdate), findsOneWidget);
    expect(find.text(entry.tip), findsOneWidget);
    if (entry.callNote != null) {
      expect(find.text(entry.callNote!), findsOneWidget);
    }
  }

  for (final scale in [1.0, 2.0]) {
    testWidgets('the whole week is in sight without a tap, $scale x text', (
      tester,
    ) async {
      await pump(tester, scale: scale, width: scale == 1 ? 390 : 320);
      expectWeek(tester, 24);
      expect(find.byType(ExpansionTile), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('when to call comes first, then the picture with its length', (
    tester,
  ) async {
    for (final entry in PregnancyContent.weeks) {
      await pump(tester, week: entry.week);
      final baby = tester.getTopLeft(find.text('Your baby')).dy;
      final picture = find.byKey(const ValueKey('week-picture'));
      final size = PregnancyContent.sizeFor(entry.week);
      if (size == null) {
        expect(picture, findsNothing);
      } else {
        expect(tester.getTopLeft(picture).dy, lessThan(baby));
        expect(find.text(size.lengthLabel), findsOneWidget);
        expect(find.text(size.measuredLabel), findsOneWidget);
      }
      if (entry.callNote == null) continue;
      final call = tester.getTopLeft(find.text('When this needs a call')).dy;
      expect(call, lessThan(baby));
      if (size != null) {
        expect(call, lessThan(tester.getTopLeft(picture).dy));
      }
    }
  });

  for (final reduced in [false, true]) {
    testWidgets('chips and swipes stay on one week, reduced: $reduced', (
      tester,
    ) async {
      await pump(tester, reduced: reduced);
      final page = find.text('Your body');
      await tester.fling(page, const Offset(-250, 0), 1200);
      await tester.pumpAndSettle();
      expectWeek(tester, 25);
      expect(find.text(PregnancyContent.forWeek(24).tip), findsNothing);
      expect(find.text('Week 25'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('week-chip-27')));
      await tester.pumpAndSettle();
      expectWeek(tester, 27);
      // Centred again, so the next weeks are one tap away.
      expect(
        tester.getCenter(find.byKey(const ValueKey('week-chip-27'))).dx,
        closeTo(195, 2),
      );
      await tester.fling(page, const Offset(250, 0), 1200);
      await tester.pumpAndSettle();
      expectWeek(tester, 26);

      await tester.tap(find.text('Back to now'));
      await tester.pumpAndSettle();
      expectWeek(tester, 24);
      expect(find.text('This week'), findsOneWidget);
    });
  }

  testWidgets('the height follows the finger and no page is built again', (
    tester,
  ) async {
    // Week 9 has a note about calling, week 8 has none: two heights.
    await pump(tester, week: 8, reduced: false);
    final short = tester.getSize(find.byType(WeekPage)).height;
    double after() => tester.getTopLeft(find.text('After the guide')).dy;
    final before = after();
    var builds = 0;
    debugOnRebuildDirtyWidget = (element, _) {
      if (element.widget is WeekPage) builds++;
    };
    addTearDown(() => debugOnRebuildDirtyWidget = null);
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('Your body')),
    );
    await gesture.moveBy(const Offset(-40, 0));
    await tester.pump();
    await gesture.moveBy(const Offset(-60, 0));
    await tester.pump();
    expect(find.byType(WeekPage), findsNWidgets(2));
    builds = 0;
    final middle = after();
    expect(middle, greaterThan(before));
    await gesture.moveBy(const Offset(-20, 0));
    await tester.pump();
    expect(after(), greaterThan(middle));
    expect(builds, 0);
    debugOnRebuildDirtyWidget = null;
    await gesture.moveBy(const Offset(-100, 0));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.byType(WeekPage), findsOneWidget);
    final tall = tester.getSize(find.byType(WeekPage)).height;
    expect(after() - before, closeTo(tall - short, 0.01));
  });

  testWidgets('before week 4 and past the end nothing is empty', (
    tester,
  ) async {
    await pump(tester, week: 2);
    expect(find.text('Weekly guides start at week 4'), findsOneWidget);
    expectWeek(tester, 4);
    await pump(tester, week: 42);
    expectWeek(tester, 41);
    await tester.fling(find.text('Your body'), const Offset(-250, 0), 1200);
    await tester.pumpAndSettle();
    expectWeek(tester, 41);
  });
}
