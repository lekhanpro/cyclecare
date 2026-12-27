// The partner pages as a room, in its four lights and both appearances.
// Run with --dart-define=SHOTS=true; writes build/shots/room-*.png.
import 'package:cyclecare/core/providers/today_provider.dart';
import 'package:cyclecare/features/partner/data/partner_repository.dart';
import 'package:cyclecare/features/partner/data/partner_storage.dart';
import 'package:cyclecare/features/partner/domain/partner_about.dart';
import 'package:cyclecare/features/partner/domain/partner_help.dart';
import 'package:cyclecare/features/partner/domain/partner_share_code.dart';
import 'package:cyclecare/features/partner/partner_shell.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_partner_server.dart';
import '../support/memory_partner_storage.dart';
import '../support/partner_app.dart';
import 'shot_harness.dart';

PartnerSnapshot _snapshot({String? note = 'Quiet evening tonight?'}) {
  final now = DateTime.now();
  DateTime day(int n) => DateTime(now.year, now.month, now.day + n);
  return PartnerSnapshot(
    createdAt: now,
    expiresAt: day(30),
    ownerName: 'Asha',
    cycleDay: 24,
    part: PartnerPart.between,
    nextPeriod: day(5),
    nextPeriodEarliest: day(3),
    nextPeriodLatest: day(7),
    periods: [
      SharedPeriod(day(-23), day(-19)),
      SharedPeriod(day(-51), day(-47)),
    ],
    mood: 'Calm, Tired',
    painLevel: 3,
    symptoms: const ['Bloating', 'Headache'],
    helps: const [HelpIdea.heat, HelpIdea.rest, HelpIdea.listen, HelpIdea.food],
    about: const {
      AboutLine.heatPad: 'Top shelf, behind the towels',
      AboutLine.notThis: 'Do not tell me to relax',
    },
    supportTip: 'x',
    note: note,
    noteDay: day(0),
  );
}

Future<MemoryPartnerStorage> _phone(
  FakePartnerServer server,
  PartnerSnapshot? snapshot,
) async {
  final partner = MemoryPartnerStorage();
  PartnerRepository phone(MemoryPartnerStorage storage) => PartnerRepository(
    config: fakePartnerConfig,
    storage: storage,
    client: server.client(),
  );
  final asha = phone(MemoryPartnerStorage()), sam = phone(partner);
  final invite = await asha.createCode();
  await sam.redeem(invite.code!, 'Sam');
  await asha.refresh();
  await asha.respond(invite.id, approve: true);
  if (snapshot != null) await asha.publish(invite.id, snapshot);
  await sam.refresh();
  return partner;
}

/// The hour on the wall, on the real date.
Override _at(int hour) => clockProvider.overrideWithValue(() {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day, hour, 10);
});

/// Pictures are decoded in real time.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 120)),
    );
    await settleShot(tester);
  }
}

