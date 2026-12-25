import 'package:cyclecare/features/partner/application/partner_live_controller.dart';
import 'package:cyclecare/features/partner/application/partner_share_settings_controller.dart';
import 'package:cyclecare/features/partner/data/partner_repository.dart';
import 'package:cyclecare/features/partner/data/partner_storage.dart';
import 'package:cyclecare/features/partner/domain/partner_link.dart';
import 'package:cyclecare/features/partner/domain/partner_share_code.dart';
import 'package:cyclecare/features/partner/domain/partner_share_settings.dart';
import 'package:cyclecare/features/partner/partner_hub_screen.dart';
import 'package:cyclecare/features/partner/partner_join_screen.dart';
import 'package:cyclecare/features/partner/partner_shell.dart';
import 'package:cyclecare/features/tracking/domain/life_stage.dart';
import 'package:cyclecare/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_partner_server.dart';
import '../support/memory_partner_storage.dart';
import '../support/partner_app.dart';

Finder key(String value) => find.byKey(ValueKey(value));

/// Pumps real time as well: pairing does real cryptography.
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

ProviderContainer containerOf(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(MaterialApp)));

void main() {
  late FakePartnerServer server;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    server = FakePartnerServer();
  });

  void size(WidgetTester tester, [Size size = const Size(400, 3200)]) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  PartnerRepository phone(MemoryPartnerStorage storage) => PartnerRepository(
    config: fakePartnerConfig,
    storage: storage,
    client: server.client(),
  );

  testWidgets('owner: choose, code, approve, connected, pause, stop', (
    tester,
  ) async {
    size(tester);
    await tester.pumpWidget(
      PartnerTestApp(home: const PartnerHubScreen(), server: server),
    );
    await settle(tester);
    await tap(tester, key('partner-start'));

    // Suggestions only. Fertility and feelings wait to be chosen.
    bool on(String wire) =>
        tester.widget<SwitchRow>(key('partner-choose-$wire')).value;
    expect([on('phase'), on('next_period'), on('support_tip')], everyElement(isTrue));
    expect(
      [on('mood'), on('fertile'), on('ovulation'), on('pain'), on('history')],
      everyElement(isFalse),
    );
    expect(find.text('Mood: Calm'), findsNothing);
    await tap(tester, key('partner-choose-mood'));
    expect(find.text('Mood: Calm'), findsOneWidget, reason: 'live preview');
    expect(server.calls, isEmpty, reason: 'nothing leaves before agreeing');

    // One tap to the code, one more to send it.
    await tap(tester, key('partner-choose-done'));
    final code = server.links.values.single['code'] as String;
    expect(
      find.text('${code.substring(0, 4)}-${code.substring(4)}'),
      findsOneWidget,
    );
    expect(find.textContaining('Works once. 23 h 59 min left.'), findsOneWidget);
    expect(key('partner-code-send'), findsOneWidget);

    final sam = phone(MemoryPartnerStorage());
    await tester.runAsync(() => sam.redeem(code, 'Sam'));
    final live = containerOf(tester).read(partnerLiveProvider.notifier);
    await tester.runAsync(live.sync);
    await settle(tester);
    expect(find.text('Sam wants to connect'), findsOneWidget);
    expect(server.count('publish'), 0);

    await tap(tester, key('partner-approve'));
    expect(find.textContaining('Last update sent'), findsOneWidget);
    await tester.runAsync(sam.refresh);
    expect(sam.links.single.snapshot!.mood, 'Calm');

    await tap(tester, key('partner-pause'));
    await tester.runAsync(live.sync);
    await settle(tester);
    expect(find.textContaining('Paused.'), findsOneWidget);
    await tester.runAsync(sam.refresh);
    expect(sam.links.single.snapshot, isNull);

    await tap(tester, key('partner-stop'));
    await tester.tap(find.text('Stop sharing').last);
    await settle(tester);
    expect(key('partner-start'), findsOneWidget);
    expect(server.links.values.single['state'], 'ended');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('owner: a pregnancy asks before anything else is shared', (
    tester,
  ) async {
    size(tester);
    await tester.pumpWidget(
      PartnerTestApp(home: const PartnerHubScreen(), server: server),
    );
    await settle(tester);
    final container = containerOf(tester);
    await container
        .read(partnerShareSettingsProvider.notifier)
        .agree(
          const PartnerShareSettings(categories: {PartnerCategory.mood}),
          stage: const EstimatePolicy(stage: LifeStage.cycling),
        );
    await settle(tester);
    expect(key('partner-held-continue'), findsNothing);
    container.read(testPolicyProvider.notifier).state = const EstimatePolicy(
      stage: LifeStage.pregnant,
      pause: EstimatePause.pregnancy,
      period: false,
      fertility: false,
      late: false,
    );
    await settle(tester);
    expect(find.textContaining('no cycle or period dates are shared'), findsOneWidget);
    await tap(tester, key('partner-held-continue'));
    expect(key('partner-held-continue'), findsNothing);
  });

  testWidgets('a build without a server offers a snapshot and says so', (
    tester,
  ) async {
    size(tester);
    await tester.pumpWidget(const PartnerTestApp(home: PartnerHubScreen()));
    await settle(tester);
    expect(find.textContaining('does not update'), findsOneWidget);
    await tap(tester, key('partner-start'));
    expect(find.text('Make a snapshot code'), findsOneWidget);
    expect(find.textContaining('encrypted'), findsNothing);
    await tap(tester, key('partner-choose-done'));
    expect(find.textContaining('It is not encrypted.'), findsOneWidget);
    final code = tester.widget<Text>(key('partner-share-code')).data!;
    final snapshot = decodeShareCode(code);
    expect(snapshot.cycleDay, 3);
    expect(snapshot.mood, isNull);
  });

  testWidgets('partner: eight boxes, then waiting, then their own dashboard', (
    tester,
  ) async {
    size(tester);
    final asha = phone(MemoryPartnerStorage());
    final invite = await tester.runAsync(asha.createCode);
    await tester.pumpWidget(
      PartnerTestApp(home: const PartnerShell(), server: server),
    );
    await settle(tester);
    expect(find.byType(PartnerJoinScreen), findsOneWidget);
    PrimaryButton connect() =>
        tester.widget<PrimaryButton>(key('partner-connect'));
    expect(connect().onPressed, isNull);

    await tester.enterText(key('partner-code-field'), 'k7qmo');
    await tester.pump();
    expect(find.text('0'), findsOneWidget, reason: 'an O is read as zero');
    // A wrong code says so and keeps the page.
    await tester.enterText(key('partner-code-field'), 'zzzzzzzz');
    await tap(tester, key('partner-connect'));
    expect(key('partner-join-error'), findsOneWidget);

    // The whole message pasted into the boxes.
    await tester.enterText(
      key('partner-code-field'),
      'Hi! Use ${invite!.code!.substring(0, 4)}-${invite.code!.substring(4)} ok?',
    );
    await settle(tester);
    expect(key('partner-join-error'), findsNothing);
    await tester.enterText(key('partner-join-name'), 'Sam');
    await tap(tester, key('partner-connect'));
    expect(find.text('Waiting for approval'), findsOneWidget);
    expect(
      (await SharedPreferences.getInstance()).getBool(
        PartnerKeys.startAsPartner,
      ),
      isTrue,
    );

    // The answer appears without touching anything.
    await tester.runAsync(asha.refresh);
    await tester.runAsync(() => asha.respond(invite.id, approve: true));
    final now = DateTime.now();
    await tester.runAsync(
      () => asha.publish(
        invite.id,
        PartnerSnapshot(
          createdAt: now,
          expiresAt: now.add(const Duration(days: 30)),
          ownerName: 'Asha',
          phase: 'Luteal',
          cycleDay: 20,
          mood: 'Tired',
          supportTip: 'x',
          note: 'Pizza tonight?',
        ),
      ),
    );
    final live = containerOf(tester).read(partnerLiveProvider.notifier);
    await tester.runAsync(live.sync);
    await settle(tester);
    expect(find.text('Luteal phase'), findsOneWidget);
    expect(find.text('Tired'), findsOneWidget);
    expect(find.text('Pizza tonight?'), findsOneWidget);
    expect(find.text('What would help'), findsOneWidget);

    await tap(tester, key('partner-tab-calendar'));
    expect(find.text('No dates here'), findsOneWidget);
    await tap(tester, key('partner-tab-learn'));
    expect(key('partner-article-cramps'), findsOneWidget);
    await tap(tester, key('partner-tab-us'));
    // What is not shared is not mentioned.
    expect(find.text('Mood'), findsOneWidget);
    expect(find.text('Pain level'), findsNothing);
    expect(find.text('Period estimate'), findsNothing);
    await tap(tester, key('partner-react-thinking'));
    await tester.runAsync(asha.refresh);
    expect(asha.links.single.reaction?.label, 'Thinking of you');

    await tap(tester, key('partner-disconnect'));
    await tester.tap(find.text('Disconnect').last);
    await settle(tester);
    expect(find.byType(PartnerJoinScreen), findsOneWidget);
    await tester.runAsync(asha.refresh);
    expect(asha.links.single.state, PartnerLinkState.ended);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('partner: a pause, a stop and a quiet day are neutral', (
    tester,
  ) async {
    size(tester);
    final asha = phone(MemoryPartnerStorage());
    final storage = MemoryPartnerStorage();
    final sam = phone(storage);
    await tester.runAsync(() async {
      final invite = await asha.createCode();
      await sam.load();
      await sam.redeem(invite.code!, '');
      await asha.refresh();
      await asha.respond(invite.id, approve: true);
      await sam.refresh();
    });
    await tester.pumpWidget(
      PartnerTestApp(
        home: const PartnerShell(),
        server: server,
        storage: storage,
      ),
    );
    await settle(tester);
    expect(find.text('No update right now'), findsOneWidget);
    await tester.runAsync(() => asha.pause(asha.links.single.id));
    final live = containerOf(tester).read(partnerLiveProvider.notifier);
    await tester.runAsync(live.sync);
    await settle(tester);
    expect(find.text('No update right now'), findsOneWidget);
    await tester.runAsync(() => asha.unlink(asha.links.single.id));
    await tester.runAsync(live.sync);
    await settle(tester);
    expect(find.text('Not connected any more'), findsOneWidget);
    expect(find.textContaining('stopped'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('partner: a one-off code pasted from a chat opens offline', (
    tester,
  ) async {
    size(tester);
    final now = DateTime.now();
    final code = encodeShareCode(
      PartnerSnapshot(
        createdAt: now,
        expiresAt: now.add(const Duration(days: 7)),
        ownerName: 'Asha',
        phase: 'Luteal',
        cycleDay: 20,
      ),
    );
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async => call.method == 'Clipboard.getData'
          ? {'text': 'Look:\n\n$code'}
          : null,
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await tester.pumpWidget(
      PartnerTestApp(home: const PartnerShell(), server: server),
    );
    await settle(tester);
    await tap(tester, key('partner-paste'));
    expect(find.text('Luteal phase'), findsOneWidget);
    expect(find.textContaining('one-off and does not update'), findsOneWidget);
    expect(server.calls, isEmpty);
  });

  testWidgets('every partner screen fits 320 px at 200% text', (tester) async {
    for (final dark in [false, true]) {
      final asha = phone(MemoryPartnerStorage());
      final storage = MemoryPartnerStorage();
      final sam = phone(storage);
      await tester.runAsync(() async {
        final invite = await asha.createCode();
        await sam.redeem(invite.code!, 'Sam');
        await asha.refresh();
        await asha.respond(invite.id, approve: true);
        final now = DateTime.now();
        DateTime day(int n) => DateTime(now.year, now.month, now.day + n);
        await asha.publish(
          invite.id,
          PartnerSnapshot(
            createdAt: now,
            expiresAt: day(30),
            ownerName: 'Asha',
            phase: 'Ovulation',
            cycleDay: 14,
            nextPeriod: day(14),
            nextPeriodEarliest: day(10),
            nextPeriodLatest: day(18),
            fertileStart: day(-4),
            fertileEnd: day(1),
            ovulation: day(0),
            pmsStart: day(8),
            pmsEnd: day(13),
            periods: [SharedPeriod(day(-13), day(-9))],
            mood: 'Tired, Irritable, Overwhelmed',
            symptoms: const ['Cramps', 'Headache', 'Bloating'],
            painLevel: 6,
            supportTip: 'x',
            note: 'Quiet evening tonight?',
          ),
        );
        await sam.refresh();
        // A second dashboard, so the chooser is drawn too.
        final other = phone(MemoryPartnerStorage());
        final second = await other.createCode();
        await sam.redeem(second.code!, '');
      });
      size(tester, const Size(320, 9000));
      await tester.pumpWidget(
        PartnerTestApp(
          key: UniqueKey(),
          home: const PartnerShell(),
          server: server,
          storage: storage,
          dark: dark,
          textScale: 2,
        ),
      );
      await settle(tester);
      for (final tab in ['calendar', 'learn', 'us', 'today']) {
        await tap(tester, key('partner-tab-$tab'));
      }
      expect(tester.takeException(), isNull);

      for (final home in <Widget>[
        const PartnerHubScreen(),
        const PartnerJoinScreen(),
      ]) {
        await tester.pumpWidget(
          PartnerTestApp(
            key: UniqueKey(),
            home: home,
            server: server,
            dark: dark,
            textScale: 2,
          ),
        );
        await settle(tester);
        if (home is PartnerHubScreen) {
          await tap(tester, key('partner-start'));
          for (final wire in ['history', 'help', 'note', 'mood']) {
            await tap(tester, key('partner-choose-$wire'));
          }
          await tap(tester, key('partner-choose-done'));
          expect(key('partner-code-send'), findsOneWidget);
        }
        expect(tester.takeException(), isNull);
      }
    }
    await tester.pumpWidget(const SizedBox());
  });
}
