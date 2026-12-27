// Education library and reader, after the December 2026 content review.
// Skipped unless run with --dart-define=SHOTS=true; writes build/shots/edu-*.
import 'package:cyclecare/features/education/education_screen.dart';
import 'package:flutter_test/flutter_test.dart';

import 'shot_harness.dart';

void main() {
  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';
    testShot('education library $mode', (tester) async {
      await pumpShotApp(
        tester,
        route: '/education',
        dark: dark,
        height: 2400,
        prefs: {
          ...ShotSeed.typical(),
          'cyclecare.education_read.v1': ['cycle-phases', 'bloating-fluid'],
        },
      );
      await captureShot(tester, 'edu-library-$mode');
      expect(tester.takeException(), isNull);
    });
    testShot('education, opened from a shelf $mode', (tester) async {
      await pumpShotScreen(
        tester,
        const EducationScreen(
          title: 'Fertility',
          categories: {
            ArticleCategory.fertility,
            ArticleCategory.contraception,
          },
        ),
        dark: dark,
      );
      await captureShot(tester, 'edu-shelf-$mode');
      expect(tester.takeException(), isNull);
    });
    for (final id in ['menopause-hrt', 'normal-period']) {
      testShot('education reader $id $mode', (tester) async {
        await pumpShotScreen(
          tester,
          ArticleReaderScreen(
            article: kArticles.firstWhere((a) => a.id == id),
          ),
          dark: dark,
          height: 3400,
        );
        await captureShot(tester, 'edu-reader-$id-$mode');
        expect(tester.takeException(), isNull);
      });
    }
  }
  testShot('education library compact large text', (tester) async {
    // Pumped directly: going through the router renders Home first, and
    // Home's own large-text layout is covered by its own shots.
    await pumpShotScreen(
      tester,
      const EducationScreen(),
      width: 320,
      height: 2400,
      textScale: 2,
    );
    await captureShot(tester, 'edu-library-320-large');
    expect(tester.takeException(), isNull);
  });
  testShot('education reader compact large text', (tester) async {
    await pumpShotScreen(
      tester,
      ArticleReaderScreen(
        article: kArticles.firstWhere((a) => a.id == 'early-pregnancy'),
      ),
      width: 320,
      height: 4200,
      textScale: 2,
    );
    await captureShot(tester, 'edu-reader-320-large');
    expect(tester.takeException(), isNull);
  });
}
