// Partner sharing redesign: owner hub (before and after setup), the live
// "what your partner sees" preview, and the supporter's Today and Calendar.
// Screenshots show layout only; behaviour is covered by partner_flows_test
// and partner_share_settings_test.
import 'dart:convert';

import 'package:cyclecare/features/partner/application/partner_share_settings_controller.dart';
import 'package:cyclecare/features/partner/data/partner_inbox_repository.dart';
import 'package:cyclecare/features/partner/domain/partner_share_code.dart';
import 'package:cyclecare/features/partner/domain/partner_share_settings.dart';
import 'package:cyclecare/features/partner/partner_flows.dart';
import 'package:cyclecare/features/partner/partner_hub_screen.dart';
import 'package:cyclecare/features/partner/partner_receiver_screen.dart';
import 'package:flutter_test/flutter_test.dart';

import 'shot_harness.dart';

Map<String, Object> _sharing() => {
      ...ShotSeed.typical(),
      PartnerShareSettingsController.storageKey: PartnerShareSettings(
        categories: {
          ...PartnerShareSettings.suggestedCategories,
          PartnerCategory.history,
          PartnerCategory.mood,
          PartnerCategory.name,
          PartnerCategory.note,
        },
        partnerName: 'Sam',
        note: 'Low energy this week — takeaway tonight?',
        historyWindow: PartnerHistoryWindow.threeCycles,
        consentedAt: DateTime(2026, 11, 1),
        lastSharedAt: DateTime.now().subtract(const Duration(hours: 3)),
      ).encode(),
    };

Map<String, Object> _received() {
  final today = ShotSeed.today;
  final snapshot = PartnerSnapshot(
    createdAt: DateTime.now().subtract(const Duration(minutes: 40)),
    expiresAt: DateTime.now().add(const Duration(days: 7)),
    ownerName: 'Ava',
    phase: 'Luteal',
    cycleDay: 23,
    nextPeriod: today.add(const Duration(days: 6)),
    nextPeriodEarliest: today.add(const Duration(days: 4)),
    nextPeriodLatest: today.add(const Duration(days: 8)),
    periods: [
      SharedPeriod(
        today.subtract(const Duration(days: 22)),
        today.subtract(const Duration(days: 18)),
      ),
      SharedPeriod(
        today.subtract(const Duration(days: 50)),
        today.subtract(const Duration(days: 46)),
      ),
    ],
    mood: 'Calm, Tired',
    supportTip: 'The days before a period can bring lower energy.',
    note: 'Low energy this week — takeaway tonight?',
  );
  return {
    ...ShotSeed.typical(),
    PartnerInboxRepository.key: jsonEncode([
      LocalPartnerUpdate(
        id: 'shot-update',
        snapshots: [snapshot],
        receivedAt: DateTime.now(),
      ).toJson(),
    ]),
  };
}

void main() {
  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';

    testShot('partner hub welcome $mode', (tester) async {
      await pumpShotScreen(tester, const PartnerHubScreen(),
          dark: dark, height: 1500);
      await captureShot(tester, 'partner-hub-welcome-$mode');
      expect(tester.takeException(), isNull);
    });

    testShot('partner hub sharing $mode', (tester) async {
      await pumpShotScreen(tester, const PartnerHubScreen(),
          dark: dark, prefs: _sharing(), height: 3200);
      await captureShot(tester, 'partner-hub-sharing-$mode');
      expect(tester.takeException(), isNull);
    });

    testShot('partner preview $mode', (tester) async {
      await pumpShotScreen(tester, const PartnerPreviewScreen(),
          dark: dark, prefs: _sharing(), height: 2000);
      await captureShot(tester, 'partner-preview-$mode');
      expect(tester.takeException(), isNull);
    });

    testShot('partner receiver today and calendar $mode', (tester) async {
      await pumpShotScreen(tester, const PartnerReceiverScreen(),
          dark: dark, prefs: _received(), height: 2200);
      await captureShot(tester, 'partner-receiver-today-$mode');
      await tester.tap(find.text('Calendar'));
      await settleShot(tester);
      await captureShot(tester, 'partner-receiver-calendar-$mode');
      expect(tester.takeException(), isNull);
    });

    testShot('partner hub large text $mode', (tester) async {
      await pumpShotScreen(tester, const PartnerHubScreen(),
          dark: dark, prefs: _sharing(), width: 320, textScale: 2, height: 5200);
      await captureShot(tester, 'partner-hub-sharing-$mode-320-large');
      expect(tester.takeException(), isNull);
    });
  }
}
