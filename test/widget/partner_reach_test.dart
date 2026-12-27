// Every way into the partner pages and Together, through the app's own router:
// a tap opens the right page, and back returns to where it began.
import 'dart:async';

import 'package:cyclecare/core/router/app_router.dart';
import 'package:cyclecare/core/theme/cyclecare_theme.dart';
import 'package:cyclecare/features/partner/application/partner_about_notes.dart';
import 'package:cyclecare/features/partner/application/partner_live_controller.dart';
import 'package:cyclecare/features/partner/application/partner_together.dart';
import 'package:cyclecare/features/partner/data/partner_repository.dart';
import 'package:cyclecare/features/partner/data/partner_storage.dart';
import 'package:cyclecare/features/partner/domain/partner_about.dart';
import 'package:cyclecare/features/partner/domain/partner_help.dart';
import 'package:cyclecare/features/partner/data/partner_inbox_repository.dart';
import 'package:cyclecare/features/partner/domain/partner_offers.dart';
import 'package:cyclecare/features/partner/domain/partner_share_code.dart';
import 'package:cyclecare/features/partner/domain/partner_topics.dart';
import 'package:cyclecare/features/partner/partner_hub_screen.dart';
import 'package:cyclecare/features/partner/partner_join_screen.dart';
import 'package:cyclecare/features/partner/partner_offers_screen.dart';
import 'package:cyclecare/features/partner/partner_shell.dart';
import 'package:cyclecare/features/partner/partner_topics_screen.dart';
import 'package:cyclecare/features/partner/partner_us.dart';
import 'package:cyclecare/features/partner/safety/sharing_safely_screen.dart';
import 'package:cyclecare/features/partner/space/space_section.dart';
import 'package:cyclecare/features/pet/pet_models.dart';
import 'package:cyclecare/features/pet/pet_screen.dart';
import 'package:cyclecare/features/stages/application/first_period_controller.dart';
import 'package:cyclecare/features/together/application/together_controller.dart';
import 'package:cyclecare/features/together/data/together_store.dart';
import 'package:cyclecare/features/together/domain/together_records.dart';
import 'package:cyclecare/features/together/presentation/time_for_two_screen.dart';
import 'package:cyclecare/features/together/presentation/together_section.dart';
import 'package:cyclecare/features/together/together.dart' show TogetherPaths;
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/tracking/presentation/home_screen.dart';
import 'package:cyclecare/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_partner_server.dart';
import '../support/memory_partner_storage.dart';
import '../support/partner_app.dart';

Finder key(String value) => find.byKey(ValueKey(value));

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await tester.pump(const Duration(milliseconds: 150));
  }
}

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder.first);
  await tester.pump();
  await tester.tap(finder.first);
  await settle(tester);
}

Future<void> back(WidgetTester tester) async {
  tester.state<NavigatorState>(find.byType(Navigator).first).pop();
  await settle(tester);
}

final _kept = TogetherRecords(
  kept: [
    KeptThing(id: 'line1', text: 'Soup in the rain', on: DateTime(2026, 5, 2)),
  ],
  plans: const [SharedPlan(id: 'plan1', name: 'The sea', symbol: 'beach')],
);

/// Somebody who does not track, or a tracker under a given age.
class _Tracker extends SeededTracker {
  _Tracker({this.onboarded = true, this.born});
  final bool onboarded;
  final int? born;

  @override
  Future<CycleTrackerState> build() async {
    final state = await super.build();
    return CycleTrackerState(
      periods: state.periods,
      logs: state.logs,
      preferences: state.preferences.copyWith(
        onboardingCompleted: onboarded,
        profileBirthYear: born,
      ),
      prediction: state.prediction,
      selectedDate: state.selectedDate,
    );
  }
}

