// The website's pictures of the app: real screens, one made-up person (Asha),
// one day (Saturday 26 December 2026, cycle day 23). See docs/site/shots/README.txt.
//
//   flutter test --dart-define=SHOTS=true docs/site/demo/shots_test.dart
import 'dart:io';

import 'package:cyclecare/features/app/cyclecare_app.dart';
import 'package:cyclecare/features/partner/data/partner_repository.dart';
import 'package:cyclecare/features/partner/domain/partner_help.dart';
import 'package:cyclecare/features/partner/domain/partner_share_code.dart';
import 'package:cyclecare/features/partner/domain/partner_share_settings.dart';
import 'package:cyclecare/features/partner/application/partner_policy.dart';
import 'package:cyclecare/features/partner/application/partner_share_settings_controller.dart';
import 'package:cyclecare/features/partner/partner_choose_screen.dart';
import 'package:cyclecare/features/partner/partner_flows.dart';
import 'package:cyclecare/features/partner/partner_shell.dart';
import 'package:cyclecare/features/pet/presentation/garden_screen.dart';
import 'package:cyclecare/features/quick_words/quick_words.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../test/shots/log_insights_seeds.dart';
import '../../../test/shots/shot_harness.dart';
import '../../../test/support/fake_partner_server.dart';
import '../../../test/support/home_seeds.dart';
import '../../../test/support/memory_partner_storage.dart';
import '../../../test/support/partner_app.dart';

Map<String, Object> _asha(Map<String, Object> prefs) => prefs.map(
  (k, v) => MapEntry(k, v is String ? v.replaceAll('"Ava"', '"Asha"') : v),
);

Map<String, Object> _agreed() => {
  ..._asha(ShotSeed.typical()),
  PartnerShareSettingsController.storageKey: PartnerShareSettings(
    categories: const {
      ...PartnerShareSettings.suggestedCategories,
      PartnerCategory.name,
      PartnerCategory.help,
    },
    helps: const {HelpIdea.heat, HelpIdea.rest},
    consentedAt: DateTime(2026, 12, 1),
    consentedStage: 'cycles',
  ).encode(),
};

Future<MemoryPartnerStorage> _partner(
  FakePartnerServer server,
  PartnerSnapshot snapshot,
) async {
  final partner = MemoryPartnerStorage();
  PartnerRepository phone(MemoryPartnerStorage storage) => PartnerRepository(
    config: fakePartnerConfig,
    storage: storage,
    client: server.client(),
  );
  final asha = phone(MemoryPartnerStorage());
  final sam = phone(partner);
  final invite = await asha.createCode();
  await sam.redeem(invite.code!, 'Sam');
  await asha.refresh();
  await asha.respond(invite.id, approve: true);
  await asha.publish(invite.id, snapshot);
  await sam.refresh();
  return partner;
}

/// The code is set in the phone's own monospace, which a test has not got.
Future<void> _loadMono() async {
  final file = File(const String.fromEnvironment('MONO'));
  if (!file.existsSync()) return;
  await (FontLoader('monospace')..addFont(
        file.readAsBytes().then((b) => ByteData.sublistView(b)),
      ))
      .load();
}

class _SheetOpener extends ConsumerWidget {
  const _SheetOpener();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(ownerSnapshotProvider);
    return Scaffold(
      body: Center(
        child: TextButton(
          onPressed: () => showPartnerShareSheet(context, ref),
          child: const Text(''),
        ),
      ),
    );
  }
}

