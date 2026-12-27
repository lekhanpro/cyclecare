import 'dart:math';

import 'package:cyclecare/core/providers/today_provider.dart';
import 'package:cyclecare/core/router/app_router.dart';
import 'package:cyclecare/core/theme/cyclecare_theme.dart';
import 'package:cyclecare/features/together/application/together_controller.dart';
import 'package:cyclecare/features/together/data/evening_ideas.dart';
import 'package:cyclecare/features/together/data/together_store.dart';
import 'package:cyclecare/features/together/domain/evening_idea.dart';
import 'package:cyclecare/features/together/domain/together_card.dart';
import 'package:cyclecare/features/together/domain/together_records.dart';
import 'package:cyclecare/features/together/together.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

Finder _key(String name) => find.byKey(ValueKey('together-$name'));

void main() {
  late DateTime now;
  late GoRouter router;

  setUp(() => now = DateTime(2026, 12, 26, 20));

  Future<ProviderContainer> open(
    WidgetTester tester,
    String path, {
    Map<String, Object> prefs = const {},
    TogetherRecords? records,
    Size size = const Size(390, 844),
    double textScale = 1,
    bool reduced = false,
  }) async {
    SharedPreferences.setMockInitialValues(prefs);
    if (records != null) await const TogetherStore().save(records);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    router = GoRouter(
      initialLocation: path,
      routes: [
        GoRoute(
          path: '/',
          builder: (_, __) => const Scaffold(body: Text('start')),
        ),
        ...togetherRoutes,
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          clockProvider.overrideWithValue(() => now),
          togetherRandomProvider.overrideWithValue(Random(5)),
        ],
        child: MaterialApp.router(
          theme: AppTheme.light(const Color(0xFF7A3F58)),
          routerConfig: router,
          builder: (context, child) =>
              MotionScope(reduced: reduced, child: child!),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(
      tester.element(find.byType(Router<Object>)),
    );
  }

  Future<void> tap(WidgetTester tester, String name) async {
    // Long pages build what is far down only once it is near.
    for (var i = 0; i < 20 && _key(name).evaluate().isEmpty; i++) {
      await tester.drag(find.byType(ListView).last, const Offset(0, -200));
      await tester.pumpAndSettle();
    }
    await tester.ensureVisible(_key(name));
    await tester.pumpAndSettle();
    await tester.tap(_key(name));
    await tester.pumpAndSettle();
  }

  TogetherRecords read(ProviderContainer c) => c.read(togetherProvider).value!;

  group('the way in', () {
    testWidgets('shows Time for two, the rest, plans and kept', (tester) async {
      await open(tester, TogetherPaths.home);
      expect(find.text('Time for two'), findsOneWidget);
      expect(find.text('You two'), findsOneWidget);
      expect(find.text('Cards for two'), findsOneWidget);
      expect(find.text('Coming up'), findsOneWidget);
      expect(find.text('Pick a day'), findsOneWidget);
      expect(find.text('Kept'), findsOneWidget);
      await tester.tap(_key('go-time'));
      await tester.pumpAndSettle();
      expect(_key('deal'), findsOneWidget);
    });

    testWidgets('names the other person and the next day', (tester) async {
      await open(
        tester,
        TogetherPaths.home,
        records: TogetherRecords(
          plans: [
            for (final (i, d) in const [5, 12, 30].indexed)
              SharedPlan(
                id: '$i',
                name: 'Day $i',
                symbol: 'cake',
                day: DateTime(2026, 12, 26 + d),
              ),
          ],
        ),
      );
      router.go(TogetherPaths.home, extra: 'Sam');
      await tester.pumpAndSettle();
      expect(find.text('You and Sam'), findsOneWidget);
      expect(find.text('Coming up'), findsOneWidget);
      expect(find.textContaining('Day 0. '), findsOneWidget);
      expect(find.textContaining('Day 1'), findsNothing);
    });

    testWidgets('is not there in first period mode', (tester) async {
      await open(
        tester,
        TogetherPaths.home,
        prefs: {'cc.stages.first_period.v1': '{"version":1,"on":true}'},
      );
      expect(find.text('Time for two'), findsNothing);
      expect(find.text('Not part of the app right now'), findsOneWidget);
      router.go(TogetherPaths.tonight);
      await tester.pumpAndSettle();
      expect(_key('ideas'), findsNothing);
    });

    testWidgets('is not there for somebody under 18, and is at 18', (
      tester,
    ) async {
      Map<String, Object> born(int year) => {
        'cyclecare.preferences.v1':
            '{"onboardingCompleted":true,"profileBirthYear":$year}',
      };
      await open(tester, TogetherPaths.home, prefs: born(2009));
      expect(find.text('Time for two'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      await open(tester, TogetherPaths.home, prefs: born(2008));
      expect(find.text('Time for two'), findsOneWidget);
    });

    testWidgets(
      'opens through the app router for a partner who tracks nothing',
      (tester) async {
        SharedPreferences.setMockInitialValues({
          'cc.partner.start_as_partner': true,
        });
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(390, 844);
        addTearDown(tester.view.reset);
        final container = ProviderContainer();
        addTearDown(container.dispose);
        await container.read(cycleTrackerControllerProvider.future);
        final app = container.read(appRouterProvider);
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp.router(routerConfig: app),
          ),
        );
        await tester.pumpAndSettle();
        app.push(TogetherPaths.home);
        await tester.pumpAndSettle();
        expect(_key('go-time'), findsOneWidget);
      },
    );
  });

  group('Time for two', () {
    testWidgets('deals the cards, ends warmly, and stores nothing', (
      tester,
    ) async {
      await open(tester, TogetherPaths.home);
      await tester.tap(_key('go-time'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<GlassButton>(_key('deal')).onPressed,
        isNull,
        reason: 'no feel yet',
      );
      await tap(tester, 'length-10');
      await tap(tester, 'feel-quiet');
      await tap(tester, 'deal');
      for (var card = 1; card <= 3; card++) {
        expect(find.bySemanticsLabel('Card $card of 3'), findsOneWidget);
        // Once for each of the two, the far one upside down.
        expect(find.text('Finish'), findsNWidgets(2));
        expect(find.text('Skip'), findsNWidgets(2));
        // They weigh the same.
        expect(tester.getSize(_key('skip')), tester.getSize(_key('next')));
        await tap(tester, 'next');
      }
      expect(find.text('Keep a line about tonight'), findsOneWidget);
      await tap(tester, 'done');
      expect(_key('go-time'), findsOneWidget);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString(TogetherStore.storageKey), isNull);
    });

    testWidgets('Skip is the same step as Next, from either side', (
      tester,
    ) async {
      await open(tester, TogetherPaths.time);
      await tap(tester, 'feel-talk');
      await tap(tester, 'deal');
      String words() =>
          tester.widgetList<WholeWords>(find.byType(WholeWords)).last.text;
      final first = words();
      await tap(tester, 'skip');
      expect(words(), isNot(first));
      expect(find.bySemanticsLabel('Card 2 of 4'), findsOneWidget);
      // Both hands at once are one step.
      await tester.tap(_key('next'));
      await tester.tap(_key('far-next'));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Card 3 of 4'), findsOneWidget);
      // The other person's side does the same.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 450)),
      );
      await tap(tester, 'far-skip');
      expect(find.bySemanticsLabel('Card 4 of 4'), findsOneWidget);
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 450)),
      );
      await tap(tester, 'far-finish');
      expect(_key('done'), findsOneWidget);
    });

    testWidgets('Finish ends at once and asks nothing', (tester) async {
      await open(tester, TogetherPaths.time);
      await tap(tester, 'feel-laugh');
      await tap(tester, 'deal');
      await tap(tester, 'finish');
      expect(_key('done'), findsOneWidget);
      expect(find.textContaining('sure'), findsNothing);
      await tap(tester, 'done');
      // Opened by an address, so it goes to Together.
      expect(_key('go-time'), findsOneWidget);
    });

    testWidgets('a line about tonight is kept, and shown under Kept', (
      tester,
    ) async {
      final c = await open(tester, TogetherPaths.time);
      await tap(tester, 'feel-cosy');
      await tap(tester, 'deal');
      await tap(tester, 'finish');
      await tap(tester, 'keep-line');
      await tester.enterText(find.byType(TextField), 'Beans by candlelight.');
      await tester.pump();
      await tap(tester, 'save-line');
      expect(find.text('Kept, on this phone.'), findsOneWidget);
      expect(read(c).kept.single.text, 'Beans by candlelight.');
      router.go(TogetherPaths.kept);
      await tester.pumpAndSettle();
      expect(find.text('Beans by candlelight.'), findsOneWidget);
    });

    testWidgets('a push of the finger is Next as well', (tester) async {
      await open(tester, TogetherPaths.time);
      await tap(tester, 'feel-easy');
      await tap(tester, 'deal');
      await tester.fling(
        find.byType(WholeWords).last,
        const Offset(-260, 0),
        1200,
      );
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Card 2 of 4'), findsOneWidget);
      // A small one springs back.
      await tester.drag(find.byType(WholeWords).last, const Offset(-40, 0));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Card 2 of 4'), findsOneWidget);
    });
  });

  group('Cards for two', () {
    testWidgets('carries on where the deck was, and ends once', (tester) async {
      final all = deckCards[CardDeck.closer]!;
      final c = await open(
        tester,
        TogetherPaths.deck(CardDeck.closer),
        records: TogetherRecords(
          seen: {
            CardDeck.closer: [for (final card in all.skip(2)) card.id],
          },
        ),
      );
      expect(find.text(CardDeck.closer.line), findsOneWidget);
      await tap(tester, 'next');
      expect(find.text(CardDeck.closer.line), findsNothing);
      await tap(tester, 'next');
      expect(find.text('You have seen them all.'), findsOneWidget);
      expect(read(c).seen[CardDeck.closer], hasLength(all.length));
      await tap(tester, 'deck-again');
      expect(_key('next'), findsOneWidget);
      expect(read(c).seen[CardDeck.closer], isEmpty);
    });

    testWidgets('keep, turn, shuffle and write', (tester) async {
      final c = await open(tester, TogetherPaths.deck(CardDeck.easy));
      await tap(tester, 'heart');
      final kept = read(c).kept.single;
      expect(find.text(kept.text), findsWidgets);
      expect(
        tester.getSemantics(_key('heart')),
        isSemantics(label: 'Keep this card', isSelected: true),
      );
      await tap(tester, 'heart');
      expect(read(c).kept, isEmpty);

      await tap(tester, 'turn');
      expect(
        tester
            .widget<AnimatedRotation>(find.byType(AnimatedRotation).last)
            .turns,
        .5,
      );
      final before = tester.widget<WholeWords>(find.byType(WholeWords).last);
      await tap(tester, 'shuffle');
      final after = tester.widget<WholeWords>(find.byType(WholeWords).last);
      expect(after.text, isNot(before.text));

      await tap(tester, 'write-here');
      await tester.enterText(find.byType(TextField), 'Who snores?');
      await tester.pump();
      await tap(tester, 'save-card');
      expect(find.text('Who snores?'), findsOneWidget);
      expect(find.text('Yours'), findsOneWidget);
      expect(read(c).ownCards[CardDeck.easy]!.single.text, 'Who snores?');
    });

    testWidgets('their own cards can be removed, and put back', (tester) async {
      final c = await open(
        tester,
        TogetherPaths.cards,
        records: const TogetherRecords(
          ownCards: {
            CardDeck.thanks: [DeckCard('own_1', 'For the soup.', own: true)],
          },
        ),
      );
      expect(find.text('In Thank you'), findsOneWidget);
      await tester.ensureVisible(find.bySemanticsLabel('Remove this card'));
      await tester.tap(find.bySemanticsLabel('Remove this card'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(read(c).ownCards[CardDeck.thanks], isEmpty);
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(read(c).ownCards[CardDeck.thanks], hasLength(1));
    });
  });

  group('Guess me', () {
    testWidgets('five rounds, nothing shown early, no marks', (tester) async {
      await open(tester, TogetherPaths.guess);
      await tap(tester, 'start');
      for (var round = 0; round < 5; round++) {
        expect(find.text('Your pick, in secret'), findsOneWidget);
        expect(tester.widget<GlassButton>(_key('answer')).onPressed, isNull);
        await tap(tester, 'pick-${round % 4}');
        final picked = tester
            .widget<PictureChoice>(_key('pick-${round % 4}'))
            .title;
        await tap(tester, 'answer');
        expect(find.text('Pass the phone'), findsOneWidget);
        expect(find.text(picked), findsNothing);
        await tap(tester, 'have-phone');
        expect(find.text('What did they pick?'), findsOneWidget);
        // The guesser starts with nothing chosen, so nothing gives it away.
        for (var i = 0; i < 4; i++) {
          expect(
            tester.widget<PictureChoice>(_key('pick-$i')).selected,
            isFalse,
          );
        }
        if (round == 0) {
          await tap(tester, 'none');
        } else {
          await tap(tester, 'pick-${round % 4}');
        }
        await tap(tester, 'answer');
        expect(
          find.text(round == 0 ? 'Tell me more.' : 'The same.'),
          findsOneWidget,
        );
        expect(find.text('Picked'), findsOneWidget);
        expect(find.text('Guessed'), findsOneWidget);
        await tap(tester, 'swap');
      }
      expect(find.text('What you two picked'), findsOneWidget);
      for (final word in ['4', 'right', 'wrong', 'of 5']) {
        expect(find.textContaining(word), findsNothing);
      }
      await tap(tester, 'again');
      expect(find.text('Your pick, in secret'), findsOneWidget);
    });

    testWidgets('Both takes two pictures', (tester) async {
      await open(tester, TogetherPaths.guess);
      await tap(tester, 'start');
      await tap(tester, 'both');
      await tap(tester, 'pick-0');
      expect(tester.widget<GlassButton>(_key('answer')).onPressed, isNull);
      await tap(tester, 'pick-3');
      expect(tester.widget<GlassButton>(_key('answer')).onPressed, isNotNull);
    });
  });

  group('Tonight?', () {
    Future<List<String>> answer(
      WidgetTester tester,
      bool Function(int i) yes,
    ) async {
      final said = <String>[];
      for (var i = 0; i < IdeaDealer.handful; i++) {
        final title = tester
            .widgetList<WholeWords>(find.byType(WholeWords))
            .last
            .text;
        if (yes(i)) said.add(title);
        await tap(tester, yes(i) ? 'yes' : 'no');
      }
      return said;
    }

    testWidgets('shows only what both like, and puts it on a day', (
      tester,
    ) async {
      final c = await open(tester, TogetherPaths.tonight);
      await tap(tester, 'ideas');
      final first = await answer(tester, (i) => i < 4);
      expect(find.text('Pass the phone'), findsOneWidget);
      for (final title in first) {
        expect(find.text(title), findsNothing);
      }
      await tap(tester, 'have-phone');
      final second = await answer(tester, (i) => i == 1 || i == 6);
      final shared = first.toSet().intersection(second.toSet());
      expect(shared, hasLength(1));
      expect(find.text('You both like'), findsOneWidget);
      expect(find.text(shared.single), findsOneWidget);
      for (final title in {...first, ...second}.difference(shared)) {
        expect(find.text(title), findsNothing);
      }
      final idea = eveningIdeas.firstWhere((i) => i.title == shared.single);
      await tap(tester, 'day-${idea.id}');
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      final plan = read(c).plans.single;
      expect(plan.name, idea.title);
      expect(plan.symbol, idea.symbol);
      expect(plan.day, DateTime(2026, 12, 27));
      await tap(tester, 'now-${idea.id}');
      expect(find.text('Go on, then.'), findsOneWidget);
    });

    testWidgets('with nothing in common it says so, and no more', (
      tester,
    ) async {
      await open(tester, TogetherPaths.tonight);
      await tap(tester, 'ideas');
      await answer(tester, (i) => i.isEven);
      await tap(tester, 'have-phone');
      await answer(tester, (i) => i.isOdd);
      expect(find.text('Nothing matched this time.'), findsOneWidget);
      expect(find.textContaining('they'), findsNothing);
      await tap(tester, 'eight-more');
      expect(_key('yes'), findsOneWidget);
    });

    testWidgets('Back one takes the last answer again', (tester) async {
      await open(tester, TogetherPaths.tonight);
      await tap(tester, 'ideas');
      await tap(tester, 'yes');
      await tap(tester, 'back-one');
      expect(find.bySemanticsLabel('Idea 1 of 8'), findsOneWidget);
    });
  });

  group('Our plans', () {
    testWidgets('add, change, remove, undo', (tester) async {
      final c = await open(tester, TogetherPaths.plans);
      await tap(tester, 'add-plan');
      await tester.enterText(find.byType(TextField), 'Kite day');
      await tester.pump();
      await tap(tester, 'save-plan');
      expect(find.text('One of these days'), findsOneWidget);
      expect(find.text('No day yet'), findsOneWidget);

      await tester.tap(find.text('Kite day'));
      await tester.pumpAndSettle();
      await tap(tester, 'plan-day');
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Every year'));
      await tester.pumpAndSettle();
      await tap(tester, 'save-plan');
      expect(find.text('Coming up'), findsOneWidget);
      expect(find.text('Sat 2 January, in 7 days, every year'), findsOneWidget);
      expect(read(c).plans, hasLength(1));

      await tester.tap(find.bySemanticsLabel('Remove Kite day'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(read(c).plans, isEmpty);
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(read(c).plans, hasLength(1));
    });

    testWidgets('Together since is off until typed and goes at once', (
      tester,
    ) async {
      final c = await open(tester, TogetherPaths.plans);
      expect(find.text('Add the day'), findsOneWidget);
      await c.read(togetherProvider.notifier).setSince(DateTime(2023, 10, 14));
      await tester.pumpAndSettle();
      expect(find.text('3 years and 2 months'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Remove the day'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(read(c).since, isNull);
      expect(find.text('Add the day'), findsOneWidget);
      await tester.pumpAndSettle();
    });
  });

  group('Hands and breath', () {
    testWidgets('runs while two thumbs hold, and waits when one lifts', (
      tester,
    ) async {
      final felt = <Object?>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'HapticFeedback.vibrate') felt.add(call.arguments);
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await open(tester, TogetherPaths.hands);
      final one = await tester.startGesture(
        tester.getCenter(_key('circle-0')),
        pointer: 1,
      );
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Light it together'), findsOneWidget);
      expect(find.textContaining('other thumb'), findsNothing);
      final two = await tester.startGesture(
        tester.getCenter(_key('circle-1')),
        pointer: 2,
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Breathe in'), findsWidgets);
      expect(felt, isNotEmpty);
      await two.up();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Light it together'), findsOneWidget);
      // It waits for as long as they like.
      await tester.pump(const Duration(minutes: 5));
      expect(find.text('That was a minute.'), findsNothing);
      final again = await tester.startGesture(
        tester.getCenter(_key('circle-1')),
        pointer: 3,
      );
      for (var i = 0; i < 62; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      await tester.pumpAndSettle();
      expect(find.text('That was a minute.'), findsOneWidget);
      await one.up();
      await again.up();
      await tester.pumpAndSettle();
    });

    testWidgets('runs without holding, for a screen reader or one hand', (
      tester,
    ) async {
      await open(tester, TogetherPaths.hands, reduced: true);
      await tester.tap(_key('hands-free'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Breathe in'), findsWidgets);
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(_key('hands-free'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Light it together'), findsWidgets);
      await tester.pumpAndSettle();
    });
  });

  group('Ten minutes each', () {
    testWidgets('one talks, they swap, and it ends with thanks', (
      tester,
    ) async {
      await open(tester, TogetherPaths.listen);
      await tap(tester, 'start');
      await tester.ensureVisible(_key('just-listen'));
      await tester.tap(_key('just-listen'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Just listen.'), findsOneWidget);
      // Read from the clock: right after the phone was put away.
      now = now.add(const Duration(minutes: 11));
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.text('Finish the thought.'), findsOneWidget);
      await tap(tester, 'swap');
      expect(find.text('Now the other one talks'), findsOneWidget);
      await tester.ensureVisible(_key('help-think'));
      await tester.tap(_key('help-think'));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Listen first, then help.'), findsOneWidget);
      // No minutes on the page while somebody talks.
      expect(find.textContaining(RegExp(r'\d:\d\d')), findsNothing);
      await tester.tap(_key('swap'));
      await tester.pumpAndSettle();
      expect(find.text('Thank you for listening.'), findsOneWidget);
    });
  });

  testWidgets('Kept: one goes, or all of them', (tester) async {
    final c = await open(
      tester,
      TogetherPaths.kept,
      records: TogetherRecords(
        kept: [
          KeptThing(id: 'a', text: 'One', on: DateTime(2026, 12, 1)),
          KeptThing(id: 'b', text: 'Two', on: DateTime(2026, 11, 1)),
          KeptThing(id: 'c', text: 'Three', on: DateTime(2026, 10, 1)),
        ],
      ),
    );
    await tester.tap(find.bySemanticsLabel('Remove "Two"'));
    await tester.pump(const Duration(milliseconds: 600));
    expect([for (final k in read(c).kept) k.text], ['One', 'Three']);
    await tester.pumpAndSettle();
    await tap(tester, 'remove-kept');
    expect(read(c).kept, isEmpty);
    expect(find.text('An empty box is fine.'), findsOneWidget);
  });

  testWidgets('Massage and warmth asks first and says where it is from', (
    tester,
  ) async {
    await open(tester, TogetherPaths.warmth, size: const Size(390, 3000));
    expect(find.text('Would this feel good, or not today?'), findsOneWidget);
    expect(find.text('Where this comes from'), findsOneWidget);
    expect(find.textContaining('no change in how they rated'), findsOneWidget);
  });

  for (final (size, scale) in const [
    (Size(320, 568), 1.0),
    (Size(320, 568), 2.0),
    (Size(844, 390), 1.0),
  ]) {
    testWidgets('every page fits $size at $scale', (tester) async {
      final records = TogetherRecords(
        since: DateTime(2020, 2, 29),
        kept: [
          KeptThing(id: 'a', text: 'x' * 60, on: DateTime(2026, 12, 1)),
          KeptThing(id: 'b', text: 'Two', on: DateTime(2026, 11, 1)),
        ],
        plans: [
          SharedPlan(
            id: 'p',
            name: 'An evening with a rather long name to it',
            symbol: 'cake',
            day: DateTime(2027, 2, 3),
            yearly: true,
          ),
        ],
        ownCards: const {
          CardDeck.easy: [DeckCard('own_1', 'Ours alone', own: true)],
        },
      );
      for (final path in [
        TogetherPaths.home,
        TogetherPaths.time,
        TogetherPaths.cards,
        for (final deck in CardDeck.values) TogetherPaths.deck(deck),
        TogetherPaths.guess,
        TogetherPaths.tonight,
        TogetherPaths.plans,
        TogetherPaths.hands,
        TogetherPaths.warmth,
        TogetherPaths.listen,
        TogetherPaths.kept,
      ]) {
        await tester.pumpWidget(const SizedBox.shrink());
        await open(
          tester,
          path,
          records: records,
          size: size,
          textScale: scale,
          reduced: true,
        );
        expect(tester.takeException(), isNull, reason: path);
        if (path == TogetherPaths.guess) {
          await tap(tester, 'start');
          await tap(tester, 'pick-2');
          await tap(tester, 'answer');
          await tap(tester, 'have-phone');
          await tap(tester, 'none');
          await tap(tester, 'answer');
        } else if (path == TogetherPaths.tonight) {
          await tap(tester, 'ideas');
          await tap(tester, 'yes');
        } else if (path == TogetherPaths.time) {
          await tap(tester, 'feel-cosy');
          await tap(tester, 'deal');
          await tap(tester, 'finish');
          await tap(tester, 'keep-line');
        } else if (path == TogetherPaths.plans) {
          await tap(tester, 'add-plan');
        }
        expect(tester.takeException(), isNull, reason: '$path, played');
      }
    });
  }

  testWidgets('controls are large enough and named', (tester) async {
    final handle = tester.ensureSemantics();
    for (final path in [
      TogetherPaths.home,
      TogetherPaths.time,
      TogetherPaths.deck(CardDeck.easy),
      TogetherPaths.kept,
    ]) {
      await tester.pumpWidget(const SizedBox.shrink());
      await open(tester, path, reduced: true);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    }
    handle.dispose();
  });
}