void main() {
  late FakePartnerServer server;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    server = FakePartnerServer();
  });

  PartnerRepository phone(MemoryPartnerStorage storage) => PartnerRepository(
    config: fakePartnerConfig,
    storage: storage,
    client: server.client(),
  );

  PartnerSnapshot update({String name = 'Asha'}) {
    final now = DateTime.now();
    return PartnerSnapshot(
      createdAt: now,
      expiresAt: now.add(const Duration(days: 30)),
      ownerName: name,
      cycleDay: 12,
      helps: const [HelpIdea.heat, HelpIdea.rest],
      about: const {AboutLine.drink: 'Strong tea'},
    );
  }

  /// Links [storage] to a new person, who sends one update.
  Future<PartnerRepository> join(
    WidgetTester tester,
    MemoryPartnerStorage storage, {
    String name = 'Asha',
  }) async {
    final asha = phone(MemoryPartnerStorage());
    await tester.runAsync(() async {
      final sam = phone(storage);
      await sam.load();
      final invite = await asha.createCode();
      await sam.redeem(invite.code!, 'Sam');
      await asha.refresh();
      await asha.respond(invite.id, approve: true);
      await asha.publish(invite.id, update(name: name));
      await sam.refresh();
    });
    return asha;
  }

  /// An owner's phone linked to Sam.
  Future<MemoryPartnerStorage> owner(WidgetTester tester) async {
    final storage = MemoryPartnerStorage();
    await tester.runAsync(() async {
      final asha = phone(storage);
      final invite = await asha.createCode();
      await phone(MemoryPartnerStorage()).redeem(invite.code!, 'Sam');
      await asha.refresh();
      await asha.respond(invite.id, approve: true);
    });
    return storage;
  }

  Future<ProviderContainer> open(
    WidgetTester tester,
    String path, {
    MemoryPartnerStorage? storage,
    bool withServer = true,
    bool onboarded = true,
    int? born,
    Size size = const Size(400, 5200),
    double textScale = 1,
    bool dark = false,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(
      overrides: [
        ...partnerOverrides(
          server: withServer ? server : null,
          storage: storage,
        ),
        cycleTrackerControllerProvider.overrideWith(
          () => _Tracker(onboarded: onboarded, born: born),
        ),
      ],
    );
    addTearDown(container.dispose);
    await tester.runAsync(
      () => container.read(cycleTrackerControllerProvider.future),
    );
    final router = container.read(appRouterProvider);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        key: UniqueKey(),
        container: container,
        child: MaterialApp.router(
          theme: AppTheme.light(AppPalette.pinkRose.seed),
          darkTheme: AppTheme.dark(AppPalette.pinkRose.seed),
          themeMode: dark ? ThemeMode.dark : ThemeMode.light,
          routerConfig: router,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(textScale),
              disableAnimations: true,
            ),
            child: child!,
          ),
        ),
      ),
    );
    await settle(tester);
    router.go(path);
    await settle(tester);
    return container;
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('Today leads to the offer, all twelve, and Together', (
    tester,
  ) async {
    final storage = MemoryPartnerStorage();
    await join(tester, storage);
    await open(tester, AppRoutes.partnerDashboard, storage: storage);

    // Their own picks stand on the sill.
    expect(key('room-rest'), findsOneWidget);
    await tap(tester, key('room-heat'));
    expect(find.byType(PartnerOfferScreen), findsOneWidget);
    expect(find.text('Ask first'), findsOneWidget);
    await back(tester);

    await tap(tester, key('partner-more-help'));
    expect(find.byType(PartnerHelpScreen), findsOneWidget);
    for (final offer in partnerOffers) {
      expect(key('partner-offer-${offer.id}'), findsOneWidget);
    }
    expect(find.text('When pain needs help'), findsOneWidget);
    await tap(tester, key('partner-offer-rub'));
    expect(find.text('Give a gentle rub'), findsWidgets);
    expect(find.text('Numbers to call'), findsOneWidget);
    await back(tester);
    await back(tester);
    expect(find.byType(PartnerShell), findsOneWidget);

    await tap(tester, key('partner-open-together'));
    expect(find.byType(TogetherSection), findsOneWidget);
    await close(tester);
  });

  testWidgets('Learn has all ten subjects first, with help on every card', (
    tester,
  ) async {
    final storage = MemoryPartnerStorage();
    await join(tester, storage);
    await open(tester, AppRoutes.partnerDashboard, storage: storage);
    await tap(tester, key('partner-tab-learn'));
    for (final topic in partnerTopics) {
      expect(key('partner-topic-${topic.id}'), findsOneWidget);
    }
    expect(
      tester.getTopLeft(key('partner-topic-yourself')).dy,
      lessThan(tester.getTopLeft(key('partner-article-cramps')).dy),
    );
    for (final topic in partnerTopics) {
      await tap(tester, key('partner-topic-${topic.id}'));
      expect(find.byType(PartnerTopicScreen), findsOneWidget);
      for (var i = 0; i < topic.cards.length; i++) {
        expect(find.text(topic.cards[i].idea), findsOneWidget);
        expect(key('partner-topic-help'), findsOneWidget, reason: topic.id);
        await tap(tester, key('partner-topic-next'));
      }
      if (topic.help case final help?) {
        for (final line in help.lines) {
          expect(find.text(line), findsOneWidget, reason: topic.id);
        }
        expect(key('partner-get-help'), findsOneWidget, reason: topic.id);
        await tap(tester, key('partner-topic-next'));
      }
      expect(find.byType(PartnerShell), findsOneWidget, reason: 'Done closes');
      expect(find.byType(PartnerTopicScreen), findsNothing);
    }
    await close(tester);
  });

  testWidgets('Us: Together, the space, the small things, and the connection '
      'two taps from its end', (tester) async {
    final storage = MemoryPartnerStorage();
    final asha = await join(tester, storage);
    final container = await open(
      tester,
      AppRoutes.partnerDashboard,
      storage: storage,
    );
    await tap(tester, key('partner-tab-us'));
    double top(Finder f) => tester.getTopLeft(f.first).dy;
    expect(
      top(find.byType(TogetherSection)),
      lessThan(top(find.byType(SpaceSection))),
    );
    expect(
      top(find.byType(SpaceSection)),
      lessThan(top(key('partner-react-proud'))),
    );
    expect(
      top(key('partner-react-proud')),
      lessThan(top(key('partner-about-write'))),
    );
    expect(
      top(key('partner-about-write')),
      lessThan(top(key('partner-us-connection'))),
    );
    expect(find.text('Strong tea'), findsOneWidget);

    await tap(tester, key('together-go-time'));
    expect(find.byType(TimeForTwoScreen), findsOneWidget);
    await back(tester);

    // Their own notes, beside what is shared.
    await tap(tester, key('partner-about-write'));
    expect(key('partner-about-drink'), findsNothing, reason: 'known already');
    await tester.enterText(key('partner-about-film'), 'Paddington');
    await tap(tester, key('partner-about-save'));
    expect(find.text('Paddington'), findsOneWidget);
    expect(find.text('You wrote these down'), findsOneWidget);

    await tap(tester, key('partner-us-connection'));
    expect(find.byType(PartnerConnectionScreen), findsOneWidget);
    expect(find.text('Safety number'), findsOneWidget);
    expect(key('partner-reminder'), findsOneWidget);
    expect(key('partner-own-cycle'), findsOneWidget);
    await tap(tester, key('partner-safety'));
    expect(find.byType(SharingSafelyScreen), findsOneWidget);
    await back(tester);
    await tap(tester, key('partner-another-code'));
    expect(find.byType(PartnerJoinScreen), findsOneWidget);
    await back(tester);

    // Ended on the other side: the space stays in place, and says nothing.
    await tester.runAsync(() => asha.unlink(asha.links.single.id));
    // It waits for work begun in the test's own time, so both have to run.
    var refreshed = false;
    unawaited(
      container
          .read(partnerLiveProvider.notifier)
          .refresh()
          .then((_) => refreshed = true),
    );
    for (var i = 0; i < 100 && !refreshed; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(refreshed, isTrue);
    await settle(tester);
    expect(find.byType(SpaceSection, skipOffstage: false), findsOneWidget);
    expect(find.text('Strong tea'), findsNothing);
    expect(find.text('Paddington'), findsOneWidget);

    await tap(tester, key('partner-us-connection'));
    await tap(tester, key('partner-disconnect'));
    expect(
      find.text(
        'What you wrote to each other here is deleted from this phone.',
      ),
      findsOneWidget,
    );
    expect(key('partner-end-clear'), findsNothing, reason: 'nothing is kept');
    await tap(tester, key('partner-end-confirm'));
    expect(find.byType(PartnerJoinScreen), findsOneWidget);
    expect(await container.read(partnerAboutNotesProvider.future), isEmpty);
    await close(tester);
  });

  testWidgets('a kept snapshot has a way back for somebody who tracks', (
    tester,
  ) async {
    await PartnerInboxRepository().receive(encodeShareCode(update()));
    await open(tester, AppRoutes.partner, withServer: false);
    await settle(tester);
    expect(find.text('Shared with you'), findsOneWidget);
    expect(find.text('I have a code'), findsNothing);
    await tap(tester, key('partner-open-receiver'));
    expect(find.byType(PartnerShell), findsOneWidget);
    await close(tester);
  });

  testWidgets('without a code, Together opens from the join screen, also for '
      'somebody who does not track', (tester) async {
    final container = await open(
      tester,
      AppRoutes.partnerDashboard,
      onboarded: false,
      withServer: false,
    );
    expect(find.byType(PartnerJoinScreen), findsOneWidget);
    expect(find.textContaining('No code needed.'), findsOneWidget);
    await tap(tester, key('partner-join-together'));
    expect(find.byType(TogetherSection), findsOneWidget);
    await tap(tester, key('together-kept'));
    await back(tester);
    await back(tester);
    expect(find.byType(PartnerJoinScreen), findsOneWidget);
    expect(container.read(togetherHoldProvider), TogetherHold.none);
    await close(tester);
  });

  testWidgets('a code does not change where somebody who tracks starts', (
    tester,
  ) async {
    final now = DateTime.now();
    final code = encodeShareCode(
      PartnerSnapshot(
        createdAt: now,
        expiresAt: now.add(const Duration(days: 7)),
        ownerName: 'Asha',
        cycleDay: 12,
      ),
    );
    for (final (onboarded, start) in [
      (true, HomeScreen),
      (false, PartnerShell),
    ]) {
      SharedPreferences.setMockInitialValues({});
      await open(
        tester,
        AppRoutes.partnerDashboard,
        withServer: false,
        onboarded: onboarded,
        size: const Size(400, 3000),
      );
      await tester.enterText(key('partner-long-code'), code);
      await tap(tester, key('partner-open-long'));
      expect(key('partner-tab-today'), findsOneWidget);
      await close(tester);

      // The next start, from the very first page.
      await open(
        tester,
        AppRoutes.splash,
        withServer: false,
        onboarded: onboarded,
        size: const Size(400, 3000),
      );
      expect(find.byType(start), findsOneWidget, reason: '$onboarded');
      // The dashboard still has it.
      await close(tester);
    }

    // Whoever asks to look around gets that, tracking or not.
    SharedPreferences.setMockInitialValues({});
    await open(tester, AppRoutes.partnerDashboard, withServer: false);
    await tap(tester, key('partner-look-around'));
    await close(tester);
    await open(tester, AppRoutes.splash, withServer: false);
    expect(find.byType(PartnerShell), findsOneWidget);
    await close(tester);
  });

  testWidgets('"Just look around" is a whole dashboard, and is remembered', (
    tester,
  ) async {
    for (final withServer in [false, true]) {
      SharedPreferences.setMockInitialValues({});
      await open(tester, AppRoutes.partnerDashboard, withServer: withServer);
      expect(find.byType(PartnerJoinScreen), findsOneWidget);
      await tap(tester, key('partner-look-around'));
      await close(tester);

      // The next start opens Today, without asking for a code again.
      final container = await open(
        tester,
        AppRoutes.partnerDashboard,
        withServer: withServer,
        onboarded: false,
      );
      expect(find.byType(PartnerShell), findsOneWidget);
      expect(find.byType(PartnerJoinScreen), findsNothing);
      for (final part in [
        'room-words',
        'partner-more-help',
        'partner-open-together',
        'partner-read',
        'partner-enter-code',
      ]) {
        expect(key(part), findsOneWidget, reason: part);
      }
      await tap(tester, key('partner-more-help'));
      expect(find.byType(PartnerHelpScreen), findsOneWidget);
      await back(tester);
      await tap(tester, key('partner-tab-calendar'));
      expect(find.text('What they share stands here'), findsOneWidget);
      await tap(tester, key('partner-tab-learn'));
      expect(key('partner-topic-cramps'), findsOneWidget);
      await tap(tester, key('partner-tab-us'));
      expect(find.byType(TogetherSection), findsOneWidget);
      expect(key('partner-about-write'), findsOneWidget);

      await tap(tester, key('partner-us-connection'));
      expect(key('partner-disconnect'), findsNothing);
      expect(key('partner-own-cycle'), findsOneWidget);
      await tap(tester, key('partner-another-code'));
      expect(find.byType(PartnerJoinScreen), findsOneWidget);
      expect(key('partner-look-around'), findsNothing);
      await back(tester);
      expect(container.read(togetherHoldProvider), TogetherHold.none);
      await tap(tester, key('partner-tab-today'));
      await tap(tester, key('partner-enter-code'));
      expect(find.byType(PartnerJoinScreen), findsOneWidget);
      await close(tester);
    }
  });

  testWidgets('the tracking person: from the hub, Home and Care', (
    tester,
  ) async {
    final storage = await owner(tester);
    await open(tester, AppRoutes.partner, storage: storage);
    expect(find.byType(SpaceSection), findsOneWidget);
    await tap(tester, key('partner-hub-together'));
    expect(find.byType(TogetherScreen), findsOneWidget);
    expect(find.text('You and Sam'), findsWidgets);
    await back(tester);
    expect(find.byType(PartnerHubScreen), findsOneWidget);
    await close(tester);

    await open(tester, AppRoutes.home, size: const Size(400, 3000));
    expect(find.byType(HomeScreen), findsOneWidget);
    await tester.dragUntilVisible(
      key('tool-together'),
      find.byType(Scrollable).first,
      const Offset(0, -300),
    );
    await tap(tester, key('tool-together'));
    expect(find.byType(TogetherScreen), findsOneWidget);
    expect(find.text('You two'), findsOneWidget);
    await back(tester);
    expect(find.byType(HomeScreen), findsOneWidget);
    await close(tester);
  });

  Future<void> care(WidgetTester tester, {int? born}) async {
    tester.view.physicalSize = const Size(400, 4200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = await open(
      tester,
      AppRoutes.home,
      born: born,
      size: const Size(400, 4200),
    );
    expect(container, isNotNull);
    await tap(tester, key('main-nav-3'));
    expect(find.byType(PetScreen), findsOneWidget);
  }

  testWidgets('Care leads to Together', (tester) async {
    SharedPreferences.setMockInitialValues({
      'cc.companion.v2': '{"visibility":"${CompanionVisibility.hide.name}"}',
    });
    await care(tester);
    await tester.dragUntilVisible(
      key('care-together'),
      find
          .descendant(
            of: find.byType(PetScreen),
            matching: find.byType(Scrollable),
          )
          .first,
      const Offset(0, -300),
    );
    await tap(tester, key('care-together'));
    expect(find.byType(TogetherScreen), findsOneWidget);
    await back(tester);
    expect(find.byType(PetScreen), findsOneWidget);
    await close(tester);
  });

  testWidgets('no way in under 18 or in first period mode', (tester) async {
    Future<void> closed({int? born}) async {
      final container = await open(
        tester,
        AppRoutes.home,
        born: born,
        size: const Size(400, 3000),
      );
      expect(key('home-partner'), findsNothing);
      await tester.dragUntilVisible(
        key('home-tools'),
        find.byType(Scrollable).first,
        const Offset(0, -300),
      );
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(key('tool-together'), findsNothing);
      expect(key('tool-partner'), findsNothing);
      container.read(appRouterProvider).go(TogetherPaths.home);
      await settle(tester);
      expect(find.byType(TogetherSection), findsNothing);
      container.read(appRouterProvider).go(AppRoutes.partnerDashboard);
      await settle(tester);
      expect(key('partner-join-together'), findsNothing);
      await close(tester);
    }

    await closed(born: DateTime.now().year - 15);
    SharedPreferences.setMockInitialValues({
      FirstPeriodModeNotifier.storageKey: '{"v":1,"on":true}',
    });
    await closed();
    await care(tester, born: DateTime.now().year - 15);
    expect(find.byKey(const ValueKey('care-together')), findsNothing);
    await close(tester);
  });

  group('what Together kept before a new connection', () {
    bool said(WidgetTester tester) =>
        find.text('Soup in the rain').evaluate().isNotEmpty ||
        find.text('The sea').evaluate().isNotEmpty;

    for (final fresh in [true, false]) {
      testWidgets('is hidden until "${fresh ? 'Start fresh' : 'Keep these'}", '
          'for two links and after a restart', (tester) async {
        final storage = MemoryPartnerStorage();
        await const TogetherStore().save(_kept);
        // Nobody is connected: it is simply there.
        var container = await open(
          tester,
          TogetherPaths.home,
          storage: storage,
        );
        expect(said(tester), isTrue);
        await close(tester);

        await join(tester, storage);
        await join(tester, storage, name: 'Bea');
        container = await open(
          tester,
          AppRoutes.partnerDashboard,
          storage: storage,
        );
        await tap(tester, key('partner-tab-us'));
        expect(key('together-ask'), findsOneWidget);
        expect(said(tester), isFalse);
        // No side door either.
        for (final path in [
          TogetherPaths.kept,
          TogetherPaths.plans,
          TogetherPaths.cards,
          TogetherPaths.home,
        ]) {
          container.read(appRouterProvider).go(path);
          await settle(tester);
          expect(key('together-ask'), findsWidgets, reason: path);
          expect(said(tester), isFalse, reason: path);
        }
        await close(tester);

        // Not answered: the question is still there after a restart.
        container = await open(tester, TogetherPaths.home, storage: storage);
        expect(container.read(togetherHoldProvider), TogetherHold.ask);
        await tap(
          tester,
          key(fresh ? 'together-start-fresh' : 'together-keep-these'),
        );
        expect(key('together-ask'), findsNothing);
        expect(said(tester), !fresh);
        expect(container.read(togetherProvider).requireValue.isEmpty, fresh);
        await close(tester);

        // Answered once, for both links, also after a restart.
        container = await open(tester, TogetherPaths.kept, storage: storage);
        expect(key('together-ask'), findsNothing);
        expect(container.read(togetherHoldProvider), TogetherHold.none);
        await close(tester);

        // A third connection is new again, if there is something to hide.
        await join(tester, storage, name: 'Cleo');
        container = await open(tester, TogetherPaths.home, storage: storage);
        expect(
          container.read(togetherHoldProvider),
          fresh ? TogetherHold.none : TogetherHold.ask,
        );
        await close(tester);
      });
    }

    testWidgets('what is kept with somebody connected is never asked about', (
      tester,
    ) async {
      final storage = MemoryPartnerStorage();
      await join(tester, storage);
      var container = await open(tester, TogetherPaths.home, storage: storage);
      expect(container.read(togetherHoldProvider), TogetherHold.none);
      await tester.runAsync(
        () => container.read(togetherProvider.notifier).keepLine('Ours'),
      );
      await settle(tester);
      await close(tester);
      container = await open(tester, TogetherPaths.kept, storage: storage);
      expect(find.text('Ours'), findsOneWidget);
      await close(tester);
    });

    for (final clear in [true, false]) {
      testWidgets('ending a connection ${clear ? 'clears' : 'can leave'} it, '
          'on both sides', (tester) async {
        // The partner disconnects one of two.
        final storage = MemoryPartnerStorage();
        await join(tester, storage);
        await join(tester, storage, name: 'Bea');
        var container = await open(
          tester,
          TogetherPaths.home,
          storage: storage,
        );
        await tester.runAsync(
          () => container.read(togetherProvider.notifier).restore(_kept),
        );
        container.read(appRouterProvider).go(AppRoutes.partnerDashboard);
        await settle(tester);
        await tap(tester, key('partner-tab-us'));
        await tap(tester, key('partner-us-connection'));
        await tap(tester, key('partner-disconnect'));
        bool on() => tester.widget<SwitchRow>(key('partner-end-clear')).value;
        expect(on(), isTrue, reason: 'switched on');
        if (!clear) await tap(tester, key('partner-end-clear'));
        await tap(tester, key('partner-end-confirm'));
        expect(container.read(togetherProvider).requireValue.isEmpty, clear);
        expect(
          container.read(partnerLiveProvider).requireValue.links,
          hasLength(1),
        );
        // The id of the one that is gone is forgotten as well.
        final prefs = await SharedPreferences.getInstance();
        final left = container
            .read(partnerLiveProvider)
            .requireValue
            .links
            .single
            .id;
        expect(prefs.getString(PartnerKeys.togetherSettled), '["$left"]');
        await close(tester);

        // The owner stops sharing.
        final own = await owner(tester);
        await const TogetherStore().save(const TogetherRecords());
        container = await open(tester, AppRoutes.partner, storage: own);
        container.read(togetherHoldProvider);
        await settle(tester);
        expect(container.read(togetherHoldProvider), TogetherHold.none);
        await tester.runAsync(
          () => container.read(togetherProvider.notifier).restore(_kept),
        );
        await settle(tester);
        await tap(tester, key('partner-stop'));
        expect(
          find.text(
            'What you wrote to each other here is deleted from this phone.',
          ),
          findsOneWidget,
        );
        expect(on(), isTrue);
        if (!clear) await tap(tester, key('partner-end-clear'));
        await tap(tester, key('partner-end-confirm'));
        expect(container.read(togetherProvider).requireValue.isEmpty, clear);
        expect(
          container.read(partnerLiveProvider).requireValue.sharing,
          isEmpty,
        );
        await close(tester);
      });
    }
  });

  testWidgets('every new page fits 320 px at 200% text, light and dark', (
    tester,
  ) async {
    final storage = MemoryPartnerStorage();
    await join(tester, storage);
    await const TogetherStore().save(_kept);
    for (final dark in [false, true]) {
      final container = await open(
        tester,
        AppRoutes.partnerDashboard,
        storage: storage,
        size: const Size(320, 9000),
        textScale: 2,
        dark: dark,
      );
      for (final opener in ['room-heat', 'partner-more-help']) {
        await tap(tester, key(opener));
        expect(tester.takeException(), isNull, reason: opener);
        await back(tester);
      }
      await tap(tester, key('partner-tab-learn'));
      for (final topic in partnerTopics) {
        await tap(tester, key('partner-topic-${topic.id}'));
        for (var i = 1; i < topic.cards.length; i++) {
          await tap(tester, key('partner-topic-next'));
        }
        await tap(tester, key('partner-topic-next'));
        expect(tester.takeException(), isNull, reason: topic.id);
        if (find.byType(PartnerTopicScreen).evaluate().isNotEmpty) {
          await back(tester);
        }
      }
      await tap(tester, key('partner-tab-us'));
      expect(tester.takeException(), isNull);
      await tap(tester, key('partner-us-connection'));
      expect(tester.takeException(), isNull);
      await tap(tester, key('partner-disconnect'));
      expect(tester.takeException(), isNull);
      await back(tester);
      for (final path in [AppRoutes.partner, TogetherPaths.home]) {
        container.read(appRouterProvider).go(path);
        await settle(tester);
        expect(tester.takeException(), isNull, reason: path);
      }
      await close(tester);
    }
  });
}
