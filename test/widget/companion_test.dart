import 'dart:convert';

import 'package:cyclecare/core/providers/today_provider.dart';
import 'package:cyclecare/core/router/app_router.dart';
import 'package:cyclecare/features/app/cyclecare_app.dart';
import 'package:cyclecare/features/education/education_screen.dart';
import 'package:cyclecare/features/health/presentation/self_check_screen.dart';
import 'package:cyclecare/features/pet/domain/care_shelves.dart';
import 'package:cyclecare/features/pet/pet_models.dart';
import 'package:cyclecare/features/pet/pet_provider.dart';
import 'package:cyclecare/features/pet/pet_screen.dart';
import 'package:cyclecare/features/pet/presentation/breathe_screen.dart';
import 'package:cyclecare/features/pet/presentation/garden_scene.dart';
import 'package:cyclecare/features/pet/presentation/garden_screen.dart';
import 'package:cyclecare/features/pet/presentation/pet_actor.dart';
import 'package:cyclecare/features/pet/rig/pet_painter.dart';
import 'package:cyclecare/features/pet/rig/pet_rig_engine.dart';
import 'package:cyclecare/features/settings/presentation/companion_settings_page.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/widgets/widgets.dart' show ItemPill;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shots/shot_harness.dart';

const _miso = CompanionState(type: PetType.cat, name: 'Miso');

Map<String, Object> _seed(
  CompanionState state, {
  Map<String, Object>? records,
}) => {
  ...records ?? ShotSeed.typical(),
  'cc.companion.v2': jsonEncode(state.toJson()),
};

/// Day 2 of a period, with bleeding recorded today.
Map<String, Object> _period() {
  final records = ShotSeed.typical(cycleDay: 2);
  final logs =
      jsonDecode(records['cyclecare.daily_logs.v1']! as String) as List;
  (logs.first as Map)['flow'] = 'medium';
  return {...records, 'cyclecare.daily_logs.v1': jsonEncode(logs)};
}

