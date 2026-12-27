import 'package:cyclecare/features/relax/presentation/relax_screen.dart';
import 'package:cyclecare/features/settings/security_settings_screen.dart';
import 'package:cyclecare/features/settings/settings_screen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shots/shot_harness.dart';

/// Rows for parts that only exist on Android stay off an iPhone.
void main() {
  Future<void> on(TargetPlatform platform, Future<void> Function() body) async {
    debugDefaultTargetPlatformOverride = platform;
    try {
      await body();
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  }

  for (final (platform, there) in [
    (TargetPlatform.android, findsOneWidget),
    (TargetPlatform.iOS, findsNothing),
  ]) {
    testWidgets('settings on ${platform.name}', (tester) async {
      await on(platform, () async {
        await pumpShotScreen(tester, const SettingsScreen(), height: 4000);
        for (final row in [
          'Health Connect',
          'Home screen widgets',
          'Secret icon and name',
        ]) {
          expect(find.text(row), there, reason: row);
        }
        expect(
          searchSettings('disguise'),
          platform == TargetPlatform.iOS ? isEmpty : isNotEmpty,
        );

        await pumpShotScreen(
          tester,
          const SecuritySettingsScreen(),
          height: 3000,
        );
        expect(find.text('Discreet widgets'), there);
        expect(find.text('Widgets and tile'), there);
        expect(find.text('App icon and name'), there);
        expect(find.text('Hide in recent apps'), findsOneWidget);
      });
    });
  }

  testWidgets('Relax on an iPhone shows only what works', (tester) async {
    await on(TargetPlatform.iOS, () async {
      await pumpShotScreen(tester, const RelaxScreen(), height: 3000);
      expect(find.text('No sounds on iPhone yet'), findsOneWidget);
      expect(find.byKey(const ValueKey('relax-play')), findsNothing);
      expect(find.text('Sleep timer'), findsNothing);
      expect(find.text('Breathing'), findsOneWidget);
      expect(find.textContaining('Android'), findsNothing);
    });
  });
}
