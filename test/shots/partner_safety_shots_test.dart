// Sharing safely, "Still right?", a held share and the closed page.
import 'package:cyclecare/features/health/application/help_region_controller.dart';
import 'package:cyclecare/features/partner/application/partner_closed.dart';
import 'package:cyclecare/features/partner/application/partner_share_settings_controller.dart';
import 'package:cyclecare/features/partner/data/partner_repository.dart';
import 'package:cyclecare/features/partner/domain/partner_share_code.dart';
import 'package:cyclecare/features/partner/domain/partner_share_settings.dart';
import 'package:cyclecare/features/partner/partner_hub_screen.dart';
import 'package:cyclecare/features/partner/partner_shell.dart';
import 'package:cyclecare/features/partner/safety/partner_gate.dart';
import 'package:cyclecare/features/partner/safety/sharing_safely_screen.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fake_partner_server.dart';
import '../support/memory_partner_storage.dart';
import '../support/partner_app.dart';
import 'shot_harness.dart';

Future<(MemoryPartnerStorage, MemoryPartnerStorage)> _pair(
  FakePartnerServer server,
  PartnerSnapshot snapshot,
) async {
  final owner = MemoryPartnerStorage();
  final partner = MemoryPartnerStorage();
  PartnerRepository phone(MemoryPartnerStorage storage) => PartnerRepository(
    config: fakePartnerConfig,
    storage: storage,
    client: server.client(),
  );
  final asha = phone(owner);
  final sam = phone(partner);
  final invite = await asha.createCode();
  await sam.redeem(invite.code!, 'Sam');
  await asha.refresh();
  await asha.respond(invite.id, approve: true);
  await asha.publish(invite.id, snapshot);
  await sam.refresh();
  return (owner, partner);
}

Map<String, Object> _agreed(int daysAgo) => {
  ...ShotSeed.typical(),
  PartnerShareSettingsController.storageKey: PartnerShareSettings(
    categories: const {
      ...PartnerShareSettings.suggestedCategories,
      PartnerCategory.mood,
    },
    consentedAt: DateTime.now().subtract(Duration(days: daysAgo)),
    consentedStage: 'cycles',
  ).encode(),
};

void main() {
  final now = DateTime.now();
  DateTime day(int n) => DateTime(now.year, now.month, now.day + n);
  final before = PartnerSnapshot(
    createdAt: now,
    expiresAt: day(30),
    ownerName: 'Asha',
    phase: null,
    part: PartnerPart.before,
    cycleDay: 25,
    nextPeriod: day(4),
    nextPeriodEarliest: day(2),
    nextPeriodLatest: day(6),
    supportTip: 'x',
  );
  final quiet = PartnerSnapshot(
    createdAt: now,
    expiresAt: day(30),
    ownerName: 'Asha',
    noEstimate: true,
    supportTip: 'x',
  );

  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';
    testShot('sharing safely $mode', (tester) async {
      await pumpShotScreen(
        tester,
        const SharingSafelyScreen(),
        dark: dark,
        overrides: [deviceCountryProvider.overrideWithValue('GB')],
        height: 1850,
      );
      await captureShot(tester, 'partner-safety-$mode');
    });
    testShot('sharing safely large $mode', (tester) async {
      await pumpShotScreen(
        tester,
        const SharingSafelyScreen(),
        dark: dark,
        overrides: [deviceCountryProvider.overrideWithValue('IE')],
        width: 320,
        textScale: 2,
        height: 3600,
      );
      await captureShot(tester, 'partner-safety-$mode-320-large');
      expect(tester.takeException(), isNull);
    });
    testShot('still right $mode', (tester) async {
      final server = FakePartnerServer();
      final phones = await tester.runAsync(() => _pair(server, before));
      await pumpShotScreen(
        tester,
        const PartnerHubScreen(),
        dark: dark,
        prefs: _agreed(9),
        overrides: partnerOverrides(server: server, storage: phones!.$1),
        height: 1100,
      );
      await captureShot(tester, 'partner-review-$mode');
    });
    testShot('closed $mode', (tester) async {
      final server = FakePartnerServer();
      final phones = await tester.runAsync(() => _pair(server, before));
      await pumpShotScreen(
        tester,
        const PartnerGate(child: PartnerHubScreen()),
        dark: dark,
        overrides: [
          ...partnerOverrides(server: server, storage: phones!.$1),
          partnerClosedProvider.overrideWithValue(PartnerClosed.firstPeriods),
        ],
      );
      await captureShot(tester, 'partner-closed-$mode');
    });
    for (final (name, snapshot) in [('before', before), ('quiet', quiet)]) {
      testShot('partner sees $name $mode', (tester) async {
        final server = FakePartnerServer();
        final phones = await tester.runAsync(() => _pair(server, snapshot));
        await pumpShotScreen(
          tester,
          const PartnerShell(),
          dark: dark,
          overrides: partnerOverrides(server: server, storage: phones!.$2),
          height: 1200,
        );
        await captureShot(tester, 'partner-sees-$name-$mode');
        await tester.tap(find.byKey(const ValueKey('partner-tab-us')));
        await settleShot(tester);
        await captureShot(tester, 'partner-sees-$name-us-$mode');
      });
    }
  }
}
