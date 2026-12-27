// The partner's pages at rest: no frame is drawn while nobody touches them, also
// with the companion on the sill and on every tab.
import 'package:cyclecare/core/theme/app_motion.dart';
import 'package:cyclecare/core/theme/glass_quality.dart';
import 'package:cyclecare/features/partner/data/partner_storage.dart';
import 'package:cyclecare/features/partner/partner_shell.dart';
import 'package:cyclecare/features/partner/room/room_art.dart';
import 'package:cyclecare/features/pet/pet_models.dart';
import 'package:cyclecare/features/pet/presentation/pet_actor.dart';
import 'package:cyclecare/features/pet/rig/pet_assets.dart';
import 'package:cyclecare/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/partner_app.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({
      PartnerKeys.lookAround: true,
      'cc.companion.v2': '{"visibility":"${CompanionVisibility.show.name}"}',
    });
    RoomArt.pin();
  });

  Future<void> open(WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      for (final type in PetType.values) {
        await PetAssets.load(type);
      }
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: partnerOverrides(),
        child: const MaterialApp(
          home: MotionScope(
            reduced: false,
            child: GlassPreferences(
              reduceTransparency: false,
              tier: GlassTier.refractive,
              child: PartnerShell(),
            ),
          ),
        ),
      ),
    );
    for (var i = 0; i < 8; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> wait(WidgetTester tester, int seconds) async {
    for (var i = 0; i < seconds * 30; i++) {
      await tester.pump(const Duration(milliseconds: 1000 ~/ 30));
    }
  }

  testWidgets('every tab sleeps 15 seconds after it was opened, and the '
      'companion wakes with a touch', (tester) async {
    await open(tester);
    expect(find.byType(PetActor), findsOneWidget);
    expect(tester.binding.hasScheduledFrame, isTrue, reason: 'awake at first');
    await wait(tester, 15);
    expect(tester.binding.hasScheduledFrame, isFalse, reason: 'today');

    // It fell asleep with its eyes open and nothing half done.
    final pet = tester.widget<PetActor>(find.byType(PetActor));
    final pose = pet.controller.brain!.pose;
    expect(pose.open[0], greaterThan(.8));
    expect(pose.open[1], greaterThan(.8));
    expect(pose.hop.abs(), lessThan(1));
    final before = pet.controller.time;

    await tester.tapAt(const Offset(206, 300));
    await wait(tester, 2);
    expect(tester.binding.hasScheduledFrame, isTrue, reason: 'touched');
    expect(pet.controller.time, greaterThan(before + 1));
    await wait(tester, 15);
    expect(tester.binding.hasScheduledFrame, isFalse, reason: 'and asleep');

    for (final tab in ['calendar', 'learn', 'us', 'today']) {
      // The room behind is awake from the tap, and must not run on unseen.
      await tester.tap(find.byKey(ValueKey('partner-tab-$tab')));
      await wait(tester, 15);
      expect(tester.binding.hasScheduledFrame, isFalse, reason: tab);
    }
    await tester.pumpWidget(const SizedBox());
  });
}