void main() {
  Future<void> open(
    WidgetTester tester, {
    required int hour,
    bool dark = false,
    PartnerSnapshot? snapshot,
    double height = 915,
    double width = 412,
    double textScale = 1,
  }) async {
    final server = FakePartnerServer();
    final storage = await tester.runAsync(() => _phone(server, snapshot));
    await pumpShotScreen(
      tester,
      const PartnerShell(),
      dark: dark,
      overrides: [
        ...partnerOverrides(server: server, storage: storage),
        _at(hour),
      ],
      width: width,
      height: height,
      textScale: textScale,
    );
    await _settle(tester);
  }

  for (final (name, hour, dark) in const [
    ('day', 13, false),
    ('golden', 17, false),
    ('dusk', 20, false),
    ('night', 23, false),
    ('dark', 13, true),
  ]) {
    testShot('room today $name', (tester) async {
      await open(tester, hour: hour, dark: dark, snapshot: _snapshot());
      await captureShot(tester, 'room-today-$name');
    });
  }

  for (final (name, hour) in const [('day', 13), ('night', 23)]) {
    testShot('room today page $name', (tester) async {
      await open(tester, hour: hour, snapshot: _snapshot(), height: 2500);
      await captureShot(tester, 'room-today-page-$name');
    });

    testShot('room offer $name', (tester) async {
      await open(tester, hour: hour, snapshot: _snapshot(), height: 1700);
      await tester.tap(find.byKey(const ValueKey('room-heat')));
      await _settle(tester);
      await captureShot(tester, 'room-offer-$name');
    });

    testShot('room tabs $name', (tester) async {
      await open(tester, hour: hour, snapshot: _snapshot(), height: 1700);
      for (final tab in ['calendar', 'learn', 'us']) {
        await tester.tap(find.byKey(ValueKey('partner-tab-$tab')));
        await _settle(tester);
        await captureShot(tester, 'room-$tab-$name');
      }
      await tester.tap(find.byKey(const ValueKey('partner-tab-learn')));
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('partner-topic-cramps')));
      await _settle(tester);
      await captureShot(tester, 'room-topic-$name');
      tester.state<NavigatorState>(find.byType(Navigator).first).pop();
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('partner-tab-today')));
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('partner-connection')));
      await _settle(tester);
      await captureShot(tester, 'room-connection-$name');
    });

    testShot('room join $name', (tester) async {
      await pumpShotScreen(
        tester,
        const PartnerShell(),
        dark: hour > 20,
        overrides: [...partnerOverrides(), _at(hour)],
        width: 412,
        height: 1100,
      );
      await _settle(tester);
      await captureShot(tester, 'room-join-$name');
    });

    testShot('room states $name', (tester) async {
      final now = DateTime.now();
      final run = now.add(const Duration(days: 20));
      // An update without dates, and one with nothing in it.
      for (final (state, snapshot) in [
        (
          'no-estimate',
          PartnerSnapshot(
            createdAt: now,
            expiresAt: run,
            ownerName: 'Asha',
            noEstimate: true,
            helps: const [HelpIdea.heat, HelpIdea.walk],
            mood: 'Calm',
          ),
        ),
        (
          'nothing-chosen',
          PartnerSnapshot(createdAt: now, expiresAt: run, ownerName: 'Asha'),
        ),
      ]) {
        await open(tester, hour: hour, snapshot: snapshot, height: 1700);
        await captureShot(tester, 'room-$state-$name');
        await tester.pumpWidget(const SizedBox());
      }
      // Without a code, and with a one-off from a chat. No server in either.
      for (final once in [false, true]) {
        await pumpShotScreen(
          tester,
          const PartnerShell(),
          dark: hour > 20,
          prefs: {...ShotSeed.typical(), PartnerKeys.lookAround: true},
          overrides: [...partnerOverrides(), _at(hour)],
          width: 412,
          height: 1700,
        );
        await _settle(tester);
        if (once) {
          final enter = find.byKey(const ValueKey('partner-enter-code'));
          await tester.ensureVisible(enter);
          await tester.tap(enter);
          await _settle(tester);
          await tester.enterText(
            find.byKey(const ValueKey('partner-long-code')),
            encodeShareCode(
              PartnerSnapshot(
                createdAt: now,
                expiresAt: now.add(const Duration(days: 7)),
                ownerName: 'Asha',
                cycleDay: 24,
                nextPeriod: DateTime(now.year, now.month, now.day + 5),
                helps: const [HelpIdea.heat, HelpIdea.walk],
              ),
            ),
          );
          final openIt = find.byKey(const ValueKey('partner-open-long'));
          await tester.ensureVisible(openIt);
          await tester.tap(openIt);
          await _settle(tester);
        }
        await captureShot(
          tester,
          'room-${once ? 'snapshot' : 'no-code'}-$name',
        );
        await tester.pumpWidget(const SizedBox());
      }
    });

    testShot('room quiet $name', (tester) async {
      await open(tester, hour: hour, height: 1500);
      await captureShot(tester, 'room-quiet-$name');
    });

    testShot('room help $name', (tester) async {
      await open(tester, hour: hour, snapshot: _snapshot(), height: 1900);
      final more = find.byKey(const ValueKey('partner-more-help'));
      await tester.ensureVisible(more);
      await tester.tap(more);
      await _settle(tester);
      await captureShot(tester, 'room-help-$name');
    });

    testShot('room large text $name', (tester) async {
      await open(
        tester,
        hour: hour,
        snapshot: _snapshot(),
        width: 320,
        height: 2600,
        textScale: 2,
      );
      await captureShot(tester, 'room-today-$name-320-large');
      for (final tab in ['calendar', 'learn', 'us']) {
        await tester.tap(find.byKey(ValueKey('partner-tab-$tab')));
        await _settle(tester);
        await captureShot(tester, 'room-$tab-$name-320-large');
      }
      expect(tester.takeException(), isNull);
    });
  }
}
