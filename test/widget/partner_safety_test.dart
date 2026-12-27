// Who can open what: the same page for every kind of silence, the app lock
// before sharing, no partner page for first period mode or under 18, and
// "Sharing safely".

import 'dart:convert';

import 'package:cyclecare/core/router/app_router.dart';
import 'package:cyclecare/core/services/security_service.dart';
import 'package:cyclecare/features/health/application/help_region_controller.dart';
import 'package:cyclecare/features/health/domain/help_lines.dart';
import 'package:cyclecare/features/health/presentation/get_help_sheet.dart';
import 'package:cyclecare/features/partner/application/partner_closed.dart';
import 'package:cyclecare/features/partner/application/partner_policy.dart';
import 'package:cyclecare/features/partner/application/partner_share_settings_controller.dart';
import 'package:cyclecare/features/partner/data/partner_repository.dart';
import 'package:cyclecare/features/partner/domain/partner_share_code.dart';
import 'package:cyclecare/features/partner/domain/partner_share_settings.dart';
import 'package:cyclecare/features/partner/partner_hub_screen.dart';
import 'package:cyclecare/features/partner/partner_shell.dart';
import 'package:cyclecare/features/partner/safety/abuse_lines.dart';
import 'package:cyclecare/features/partner/safety/sharing_safely_screen.dart';
import 'package:cyclecare/features/settings/application/app_lock_controller.dart';
import 'package:cyclecare/features/stages/application/first_period_controller.dart';
import 'package:cyclecare/features/tracking/domain/life_stage.dart';
import 'package:cyclecare/features/pet/pet_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_partner_server.dart';
import '../support/fake_security.dart';
import '../support/memory_partner_storage.dart';
import '../support/partner_app.dart';

Finder key(String value) => find.byKey(ValueKey(value));

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 40)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await settle(tester);
}

