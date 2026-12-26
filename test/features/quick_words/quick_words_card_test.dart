import 'package:cyclecare/features/quick_words/quick_words.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../shots/shot_harness.dart';

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(QuickWordsScreen)));

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await settleShot(tester, frames: 6);
}

Future<void> _finish(WidgetTester tester) async {
  expect(tester.takeException(), isNull);
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 5));
}

void main() {
  testWidgets('type, take one out, save, undo', (tester) async {
    await pumpShotScreen(
      tester,
      const QuickWordsScreen(),
      prefs: ShotSeed.empty(),
      height: 2200,
    );
    final container = _container(tester);
    DailyLog? day() => container
        .read(cycleTrackerControllerProvider)
        .requireValue
        .logFor(ShotSeed.today);

    await tester.enterText(
      find.byKey(const ValueKey('quick-words-field')),
      'bad cramps since morning, sad, slept 6 hours, took ibuprofen, '
      'went to the market',
    );
    await settleShot(tester, frames: 4);
    expect(find.text('Cramps'), findsOneWidget);
    expect(find.text('Sad'), findsOneWidget);
    expect(find.text('Ibuprofen'), findsOneWidget);
    expect(find.text('Not understood'), findsOneWidget);
    expect(find.text('"went to the market"'), findsOneWidget);

    // Sad is taken out; the market goes into the note.
    await _tap(tester, find.byKey(const ValueKey('quick-entry-mood|Sad')));
    await _tap(tester, find.byKey(const ValueKey('quick-words-keep-note')));
    expect(find.text('Save 4 entries'), findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('quick-words-save')));

    final saved = day()!;
    expect(saved.symptoms, ['Cramps']);
    expect(saved.symptomLevels, {'Cramps': 3});
    expect(saved.moods, isEmpty);
    expect(saved.sleepHours, 6);
    expect(saved.medicineName, 'Ibuprofen');
    expect(saved.notes, 'went to the market');
    expect(find.textContaining('4 entries saved for today'), findsOneWidget);

    await _tap(tester, find.text('Undo'));
    expect(day(), isNull);
    await _finish(tester);
  });

  testWidgets('urgent words lead to the advice, and saving waits for a day', (
    tester,
  ) async {
    await pumpShotScreen(
      tester,
      const QuickWordsScreen(),
      prefs: ShotSeed.empty(),
      height: 2200,
    );
    await tester.enterText(
      find.byKey(const ValueKey('quick-words-field')),
      'soaking a pad every hour, tomorrow cramps',
    );
    await settleShot(tester, frames: 4);
    expect(find.text('Very heavy bleeding can need help'), findsOneWidget);
    expect(find.text('Get help'), findsOneWidget);
    expect(
      find.text('Only today or an earlier day can be recorded.'),
      findsOneWidget,
    );
    final save = tester.widget<GlassButton>(
      find.byKey(const ValueKey('quick-words-save')),
    );
    expect(save.onPressed, isNull);
    await _finish(tester);
  });

  testWidgets('fits 320 wide at 200 percent, dark', (tester) async {
    await pumpShotScreen(
      tester,
      const QuickWordsScreen(),
      width: 320,
      height: 2400,
      textScale: 2,
      dark: true,
    );
    await tester.enterText(
      find.byKey(const ValueKey('quick-words-field')),
      'yesterday really bad cramps, heavy flow, 6 glasses of water, temp '
      '97.8 F, went to the market',
    );
    await settleShot(tester, frames: 4);
    expect(tester.takeException(), isNull);
    await _finish(tester);
  });
}
