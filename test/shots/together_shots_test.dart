// Every page of Together, light, dark, and 320 wide with text at 200%.
// Run with --dart-define=SHOTS=true; writes build/shots/together-*.png.
import 'dart:convert';
import 'dart:math';

import 'package:cyclecare/core/providers/today_provider.dart';
import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/together/application/together_controller.dart';
import 'package:cyclecare/features/together/data/together_store.dart';
import 'package:cyclecare/features/together/domain/together_card.dart';
import 'package:cyclecare/features/together/domain/together_records.dart';
import 'package:cyclecare/features/together/presentation/cards_screen.dart';
import 'package:cyclecare/features/together/presentation/deck_screen.dart';
import 'package:cyclecare/features/together/presentation/evening_screen.dart';
import 'package:cyclecare/features/together/presentation/guess_screen.dart';
import 'package:cyclecare/features/together/presentation/hands_screen.dart';
import 'package:cyclecare/features/together/presentation/kept_screen.dart';
import 'package:cyclecare/features/together/presentation/listen_screen.dart';
import 'package:cyclecare/features/together/presentation/plans_screen.dart';
import 'package:cyclecare/features/together/presentation/time_for_two_screen.dart';
import 'package:cyclecare/features/together/presentation/together_section.dart';
import 'package:cyclecare/features/together/presentation/tonight_screen.dart';
import 'package:cyclecare/features/together/presentation/warmth_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'shot_harness.dart';

final _today = DateTime(2026, 12, 26);

Map<String, Object> _seed() => {
  ...ShotSeed.typical(),
  TogetherStore.storageKey: jsonEncode({
    'version': 1,
    ...TogetherStore.encode(
      TogetherRecords(
        since: DateTime(2023, 10, 14),
        kept: [
          KeptThing(
            id: 'l1',
            text: 'You laughed so hard at the soup song that we had to stop.',
            on: DateTime(2026, 12, 20),
          ),
          KeptThing(
            id: 'c1',
            text: 'What do I do that calms you?',
            cardId: 'closer/what-calms',
            on: DateTime(2026, 12, 12),
          ),
          KeptThing(
            id: 'c2',
            text: 'Which song takes you straight back to a time with me?',
            cardId: 'remember/straight-back',
            on: DateTime(2026, 11, 2),
          ),
        ],
        plans: [
          SharedPlan(
            id: 'p1',
            name: 'Night train to Lisbon',
            symbol: 'train',
            day: addCalendarDays(_today, 12),
          ),
          SharedPlan(
            id: 'p2',
            name: 'The day we met',
            symbol: 'flowers',
            day: DateTime(2023, 2, 3),
            yearly: true,
          ),
          const SharedPlan(
            id: 'p3',
            name: 'Learn to make dumplings',
            symbol: 'pot',
          ),
        ],
        ownCards: {
          CardDeck.easy: const [
            DeckCard('own1', 'Who gets the window seat, and why is it me?'),
          ],
        },
      ),
    ),
  }),
};