void main() {
  final now = DateTime.now();
  DateTime day(int n) => DateTime(now.year, now.month, now.day + n);
  final sees = PartnerSnapshot(
    createdAt: now,
    expiresAt: day(7),
    ownerName: 'Asha',
    part: PartnerPart.between,
    cycleDay: 23,
    nextPeriod: day(6),
    nextPeriodEarliest: day(4),
    nextPeriodLatest: day(8),
    supportTip: 'x',
    helps: const [HelpIdea.heat, HelpIdea.rest],
  );
  final quiet = PartnerSnapshot(
    createdAt: now,
    expiresAt: day(7),
    ownerName: 'Asha',
    noEstimate: true,
    supportTip: 'x',
  );

  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';
    Future<void> app(
      WidgetTester t,
      String slot,
      String route,
      Map<String, Object> prefs, [
      Future<void> Function()? act,
    ]) async {
      await pumpShotApp(t, route: route, dark: dark, prefs: _asha(prefs));
      await act?.call();
      await captureShot(t, 'web-$slot-$mode');
      expect(find.byType(CycleCareApp), findsOneWidget);
    }

    testShot('today $mode', (t) => app(t, 'today', '/home', ShotSeed.typical()));
    testShot(
      'late $mode',
      (t) => app(t, 'late', '/home', homeSeed(cycleDay: 32)),
    );
    testShot(
      'calendar $mode',
      (t) => app(t, 'calendar', '/calendar', ShotSeed.typical()),
    );
    testShot(
      'trend $mode',
      (t) => app(t, 'trend', '/insights', cyclesSeed(regular), () async {
        await t.tap(find.byKey(const ValueKey('insights-part-Trend')));
        await settleShot(t);
      }),
    );
    testShot(
      'report $mode',
      (t) => app(t, 'report', '/health-report', cyclesSeed(regular)),
    );
    testShot('words $mode', (t) async {
      await pumpShotScreen(t, const QuickWordsScreen(), dark: dark);
      await t.enterText(
        find.byKey(const ValueKey('quick-words-field')),
        'bad cramps since morning, sad, slept 6 hours, took ibuprofen',
      );
      await settleShot(t, frames: 4);
      await captureShot(t, 'web-words-$mode');
    });
    final states = {for (final (name, prefs) in homeStates()) name: prefs};
    for (final (slot, state) in const [
      ('stage-periods', 'period-3'),
      ('stage-irregular', 'irregular'),
      ('stage-conceive', 'conceive'),
      ('stage-pregnant', 'pregnant'),
      ('stage-after-loss', 'after-loss'),
      ('stage-perimenopause', 'perimenopause'),
      ('stage-off', 'predictions-off'),
    ]) {
      testShot('$slot $mode', (t) => app(t, slot, '/home', states[state]!));
    }
    testShot('partner choose $mode', (t) async {
      await pumpShotScreen(
        t,
        const PartnerChooseScreen(purpose: PartnerChoosePurpose.sendSnapshot),
        dark: dark,
        prefs: _agreed(),
        overrides: partnerOverrides().sublist(0, 4),
      );
      await captureShot(t, 'web-partner-choose-$mode');
    });
    testShot('one-off $mode', (t) async {
      await t.runAsync(_loadMono);
      await pumpShotScreen(
        t,
        const _SheetOpener(),
        dark: dark,
        prefs: _agreed(),
        overrides: partnerOverrides().sublist(0, 4),
      );
      await t.tap(find.byType(TextButton));
      await settleShot(t);
      await captureShot(t, 'web-one-off-$mode');
    });
    for (final (slot, snapshot) in [('sees', sees), ('quiet', quiet)]) {
      testShot('partner $slot $mode', (t) async {
        final server = FakePartnerServer();
        final phone = await t.runAsync(() => _partner(server, snapshot));
        await pumpShotScreen(
          t,
          const PartnerShell(),
          dark: dark,
          overrides: partnerOverrides(server: server, storage: phone),
        );
        await captureShot(t, 'web-partner-$slot-$mode');
      });
    }
    testShot('garden $mode', (t) async {
      await pumpShotScreen(
        t,
        const GardenScreen(),
        dark: dark,
        prefs: _asha(ShotSeed.typical()),
      );
      await captureShot(t, 'web-garden-$mode');
    });
  }
}
