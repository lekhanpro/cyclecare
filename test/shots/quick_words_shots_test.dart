// Tell CycleCare. Run with --dart-define=SHOTS=true; writes
// build/shots/quick-words-*.png.
import 'package:cyclecare/features/quick_words/quick_words.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'shot_harness.dart';

const _sentence =
    'bad cramps since morning, sad, heavy flow, slept 6 hours, took '
    'ibuprofen, 6 glasses of water, no headache, went to the market';

void main() {
  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';
    testShot('quick words $mode', (tester) async {
      await pumpShotScreen(
        tester,
        const QuickWordsScreen(),
        dark: dark,
        height: 1500,
      );
      await captureShot(tester, 'quick-words-empty-$mode');
      await tester.enterText(
        find.byKey(const ValueKey('quick-words-field')),
        _sentence,
      );
      await settleShot(tester, frames: 4);
      await captureShot(tester, 'quick-words-read-$mode');
      await tester.enterText(
        find.byKey(const ValueKey('quick-words-field')),
        'yesterday soaking a pad every hour and feeling faint',
      );
      await settleShot(tester, frames: 4);
      await captureShot(tester, 'quick-words-urgent-$mode');
    });
  }
  testShot('quick words 320 at 200 percent', (tester) async {
    await pumpShotScreen(
      tester,
      const QuickWordsScreen(),
      width: 320,
      height: 2600,
      textScale: 2,
    );
    await tester.enterText(
      find.byKey(const ValueKey('quick-words-field')),
      _sentence,
    );
    await settleShot(tester, frames: 4);
    await captureShot(tester, 'quick-words-320-200');
  });
}