void main() {
  for (final (mode, dark, width, height, scale) in const [
    ('light', false, 390.0, 844.0, 1.0),
    ('dark', true, 390.0, 844.0, 1.0),
    ('320-large', false, 320.0, 640.0, 2.0),
  ]) {
    final large = scale > 1;
    Future<void> show(
      WidgetTester tester,
      Widget screen, {
      double? tall,
      Map<String, Object>? prefs,
      int dice = 4,
    }) async {
      // A fresh start, or the providers of the last screen would live on.
      await tester.pumpWidget(const SizedBox.shrink());
      await pumpShotScreen(
        tester,
        screen,
        dark: dark,
        width: width,
        height: tall == null ? height : (large ? tall * 2.4 : tall),
        textScale: scale,
        prefs: prefs ?? _seed(),
        overrides: [
          clockProvider.overrideWithValue(() => _today),
          togetherRandomProvider.overrideWithValue(Random(dice)),
        ],
      );
    }

    Future<void> snap(WidgetTester tester, String name) async {
      await settleShot(tester, frames: 6);
      await captureShot(tester, 'together-$name-$mode');
      expect(tester.takeException(), isNull);
    }

    Finder key(String name) => find.byKey(ValueKey('together-$name'));
    Future<void> tap(WidgetTester tester, String name) async {
      await tester.ensureVisible(key(name));
      await tester.pump();
      await tester.tap(key(name));
      await settleShot(tester, frames: 6);
    }

    testShot('home $mode', (tester) async {
      await show(tester, const TogetherScreen(name: 'Sam'), tall: 1060);
      await snap(tester, 'home');
      await show(
        tester,
        const TogetherScreen(key: ValueKey('empty')),
        tall: 1060,
        prefs: ShotSeed.typical(),
      );
      await snap(tester, 'home-empty');
    });

    testShot('time for two $mode', (tester) async {
      await show(tester, const TimeForTwoScreen(), tall: 960);
      await tap(tester, 'feel-cosy');
      await snap(tester, 'time');
    });

    testShot('evening $mode', (tester) async {
      await show(tester, const _Evening());
      await snap(tester, 'evening-1');
      await tap(tester, 'next');
      await snap(tester, 'evening-2');
      await tap(tester, 'next');
      await snap(tester, 'evening-3');
      await tap(tester, 'next');
      await snap(tester, 'evening-4');
      await tap(tester, 'next');
      await snap(tester, 'evening-end');
      await tap(tester, 'keep-line');
      await tester.enterText(find.byType(TextField), 'Beans by candlelight.');
      await snap(tester, 'evening-keep');
    });

    testShot('cards $mode', (tester) async {
      await show(tester, const CardsScreen(), tall: 900);
      await snap(tester, 'cards');
      for (final deck in CardDeck.values) {
        await show(tester, DeckScreen(key: ValueKey(deck), deck: deck));
        await snap(tester, 'deck-${deck.id}');
      }
      await tap(tester, 'heart');
      await tap(tester, 'turn');
      await snap(tester, 'deck-turned');
      await tap(tester, 'write-here');
      await snap(tester, 'deck-write');
    });

    testShot('guess $mode', (tester) async {
      await show(tester, const GuessScreen());
      await snap(tester, 'guess-start');
      await tap(tester, 'start');
      await tap(tester, 'pick-1');
      await snap(tester, 'guess-pick');
      await tap(tester, 'answer');
      await snap(tester, 'guess-cover');
      await tap(tester, 'have-phone');
      await tap(tester, 'both');
      await tap(tester, 'pick-0');
      await tap(tester, 'pick-2');
      await tap(tester, 'answer');
      await snap(tester, 'guess-open');
      await tap(tester, 'swap');
      for (var i = 0; i < 4; i++) {
        await tap(tester, 'pick-$i');
        await tap(tester, 'answer');
        await tap(tester, 'have-phone');
        await tap(tester, 'pick-$i');
        await tap(tester, 'answer');
        if (i == 0) await snap(tester, 'guess-same');
        await tap(tester, 'swap');
      }
      await snap(tester, 'guess-end');
    });

    testShot('tonight $mode', (tester) async {
      await show(tester, const TonightScreen());
      await snap(tester, 'tonight-start');
      await tap(tester, 'ideas');
      await snap(tester, 'tonight-idea');
      for (var i = 0; i < 8; i++) {
        await tap(tester, i < 5 ? 'yes' : 'no');
        if (i == 0) await snap(tester, 'tonight-idea-2');
      }
      await snap(tester, 'tonight-cover');
      await tap(tester, 'have-phone');
      for (var i = 0; i < 8; i++) {
        await tap(tester, i.isEven ? 'yes' : 'no');
      }
      await snap(tester, 'tonight-match');
      await tester.ensureVisible(find.text('Do it now').first);
      await tester.pump();
      await tester.tap(find.text('Do it now').first);
      await snap(tester, 'tonight-now');
      await show(tester, const TonightScreen(key: ValueKey('none')));
      await tap(tester, 'ideas');
      for (var i = 0; i < 8; i++) {
        await tap(tester, 'no');
      }
      await tap(tester, 'have-phone');
      for (var i = 0; i < 8; i++) {
        await tap(tester, 'yes');
      }
      await snap(tester, 'tonight-none');
    });

    testShot('plans $mode', (tester) async {
      await show(tester, const PlansScreen(), tall: 900);
      await snap(tester, 'plans');
      await tap(tester, 'add-plan');
      await snap(tester, 'plans-edit');
      await show(
        tester,
        const PlansScreen(key: ValueKey('empty')),
        prefs: ShotSeed.typical(),
      );
      await snap(tester, 'plans-empty');
    });

    testShot('hands $mode', (tester) async {
      await show(tester, const HandsScreen());
      await snap(tester, 'hands-start');
      final one = await tester.startGesture(
        tester.getCenter(key('circle-0')),
        pointer: 1,
      );
      final two = await tester.startGesture(
        tester.getCenter(key('circle-1')),
        pointer: 2,
      );
      for (var i = 0; i < 35; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await captureShot(tester, 'together-hands-breath-$mode');
      for (var i = 0; i < 620; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await one.up();
      await two.up();
      await snap(tester, 'hands-end');
    });

    testShot('warmth and listening $mode', (tester) async {
      await show(tester, const WarmthScreen(), tall: 1900);
      await snap(tester, 'warmth');
      await show(tester, const ListenScreen(), tall: 900);
      await snap(tester, 'listen-start');
      await tap(tester, 'start');
      await snap(tester, 'listen-ask');
      await tap(tester, 'just-listen');
      await snap(tester, 'listen-talk');
    });

    testShot('kept $mode', (tester) async {
      await show(tester, const KeptScreen());
      await snap(tester, 'kept');
      await show(
        tester,
        const KeptScreen(key: ValueKey('empty')),
        prefs: ShotSeed.typical(),
      );
      await snap(tester, 'kept-empty');
    });
  }
}

/// An evening as the first page deals it, with the same dice each time.
class _Evening extends StatelessWidget {
  const _Evening();

  @override
  Widget build(BuildContext context) => EveningScreen(
    feel: EveningFeel.cosy,
    hand: [
      for (final (kind, text) in const [
        (
          EveningKind.guess,
          'Guess what I will say was the best part of today. Then ask me.',
        ),
        (
          EveningKind.talk,
          'Which photo of us was never taken, and should have been?',
        ),
        (EveningKind.act, 'Fetch one blanket. Share it badly.'),
        (
          EveningKind.hands,
          'Put the phone down between you. One thumb each on the two circles, '
              'for one minute.',
        ),
      ])
        EveningCard(
          kind == EveningKind.act ? 'do/one-blanket' : text,
          kind,
          text,
          const {EveningFeel.cosy},
          opensCircles: kind == EveningKind.hands,
        ),
    ],
  );
}
