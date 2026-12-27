// Partner sharing: every state of the owner's page and of the partner's own
// dashboard. Screenshots show layout only; behaviour is covered by
// partner_flows_test and partner_live_controller_test.
import 'dart:convert';

import 'package:cyclecare/features/partner/application/partner_share_settings_controller.dart';
import 'package:cyclecare/features/partner/data/partner_repository.dart';
import 'package:cyclecare/features/partner/domain/partner_about.dart';
import 'package:cyclecare/features/partner/domain/partner_help.dart';
import 'package:cyclecare/features/partner/domain/partner_share_code.dart';
import 'package:cyclecare/features/partner/domain/partner_share_settings.dart';
import 'package:cyclecare/features/partner/partner_about_editor.dart';
import 'package:cyclecare/features/partner/partner_choose_screen.dart';
import 'package:cyclecare/features/partner/partner_hub_screen.dart';
import 'package:cyclecare/features/partner/partner_shell.dart';
import 'package:cyclecare/features/together/data/together_store.dart';
import 'package:cyclecare/features/together/domain/together_records.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_partner_server.dart';
import '../support/memory_partner_storage.dart';
import '../support/partner_app.dart';
import 'shot_harness.dart';

const _about = {
  AboutLine.comfortFood: 'Toast with too much butter',
  AboutLine.drink: 'Strong tea, no sugar',
  AboutLine.notThis: 'Do not tell me to relax',
};

PartnerSnapshot _snapshot() {
  final now = DateTime.now();
  DateTime day(int n) => DateTime(now.year, now.month, now.day + n);
  return PartnerSnapshot(
    createdAt: now,
    expiresAt: day(30),
    ownerName: 'Asha',
    phase: 'Luteal',
    cycleDay: 23,
    nextPeriod: day(6),
    nextPeriodEarliest: day(4),
    nextPeriodLatest: day(8),
    forecasts: [SharedPeriod(day(31), day(37)), SharedPeriod(day(58), day(66))],
    periods: [
      SharedPeriod(day(-22), day(-18)),
      SharedPeriod(day(-50), day(-46)),
    ],
    pmsStart: day(1),
    pmsEnd: day(5),
    mood: 'Calm, Tired',
    painLevel: 3,
    helps: const [HelpIdea.heat, HelpIdea.rest, HelpIdea.listen],
    supportTip: 'x',
    note: 'Quiet evening tonight?',
    noteDay: day(0),
    about: _about,
  );
}

Map<String, Object> _agreed() => {
  ...ShotSeed.typical(),
  PartnerShareSettingsController.storageKey: PartnerShareSettings(
    categories: const {
      ...PartnerShareSettings.suggestedCategories,
      PartnerCategory.mood,
      PartnerCategory.help,
      PartnerCategory.note,
      PartnerCategory.name,
      PartnerCategory.about,
    },
    helps: const {HelpIdea.heat, HelpIdea.rest},
    about: _about,
    note: 'Quiet evening tonight?',
    consentedAt: DateTime(2026, 11),
  ).encode(),
};

enum _Stage { invited, requested, active }

/// Two phones taken as far as [stage]; both storages are left as they are.
Future<(MemoryPartnerStorage, MemoryPartnerStorage)> _pair(
  FakePartnerServer server,
  _Stage stage,
) async {
  final ownerStorage = MemoryPartnerStorage();
  final partnerStorage = MemoryPartnerStorage();
  PartnerRepository phone(MemoryPartnerStorage storage) => PartnerRepository(
    config: fakePartnerConfig,
    storage: storage,
    client: server.client(),
  );
  final owner = phone(ownerStorage);
  final partner = phone(partnerStorage);
  final invite = await owner.createCode();
  if (stage != _Stage.invited) {
    await partner.redeem(invite.code!, 'Sam');
    await owner.refresh();
    await partner.refresh();
  }
  if (stage == _Stage.active) {
    await owner.respond(invite.id, approve: true);
    await owner.publish(invite.id, _snapshot());
    await partner.refresh();
    await partner.react(invite.id, PartnerReaction.thinking);
    await owner.refresh();
  }
  return (ownerStorage, partnerStorage);
}