void main() {
  late FakePartnerServer server;
  late SecurityService security;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    server = FakePartnerServer();
    security = SecurityService(
      localAuth: FakeAuth(),
      hasher: const FastHasher(),
    );
  });

  PartnerRepository phone(MemoryPartnerStorage storage) => PartnerRepository(
    config: fakePartnerConfig,
    storage: storage,
    client: server.client(),
  );

  PartnerSnapshot update({bool expired = false}) {
    final now = DateTime.now();
    return PartnerSnapshot(
      createdAt: now.subtract(Duration(days: expired ? 40 : 0)),
      expiresAt: now.add(Duration(days: expired ? -5 : 30)),
      day: now.subtract(Duration(days: expired ? 40 : 0)),
      ownerName: 'Asha',
      cycleDay: 12,
      mood: 'Calm',
    );
  }

  /// Two linked phones, the partner's holding one update.
  Future<(PartnerRepository, MemoryPartnerStorage, MemoryPartnerStorage)> link(
    WidgetTester tester, {
    bool expired = false,
  }) async {
    final ownerStorage = MemoryPartnerStorage();
    final storage = MemoryPartnerStorage();
    final asha = phone(ownerStorage);
    await tester.runAsync(() async {
      final sam = phone(storage);
      final invite = await asha.createCode();
      await sam.redeem(invite.code!, 'Sam');
      await asha.refresh();
      await asha.respond(invite.id, approve: true);
      await asha.publish(invite.id, update(expired: expired));
      await sam.refresh();
    });
    return (asha, ownerStorage, storage);
  }

  Future<void> show(
    WidgetTester tester,
    Widget home, {
    MemoryPartnerStorage? storage,
    List<Override> overrides = const [],
    Size size = const Size(400, 4200),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      initialLocation: '/start',
      routes: [
        GoRoute(path: '/start', builder: (_, __) => home),
        GoRoute(path: AppRoutes.home, builder: (_, __) => const Text('HOME')),
        GoRoute(
          path: AppRoutes.partnerSafety,
          builder: (_, __) => const SharingSafelyScreen(),
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          ...partnerOverrides(server: server, storage: storage),
          securityServiceProvider.overrideWithValue(security),
          ...overrides,
        ],
        child: RepaintBoundary(
          key: const ValueKey('whole-app'),
          child: MaterialApp.router(routerConfig: router),
        ),
      ),
    );
    await settle(tester);
  }

  /// Every word on every tab of the partner's app.
  Future<List<String>> read(WidgetTester tester) async {
    final words = <String>[];
    for (final tab in ['today', 'calendar', 'learn', 'us']) {
      await tap(tester, key('partner-tab-$tab'));
      words.add('[$tab]');
      for (final text in tester.widgetList<Text>(find.byType(Text))) {
        words.add(
          (text.data ?? text.textSpan!.toPlainText())
          // Every pair of phones has its own safety number.
          .replaceAll(RegExp(r'\d{3} \d{3}'), 'number'),
        );
      }
      for (final icon in tester.widgetList<Icon>(find.byType(Icon))) {
        words.add('${icon.icon}');
      }
    }
    // And the page behind "Connection".
    await tap(tester, key('partner-tab-today'));
    await tap(tester, key('partner-connection'));
    for (final text in tester.widgetList<Text>(find.byType(Text))) {
      words.add(
        (text.data ?? text.textSpan!.toPlainText()).replaceAll(
          RegExp(r'\d{3} \d{3}'),
          'number',
        ),
      );
    }
    return words;
  }

  /// Every tab and the page about the connection, as they are drawn.
  Future<List<int>> draw(WidgetTester tester) async {
    final prints = <int>[];
    Future<void> print() async {
      final box = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('whole-app')),
      );
      final bytes = await tester.runAsync(() async {
        final image = await box.toImage();
        final data = await image.toByteData();
        image.dispose();
        return data!.buffer.asUint8List();
      });
      prints.add(Object.hashAll(bytes!));
    }

    for (final tab in ['calendar', 'learn', 'us', 'today']) {
      await tap(tester, key('partner-tab-$tab'));
      await tester.pumpAndSettle(const Duration(milliseconds: 100));
      await print();
    }
    return prints;
  }

  testWidgets('4. paused, held, stopped, expired and offline are one page', (
    tester,
  ) async {
    // The companion looks where it likes, the same on every page. Without it only
    // the page itself can differ.
    SharedPreferences.setMockInitialValues({
      'cc.companion.v2': jsonEncode(
        const CompanionState(visibility: CompanionVisibility.hide).toJson(),
      ),
    });
    final pages = <String, List<String>>{};
    final pictures = <String, List<int>>{};
    for (final state in ['paused', 'held', 'stopped', 'expired', 'offline']) {
      server = FakePartnerServer();
      final (asha, _, storage) = await link(
        tester,
        // Offline with an update that has run out. Before that the last update
        // stays, whatever the other side did.
        expired: state == 'expired' || state == 'offline',
      );
      final id = asha.links.single.id;
      await tester.runAsync(
        () async => switch (state) {
          // A hold withdraws the update exactly like a pause.
          'paused' || 'held' => await asha.pause(id),
          'stopped' || 'offline' => await asha.unlink(id),
          _ => null,
        },
      );
      if (state == 'offline') server.offline = true;
      await show(tester, const PartnerShell(), storage: storage);
      pictures[state] = await draw(tester);
      pages[state] = await read(tester);
      await tester.pumpWidget(const SizedBox());
    }
    expect(pages['paused'], contains('No update right now'));
    for (final MapEntry(key: state, value: page) in pages.entries) {
      expect(page, pages['paused'], reason: state);
      // Not only the words: every pixel.
      expect(pictures[state], pictures['paused'], reason: state);
    }
    expect(pictures['paused']!.toSet(), hasLength(4), reason: 'it did draw');
    expect(
      pages['paused']!.join(' ').toLowerCase(),
      isNot(matches(r'paused|stopped|ended|waiting|not connected|\d\d:\d\d')),
    );
  });

  testWidgets('offline, a stop and a pause cannot be told apart either', (
    tester,
  ) async {
    final pages = <List<String>>[];
    for (final stop in [false, true]) {
      server = FakePartnerServer();
      final (asha, _, storage) = await link(tester);
      final id = asha.links.single.id;
      await tester.runAsync(() => stop ? asha.unlink(id) : asha.pause(id));
      server.offline = true;
      await show(tester, const PartnerShell(), storage: storage);
      pages.add(await read(tester));
      await tester.pumpWidget(const SizedBox());
    }
    expect(pages.first, contains('Calm'));
    expect(pages.first, pages.last);
    expect(pages.first.join(' '), contains('Updated today'));
  });

  Map<String, Object> agreed({DateTime? at}) => {
    PartnerShareSettingsController.storageKey: PartnerShareSettings(
      categories: const {PartnerCategory.phase},
      consentedAt: at ?? DateTime.now(),
      consentedStage: 'cycles',
    ).encode(),
  };

  Future<void> pin(WidgetTester tester, String digits) async {
    for (final digit in digits.split('')) {
      await tester.tap(find.text(digit).last);
      await tester.pump();
    }
    await tester.tap(find.bySemanticsLabel('Continue'));
    await settle(tester);
  }

  testWidgets('the app lock is asked before a code, an approval and more, and '
      'never before less', (tester) async {
    await security.setPin('4826');
    await show(
      tester,
      const PartnerHubScreen(),
      storage: MemoryPartnerStorage(),
    );
    await tap(tester, key('partner-start'));
    await tap(tester, key('partner-choose-done'));
    expect(find.text('Enter your PIN'), findsOneWidget);
    await pin(tester, '1111');
    expect(server.calls, isEmpty, reason: 'a wrong PIN makes no code');
    await pin(tester, '4826');
    expect(server.count('create_code'), 1);
    await tester.pumpWidget(const SizedBox());

    server = FakePartnerServer();
    final asha = MemoryPartnerStorage();
    await tester.runAsync(() async {
      final invite = await phone(asha).createCode();
      await phone(MemoryPartnerStorage()).redeem(invite.code!, 'Sam');
    });
    SharedPreferences.setMockInitialValues({
      ...agreed(),
      'cyclecare.lock_enabled': true,
      'cyclecare.lock_type': 'pin',
    });
    await tester.runAsync(phone(asha).refresh);
    await show(tester, const PartnerHubScreen(), storage: asha);
    await tester.runAsync(() async {
      final owner = phone(asha);
      await owner.load();
      await owner.refresh();
    });
    await show(tester, const PartnerHubScreen(), storage: asha);
    await tap(tester, key('partner-approve'));
    expect(server.count('respond'), 0);
    await pin(tester, '4826');
    expect(server.count('respond'), 1);

    PartnerShareSettings saved() => ProviderScope.containerOf(
      tester.element(find.byType(PartnerHubScreen)),
    ).read(partnerShareSettingsProvider).requireValue;
    // Just answered, so one more switch does not ask again.
    await tap(tester, key('partner-choose-mood'));
    expect(find.text('Enter your PIN'), findsNothing);
    expect(saved().categories, contains(PartnerCategory.mood));

    // A fresh start of the app does ask, but not to share less or to pause.
    await show(tester, const PartnerHubScreen(), storage: asha);
    await tap(tester, key('partner-choose-mood'));
    expect(find.text('Enter your PIN'), findsNothing);
    expect(saved().categories, isNot(contains(PartnerCategory.mood)));
    await tap(tester, key('partner-pause'));
    expect(saved().paused, isTrue);
    await tap(tester, key('partner-choose-mood'));
    expect(find.text('Enter your PIN'), findsOneWidget);
    expect(saved().categories, isNot(contains(PartnerCategory.mood)));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('"Still right?" lists what is shared, once it is time', (
    tester,
  ) async {
    final (_, owner, _) = await link(tester);
    SharedPreferences.setMockInitialValues(agreed());
    await show(tester, const PartnerHubScreen(), storage: owner);
    expect(key('partner-review'), findsNothing);

    SharedPreferences.setMockInitialValues(
      agreed(at: DateTime.now().subtract(const Duration(days: 8))),
    );
    await show(tester, const PartnerHubScreen(), storage: owner);
    expect(key('partner-review'), findsOneWidget);
    expect(find.text('Sam sees this'), findsOneWidget);
    expect(find.text('Still right?'), findsOneWidget);
    // In the middle, clear of the page title.
    await Scrollable.ensureVisible(
      tester.element(key('partner-review-right')),
      alignment: 0.5,
    );
    await tester.pump();
    await tester.tap(key('partner-review-right'));
    await settle(tester);
    expect(key('partner-review'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('first period mode: no page and no code, and an existing link '
      'waits for the owner, also afterwards', (tester) async {
    final (_, owner, _) = await link(tester);
    SharedPreferences.setMockInitialValues(agreed());
    await show(tester, const PartnerHubScreen(), storage: owner);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(PartnerHubScreen)),
    );
    expect(container.read(partnerHeldProvider), isFalse);
    expect(container.read(partnerOutgoingProvider), isA<OutgoingSnapshot>());

    final mode = container.read(firstPeriodModeProvider.notifier);
    await tester.runAsync(mode.turnOn);
    await settle(tester);
    expect(container.read(partnerClosedProvider), PartnerClosed.firstPeriods);
    expect(container.read(partnerOutgoingProvider), isA<OutgoingNothing>());
    expect(container.read(ownerSnapshotProvider), isNull);
    final settings = container.read(partnerShareSettingsProvider.notifier);
    await settings.noteHeld(const EstimatePolicy(stage: LifeStage.cycling));

    await tester.runAsync(mode.turnOff);
    await settle(tester);
    expect(container.read(partnerClosedProvider), isNull);
    expect(container.read(partnerHeldProvider), isTrue);
    expect(container.read(partnerOutgoingProvider), isA<OutgoingNothing>());
    await tester.pumpWidget(const SizedBox());
  });

  group('Sharing safely', () {
    testWidgets('is a plain row on both people’s pages and Leave goes Home', (
      tester,
    ) async {
      final (_, owner, partner) = await link(tester);
      SharedPreferences.setMockInitialValues(agreed());
      for (final (page, storage) in [
        (const PartnerHubScreen(), owner),
        (const PartnerShell(), partner),
      ]) {
        await show(tester, page, storage: storage);
        if (page is PartnerShell) {
          await tap(tester, key('partner-tab-us'));
          await tap(tester, key('partner-us-connection'));
        }
        await tap(tester, key('partner-safety'));
        expect(find.byType(SharingSafelyScreen), findsOneWidget);
        await tap(tester, key('safety-leave'));
        expect(find.text('HOME'), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('keeps nothing: not the visit, not the country', (
      tester,
    ) async {
      final opened = <Uri>[];
      final prefs = await SharedPreferences.getInstance();
      await show(
        tester,
        const SharingSafelyScreen(),
        overrides: [
          deviceCountryProvider.overrideWithValue('US'),
          helpLauncherProvider.overrideWithValue((uri) async {
            opened.add(uri);
            return true;
          }),
        ],
      );
      final before = {for (final k in prefs.getKeys()) k: prefs.get(k)};
      expect(find.textContaining('1-800-799-7233'), findsOneWidget);
      await tap(tester, key('safety-country'));
      await tap(tester, find.text('United Kingdom'));
      expect(find.text('0808\u00A02000\u00A0247'), findsOneWidget);
      expect(find.textContaining('For men'), findsOneWidget);
      await tap(tester, find.text('0808\u00A02000\u00A0247'));
      expect(opened.single.toString(), 'tel:08082000247');
      expect({for (final k in prefs.getKeys()) k: prefs.get(k)}, before);
      expect(server.calls, isEmpty);
    });

    test('every line names an official page', () {
      const official = {
        'www.gov.uk', 'www.nhs.uk', 'www.gov.ie', 'www.ncw.gov.in',
        'www.1800respect.org.au', 'www.thehotline.org', //
      };
      for (final region in helpRegions) {
        for (final line in abuseLinesFor(region)) {
          expect(official, contains(Uri.parse(line.source).host));
          expect(line.dialable, isNotEmpty);
        }
      }
      // Not confirmed, so not guessed.
      expect(abuseLinesFor(helpRegionFor('FR')), isEmpty);
      expect(abuseLinePageFor(helpRegionFor('CA')), contains('canada.ca'));
    });

    testWidgets('fits 320 px at 200% text', (tester) async {
      await show(
        tester,
        const MediaQuery(
          data: MediaQueryData(
            size: Size(320, 9000),
            textScaler: TextScaler.linear(2),
          ),
          child: SharingSafelyScreen(),
        ),
        size: const Size(320, 9000),
        overrides: [deviceCountryProvider.overrideWithValue('GB')],
      );
      expect(tester.takeException(), isNull);
    });
  });
}