void main() {
  setUpAll(loadShotFonts);

  final today = ShotSeed.today;
  Override clock(int hour) => clockProvider.overrideWithValue(
    () => DateTime(today.year, today.month, today.day, hour),
  );

  Future<ProviderContainer> care(
    WidgetTester tester, {
    CompanionState state = _miso,
    Map<String, Object>? records,
    bool still = true,
    int hour = 11,
    double height = 1500,
    String route = '/pet',
  }) async {
    await pumpShotApp(
      tester,
      route: route,
      prefs: _seed(state, records: records),
      height: height,
      reducedMotion: still,
      overrides: [clock(hour)],
    );
    return ProviderScope.containerOf(tester.element(find.byType(CycleCareApp)));
  }

  Future<void> end(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 8));
  }

  PetActor actor(WidgetTester tester) =>
      tester.widget<PetActor>(find.byType(PetActor).first);

  DailyLog? logOf(ProviderContainer c) =>
      c.read(cycleTrackerControllerProvider).requireValue.logFor(today);

  testWidgets('the tab asks how today is and keeps no scores', (tester) async {
    await care(tester, records: ShotSeed.empty());
    expect(find.text('Miso'), findsOneWidget);
    expect(find.text('How are you today?'), findsOneWidget);
    expect(
      find.text(
        'This is your garden. Each day you record adds something to it.',
      ),
      findsOneWidget,
    );
    for (final gone in [
      'XP',
      'Level',
      'streak',
      'Claim',
      '%',
      'not recorded',
    ]) {
      expect(find.textContaining(gone), findsNothing);
    }
    await end(tester);
  });

  Finder pill(String label) => find.byKey(ValueKey('check-in-$label'));

  bool chosen(WidgetTester tester, String label) =>
      tester.widget<ItemPill>(pill(label)).selected;

  Future<void> tapSaved(WidgetTester tester, List<String> labels) async {
    for (final label in labels) {
      await tester.tap(pill(label));
    }
    // Saves queue behind each other: one round of real work for each.
    for (final _ in labels) {
      await settleShot(tester, frames: 2);
    }
  }

  testWidgets('each tap in the check-in is saved over the latest log', (
    tester,
  ) async {
    final c = await care(tester);
    final before = logOf(c)!;
    expect(chosen(tester, 'Calm'), isTrue);
    // Something else records water meanwhile.
    await tester.runAsync(
      () => c
          .read(cycleTrackerControllerProvider.notifier)
          .patchLog(today, (log) => log.copyWith(waterMl: 700)),
    );
    // Faster than they can be stored: none of them is lost.
    await tapSaved(tester, ['Cramps', 'High', 'Happy']);
    expect(
      logOf(c)!.toJson(),
      before
          .copyWith(
            waterMl: 700,
            energy: 'High',
            moods: [...before.moods, 'Happy'],
            symptoms: [...before.symptoms, 'Cramps'],
          )
          .toJson(),
    );
    // The same taps take them back.
    await tapSaved(tester, ['Cramps', 'High', 'Happy']);
    expect(logOf(c)!.toJson(), before.copyWith(waterMl: 700).toJson());
    await end(tester);
  });

  testWidgets('nothing is recorded before a tap, or after taking it back', (
    tester,
  ) async {
    final c = await care(tester, records: ShotSeed.empty());
    expect(logOf(c), isNull);
    await tapSaved(tester, ['Fatigue']);
    expect(logOf(c)!.symptoms, ['Fatigue']);
    await tapSaved(tester, ['Fatigue']);
    expect(logOf(c), isNull);
    await end(tester);
  });

  testWidgets('a full day of moods says so and keeps what it has', (
    tester,
  ) async {
    final c = await care(tester);
    const others = [
      'Focused',
      'Playful',
      'Proud',
      'Silly',
      'Bored',
      'Tired',
      'Sleepy',
      'Lonely',
    ];
    await tester.runAsync(
      () => c
          .read(cycleTrackerControllerProvider.notifier)
          .patchLog(today, (log) => log.copyWith(moods: others)),
    );
    await tester.pump();
    await tapSaved(tester, ['Happy']);
    expect(logOf(c)!.moods, others);
    expect(find.text('A day holds up to 8 moods.'), findsOneWidget);
    await end(tester);
  });

  testWidgets('it moves, and stops when covered, away, asleep or paused', (
    tester,
  ) async {
    final c = await care(tester, still: false);
    final pet = actor(tester).controller;
    Future<bool> moves() async {
      await tester.pump(const Duration(milliseconds: 32));
      final from = pet.frame.value;
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      return pet.frame.value > from;
    }

    expect(await moves(), isTrue);

    // Another tab.
    c.read(appRouterProvider).go('/calendar');
    await tester.pump(const Duration(milliseconds: 600));
    expect(await moves(), isFalse);
    c.read(appRouterProvider).go('/pet');
    await tester.pump(const Duration(milliseconds: 600));
    expect(await moves(), isTrue);

    // Its own page over it, opened with one tap.
    await tester.tap(find.byKey(const ValueKey('care-menu')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(await moves(), isFalse);
    Navigator.of(tester.element(find.byType(CompanionSettingsPage))).pop();
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(await moves(), isTrue);

    // In the background.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    expect(await moves(), isFalse);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    expect(await moves(), isTrue);

    // Paused by the person, on this page.
    await tester.tap(find.byKey(const ValueKey('care-motion')));
    await tester.pump(const Duration(milliseconds: 600));
    expect(c.read(petProvider).requireValue.motion, CompanionMotion.pause);
    expect(await moves(), isFalse);
    expect(tester.binding.hasScheduledFrame, isFalse);
    await end(tester);
  });

  testWidgets('it stops when it is scrolled out of sight', (tester) async {
    await care(tester, still: false, height: 520);
    final pet = actor(tester).controller;
    final scroll = tester
        .state<ScrollableState>(
          find
              .descendant(
                of: find.byType(ListView),
                matching: find.byType(Scrollable),
              )
              .first,
        )
        .position;
    scroll.jumpTo(420);
    await tester.pump(const Duration(milliseconds: 100));
    // Still built, just above the edge: the ticker is what has to stop.
    // Home, offstage behind Care, has its own small one in the companion card.
    final away = find.descendant(
      of: find.byType(PetScreen, skipOffstage: false),
      matching: find.byType(PetActor, skipOffstage: false),
      skipOffstage: false,
    );
    expect(tester.getRect(away).bottom, lessThan(0));
    final from = pet.frame.value;
    await tester.pump(const Duration(milliseconds: 100));
    expect(pet.frame.value, from);
    await end(tester);
  });

  testWidgets(
    'nothing moves by itself with reduced motion, touch still answers',
    (tester) async {
      await care(tester);
      final pet = actor(tester).controller;
      expect(tester.binding.hasScheduledFrame, isFalse);
      final open = pet.brain!.pose.happy;
      final box = tester.getRect(find.byType(PetActor));
      final s = box.width / PetPainter.viewW;
      final rig = pet.brain!.rig;
      final head =
          box.topLeft +
          Offset(
            (rig.hx - 60 + PetPainter.left) * s,
            (rig.hy - 80 + PetPainter.top) * s,
          );
      final finger = await tester.startGesture(head);
      await tester.pump(const Duration(milliseconds: 200));
      await finger.moveBy(const Offset(24, 0));
      await finger.moveBy(const Offset(-24, 0));
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(pet.brain!.region, PetRegion.head);
      expect(pet.brain!.pose.hop, 0);
      await finger.up();
      await tester.pump();
      expect(pet.brain!.pose.happy, greaterThan(open));
      await tester.pump(const Duration(seconds: 2));
      expect(pet.brain!.pose.happy, lessThan(.1));
      await end(tester);
    },
  );

  testWidgets('scrolling that starts on the companion still scrolls', (
    tester,
  ) async {
    await care(tester, height: 700);
    final scroll = tester
        .state<ScrollableState>(
          find
              .descendant(
                of: find.byType(ListView),
                matching: find.byType(Scrollable),
              )
              .first,
        )
        .position;
    await tester.drag(find.byType(PetActor), const Offset(0, -200));
    await tester.pump();
    expect(scroll.pixels, greaterThan(100));
    await end(tester);
  });

  testWidgets('a saved record gets a hop, a period day gets a gentler answer', (
    tester,
  ) async {
    for (final (records, hops) in [
      (ShotSeed.typical(), true),
      (_period(), false),
    ]) {
      final c = await care(tester, still: false, records: records);
      final pet = actor(tester).controller;
      await tester.runAsync(
        () => c
            .read(cycleTrackerControllerProvider.notifier)
            .patchLog(today, (log) => log.copyWith(energy: 'High')),
      );
      var highest = 0.0;
      for (var i = 0; i < 90; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        if (pet.brain!.pose.hop > highest) highest = pet.brain!.pose.hop;
      }
      expect(highest > 20, hops, reason: 'reached $highest');
      await end(tester);
    }
  });

  testWidgets('something brought back waits until it is picked up', (
    tester,
  ) async {
    final c = await care(
      tester,
      state: _miso.copyWith(pendingFind: 'snow_globe'),
    );
    expect(find.text('Miso brought you something.'), findsOneWidget);
    expect(find.text('Snow globe'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('care-keep')));
    await settleShot(tester);
    expect(c.read(petProvider).requireValue.found, contains('snow_globe'));
    expect(find.text('Snow globe'), findsNothing);
    await end(tester);
  });

  testWidgets('the first visit after an update asks who is here', (
    tester,
  ) async {
    final c = await care(
      tester,
      state: _miso.copyWith(name: 'Luna', introSeen: false),
      height: 2200,
    );
    expect(find.text('Still called Luna?'), findsOneWidget);
    for (final name in ['Miso', 'Maple', 'Pip']) {
      expect(find.text(name), findsOneWidget);
    }
    await tester.tap(find.byKey(const ValueKey('intro-rename')));
    await settleShot(tester);
    await tester.tap(find.byKey(const ValueKey('intro-done')));
    await settleShot(tester);
    final state = c.read(petProvider).requireValue;
    expect(state.name, 'Miso');
    expect(state.introSeen, isTrue);
    expect(find.text('There is a garden now'), findsNothing);
    await end(tester);
  });

  testWidgets('hidden, there is no companion or garden on Care or Home', (
    tester,
  ) async {
    final c = await care(
      tester,
      state: _miso.copyWith(
        visibility: CompanionVisibility.hide,
        pendingFind: 'acorn',
      ),
      height: 3600,
    );
    for (final route in ['/pet', '/home']) {
      c.read(appRouterProvider).go(route);
      await settleShot(tester);
      expect(find.byType(PetActor), findsNothing, reason: route);
      expect(find.byType(GardenScene), findsNothing, reason: route);
      final words = tester
          .widgetList<Text>(find.byType(Text))
          .map((t) => t.data ?? t.textSpan?.toPlainText() ?? '')
          .join(' ')
          .toLowerCase();
      for (final word in ['miso', 'garden', 'companion', ' pet ', 'acorn']) {
        expect(words, isNot(contains(word)), reason: route);
      }
    }
    c.read(appRouterProvider).go('/pet');
    await settleShot(tester);
    // The same page otherwise.
    expect(find.text('How are you today?'), findsOneWidget);
    expect(find.text('Breathe'), findsOneWidget);
    for (final shelf in CareShelf.values) {
      expect(find.text(shelf.title), findsOneWidget);
    }
    await end(tester);
  });

  testWidgets('Home shows the companion only when it is not quiet', (
    tester,
  ) async {
    await care(tester, route: '/home', height: 3600);
    expect(find.byKey(const ValueKey('home-companion')), findsOneWidget);
    await end(tester);
    await care(
      tester,
      route: '/home',
      height: 3600,
      state: _miso.copyWith(visibility: CompanionVisibility.quiet),
    );
    expect(find.byKey(const ValueKey('home-companion')), findsNothing);
    await end(tester);
  });

  testWidgets('the title and each button are heard one by one', (tester) async {
    final handle = tester.ensureSemantics();
    for (final (state, title, buttons) in [
      (_miso, 'Miso', ['Play motion', 'Miso, options']),
      (
        _miso.copyWith(visibility: CompanionVisibility.hide),
        'Care',
        ['Care options'],
      ),
    ]) {
      await care(tester, state: state);
      for (final label in buttons) {
        final node = tester.getSemantics(find.bySemanticsLabel(label).last);
        expect(node.label, label);
        expect(node.rect.width, lessThan(80), reason: label);
        expect(node.rect.height, lessThan(80), reason: label);
      }
      expect(tester.getSemantics(find.text(title).first).label, title);
      await end(tester);
    }
    handle.dispose();
  });

  testWidgets('the check-in keeps its place when a pill is picked', (
    tester,
  ) async {
    await care(tester, records: ShotSeed.empty());
    final at = tester.getTopLeft(pill('Fatigue'));
    await tapSaved(tester, ['Irritable', 'Steady', 'Cramps', 'Calm']);
    expect(tester.getTopLeft(pill('Fatigue')), at);
    await end(tester);
  });

  testWidgets('shelves lead to an article, a subject and a search', (
    tester,
  ) async {
    await care(tester, height: 3600);
    Future<void> visit(Finder from, Type page) async {
      await tester.ensureVisible(from);
      await tester.pump();
      await tester.tap(from);
      await settleShot(tester);
      expect(find.byType(page), findsOneWidget);
      Navigator.of(tester.element(find.byType(page))).pop();
      await settleShot(tester);
    }

    await visit(find.text('Why Cramps Happen').first, ArticleReaderScreen);
    await visit(find.byKey(const ValueKey('care-search')), EducationScreen);
    await visit(
      find.descendant(
        of: find.byKey(const ValueKey('care-shelf-fertility')),
        matching: find.text('See all'),
      ),
      EducationScreen,
    );
    await visit(find.text('Heavy periods').first, SelfCheckScreen);
    await end(tester);
  });

  testWidgets('after a loss nothing is about cycles, fertility or babies', (
    tester,
  ) async {
    await care(
      tester,
      records: {
        ...ShotSeed.empty(),
        'cc.life.postpartum_since': today
            .subtract(const Duration(days: 9))
            .toIso8601String(),
        'cc.life.postpartum_birth': false,
      },
      height: 3600,
    );
    final words = tester
        .widgetList<Text>(
          find.descendant(
            of: find.byType(PetScreen),
            matching: find.byType(Text),
          ),
        )
        .map((t) => (t.data ?? '').toLowerCase())
        .join(' ');
    for (final word in [
      'cycle', 'fertil', 'ovulat', 'pregnan', 'baby', 'birth', 'period', //
      'found things',
    ]) {
      expect(words, isNot(contains(word)));
    }
    expect(words, contains('when to get help'));
    await end(tester);
  });

  testWidgets('system icons suit the sky above and the page below', (
    tester,
  ) async {
    await care(tester, hour: 23);
    final style = SystemChrome.latestStyle!;
    expect(style.statusBarIconBrightness, Brightness.light);
    expect(style.systemNavigationBarIconBrightness, Brightness.dark);
    await end(tester);
  });

  testWidgets('a screen reader hears one companion with three actions', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await care(tester, records: _period());
    final node = tester.getSemantics(
      find.bySemanticsLabel('Miso, resting in the garden. Day 2, period.'),
    );
    expect(node.getSemanticsData().customSemanticsActionIds, hasLength(3));
    handle.dispose();
    await end(tester);
  });

  testWidgets('breathing runs on one clock and counts after half a minute', (
    tester,
  ) async {
    await pumpShotScreen(
      tester,
      const BreatheScreen(),
      prefs: _seed(_miso),
      reducedMotion: false,
      overrides: [clock(11)],
    );
    final c = ProviderScope.containerOf(
      tester.element(find.byType(BreatheScreen)),
    );
    final brain = actor(tester).controller;
    await tester.tap(find.byKey(const ValueKey('breathe-start')));
    Future<void> run(double seconds) async {
      for (var i = 0; i < seconds * 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
    }

    await run(3.9);
    expect(find.text('Breathe in'), findsOneWidget);
    expect(brain.brain!.breatheLevel, greaterThan(.95));
    await run(6);
    expect(find.text('Breathe out'), findsOneWidget);
    expect(brain.brain!.breatheLevel, lessThan(.05));
    await run(4);
    await tester.tap(find.byKey(const ValueKey('breathe-end')));
    await tester.pump();
    expect(find.text('That was enough.'), findsOneWidget);
    expect(c.read(petProvider).requireValue.bonus, isEmpty);
    await end(tester);
  });

  testWidgets('a breathing session without motion still counts and finishes', (
    tester,
  ) async {
    await pumpShotScreen(
      tester,
      const BreatheScreen(),
      prefs: _seed(_miso),
      overrides: [clock(11)],
    );
    final c = ProviderScope.containerOf(
      tester.element(find.byType(BreatheScreen)),
    );
    await tester.tap(find.byKey(const ValueKey('breathe-start')));
    await tester.pump();
    expect(find.text('Breathe in'), findsOneWidget);
    for (var i = 0; i < 61; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    expect(find.text('Notice how you feel.'), findsOneWidget);
    expect(c.read(petProvider).requireValue.bonus, {
      dayKey(today): CompanionState.breathBit,
    });
    await end(tester);
  });

  testWidgets('a plant opens its day, and the list has the same days', (
    tester,
  ) async {
    final c = await care(tester);
    await tester.tap(find.byKey(const ValueKey('care-garden')));
    await settleShot(tester);
    expect(find.byType(GardenScreen), findsOneWidget);
    await tester.tap(find.byKey(ValueKey('plant-${today.month}-${today.day}')));
    await settleShot(tester);
    expect(find.textContaining('Day 23,'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('garden-open-day')));
    await settleShot(tester);
    expect(find.byType(GardenScreen), findsNothing);
    expect(
      c.read(appRouterProvider).routerDelegate.currentConfiguration.uri.path,
      '/log',
    );
    c.read(appRouterProvider).go('/pet');
    await settleShot(tester);
    await tester.tap(find.byKey(const ValueKey('care-garden')));
    await settleShot(tester);
    await tester.tap(find.text('List'));
    await settleShot(tester);
    expect(find.textContaining('Day 23,'), findsOneWidget);
    await end(tester);
  });
}