void main() {
  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';

    testShot('partner hub before sharing $mode', (tester) async {
      await pumpShotScreen(
        tester,
        const PartnerHubScreen(),
        dark: dark,
        overrides: partnerOverrides(server: FakePartnerServer()),
      );
      await captureShot(tester, 'partner-hub-welcome-$mode');
    });

    testShot('partner choose $mode', (tester) async {
      await pumpShotScreen(
        tester,
        const PartnerChooseScreen(purpose: PartnerChoosePurpose.createCode),
        dark: dark,
        prefs: _agreed(),
        overrides: partnerOverrides(server: FakePartnerServer()),
        height: 2300,
      );
      await captureShot(tester, 'partner-choose-$mode');
    });

    testShot('partner about $mode', (tester) async {
      await pumpShotScreen(
        tester,
        const AboutEditorScreen(lines: _about, owner: true),
        dark: dark,
        height: 1500,
      );
      await captureShot(tester, 'partner-about-$mode');
    });

    testShot('partner about large text $mode', (tester) async {
      await pumpShotScreen(
        tester,
        const AboutEditorScreen(lines: _about, owner: false),
        dark: dark,
        width: 320,
        textScale: 2,
      );
      await captureShot(tester, 'partner-about-$mode-320-large');
      expect(tester.takeException(), isNull);
    });

    for (final stage in _Stage.values) {
      testShot('partner hub ${stage.name} $mode', (tester) async {
        final server = FakePartnerServer();
        final phones = await tester.runAsync(() => _pair(server, stage));
        await pumpShotScreen(
          tester,
          const PartnerHubScreen(),
          dark: dark,
          prefs: _agreed(),
          overrides: partnerOverrides(server: server, storage: phones!.$1),
          height: 2700,
        );
        await captureShot(tester, 'partner-hub-${stage.name}-$mode');
      });
    }

    testShot('partner join $mode', (tester) async {
      await pumpShotScreen(
        tester,
        const PartnerShell(),
        dark: dark,
        overrides: partnerOverrides(server: FakePartnerServer()),
      );
      await tester.enterText(
        find.byKey(const ValueKey('partner-code-field')),
        'K7QM4',
      );
      await captureShot(tester, 'partner-join-$mode');
    });

    testShot('partner waiting $mode', (tester) async {
      final server = FakePartnerServer();
      final phones = await tester.runAsync(
        () => _pair(server, _Stage.requested),
      );
      await pumpShotScreen(
        tester,
        const PartnerShell(),
        dark: dark,
        overrides: partnerOverrides(server: server, storage: phones!.$2),
      );
      await captureShot(tester, 'partner-waiting-$mode');
    });

    testShot('partner dashboard $mode', (tester) async {
      final server = FakePartnerServer();
      final phones = await tester.runAsync(() => _pair(server, _Stage.active));
      await pumpShotScreen(
        tester,
        const PartnerShell(),
        dark: dark,
        overrides: partnerOverrides(server: server, storage: phones!.$2),
        height: 2300,
      );
      for (final tab in ['today', 'calendar', 'learn', 'us']) {
        await tester.tap(find.byKey(ValueKey('partner-tab-$tab')));
        await settleShot(tester);
        await captureShot(tester, 'partner-dashboard-$tab-$mode');
      }
      Future<void> page(String opener, String name) async {
        final it = find.byKey(ValueKey(opener));
        await tester.ensureVisible(it);
        await settleShot(tester);
        await tester.tap(it);
        await settleShot(tester);
        await captureShot(tester, 'partner-$name-$mode');
      }

      Future<void> back() async {
        tester.state<NavigatorState>(find.byType(Navigator).first).pop();
        await settleShot(tester);
      }

      await page('partner-connection', 'connection');
      await page('partner-disconnect', 'disconnect');
      await back();
      await back();
      await tester.tap(find.byKey(const ValueKey('partner-tab-today')));
      await settleShot(tester);
      await page('partner-now-open', 'offer');
      await back();
      await page('partner-more-help', 'how-can-i-help');
      await back();
      await tester.tap(find.byKey(const ValueKey('partner-tab-learn')));
      await settleShot(tester);
      await page('partner-topic-pms', 'topic');
      await page('partner-topic-help', 'topic-help');
      await back();
    });

    testShot('partner quiet and Together asks $mode', (tester) async {
      final server = FakePartnerServer();
      final phones = await tester.runAsync(() async {
        final phones = await _pair(server, _Stage.active);
        final owner = PartnerRepository(
          config: fakePartnerConfig,
          storage: phones.$1,
          client: server.client(),
        );
        await owner.load();
        await owner.pause(owner.links.single.id);
        return phones;
      });
      await pumpShotScreen(
        tester,
        const PartnerShell(),
        dark: dark,
        prefs: {
          TogetherStore.storageKey: jsonEncode(
            TogetherStore.encode(
              TogetherRecords(
                kept: [
                  KeptThing(id: 'l', text: 'Soup', on: DateTime(2026, 5)),
                ],
              ),
            ),
          ),
        },
        overrides: partnerOverrides(server: server, storage: phones!.$2),
        height: 1500,
      );
      await captureShot(tester, 'partner-quiet-today-$mode');
      await tester.tap(find.byKey(const ValueKey('partner-tab-us')));
      await settleShot(tester);
      await captureShot(tester, 'partner-quiet-us-$mode');
    });

    testShot('partner dashboard large text $mode', (tester) async {
      final server = FakePartnerServer();
      final phones = await tester.runAsync(() => _pair(server, _Stage.active));
      await pumpShotScreen(
        tester,
        const PartnerShell(),
        dark: dark,
        overrides: partnerOverrides(server: server, storage: phones!.$2),
        width: 320,
        textScale: 2,
      );
      await captureShot(tester, 'partner-dashboard-$mode-320-large');
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -700));
      await settleShot(tester);
      await captureShot(tester, 'partner-now-$mode-320-large');
      await tester.tap(find.byKey(const ValueKey('partner-tab-us')));
      await settleShot(tester);
      await captureShot(tester, 'partner-us-$mode-320-large');
      expect(tester.takeException(), isNull);
    });
  }
}
