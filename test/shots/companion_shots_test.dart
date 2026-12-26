// Pictures of the Care tab, the garden and what opens from them: each time of
// day, each companion, each state, and 320dp at 200% text. Layout evidence
// only; behaviour is covered by the widget and unit tests.
import 'dart:convert';

import 'package:cyclecare/core/providers/today_provider.dart';
import 'package:cyclecare/features/pet/domain/found_things.dart';
import 'package:cyclecare/features/pet/pet_models.dart';
import 'package:cyclecare/features/pet/presentation/breathe_screen.dart';
import 'package:cyclecare/features/settings/presentation/companion_settings_page.dart';
import 'package:cyclecare/features/pet/presentation/found_things.dart';
import 'package:cyclecare/features/pet/presentation/garden_screen.dart';
import 'package:cyclecare/features/app/cyclecare_app.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'shot_harness.dart';

Map<String, Object> _with(Map<String, Object> prefs, CompanionState state) => {
  ...prefs,
  'cc.companion.v2': jsonEncode(state.toJson()),
};

CompanionState _pet(PetType type) => CompanionState(
  type: type,
  name: type.defaultName,
  found: [for (final t in foundThings.take(16)) t.id],
  placed: const {0: 'teapot', 1: 'nest', 3: 'lantern', 5: 'star_chart'},
);

void main() {
  final today = ShotSeed.today;
  DateTime at(int hour) =>
      DateTime(today.year, today.month, today.day, hour, 30);

  Future<void> care(
    WidgetTester tester,
    String name, {
    PetType type = PetType.cat,
    CompanionState? state,
    int hour = 11,
    bool dark = false,
    int cycleDay = 23,
    Map<String, Object>? prefs,
    double width = 390,
    double height = 844,
    double textScale = 1,
  }) async {
    await pumpShotApp(
      tester,
      route: '/pet',
      dark: dark,
      width: width,
      height: height,
      textScale: textScale,
      prefs: _with(
        prefs ?? ShotSeed.typical(cycleDay: cycleDay),
        state ?? _pet(type),
      ),
      overrides: [clockProvider.overrideWithValue(() => at(hour))],
    );
    await captureShot(tester, 'care-$name');
    expect(tester.takeException(), isNull);
  }

  testShot('care by the hour', (tester) async {
    await care(tester, 'day', type: PetType.cat);
  });
  testShot('care at dawn', (tester) async {
    await care(tester, 'dawn', type: PetType.bunny, hour: 6);
  });
  testShot('care at dusk', (tester) async {
    await care(tester, 'dusk', type: PetType.fox, hour: 18);
  });
  testShot('care at night', (tester) async {
    await care(tester, 'night', type: PetType.bear, hour: 22, dark: true);
  });
  testShot('care at night, light', (tester) async {
    await care(tester, 'night-light', type: PetType.bunny, hour: 23);
  });
  testShot('care in the dark theme by day', (tester) async {
    await care(tester, 'day-dark', type: PetType.fox, dark: true);
  });
  testShot('care on a period day', (tester) async {
    final records = ShotSeed.typical(cycleDay: 2);
    final logs =
        jsonDecode(records['cyclecare.daily_logs.v1']! as String) as List;
    (logs.first as Map)['flow'] = 'medium';
    await care(
      tester,
      'period',
      type: PetType.bear,
      prefs: {...records, 'cyclecare.daily_logs.v1': jsonEncode(logs)},
      height: 1200,
    );
  });
  testShot('care without records', (tester) async {
    await care(tester, 'empty', prefs: ShotSeed.empty(), height: 1200);
  });
  testShot('care, ten plants', (tester) async {
    await care(tester, 'ten-plants', type: PetType.bunny, cycleDay: 14);
  });
  testShot('care hidden at night', (tester) async {
    await care(
      tester,
      'hidden-night',
      hour: 23,
      state: const CompanionState(visibility: CompanionVisibility.hide),
    );
  });
  testShot('care hidden', (tester) async {
    await care(
      tester,
      'hidden',
      state: const CompanionState(visibility: CompanionVisibility.hide),
    );
  });
  testShot('care with a find', (tester) async {
    await care(
      tester,
      'find',
      state: _pet(PetType.fox).copyWith(pendingFind: 'snow_globe'),
      height: 1200,
    );
  });
  testShot('care intro', (tester) async {
    await care(
      tester,
      'intro',
      state: _pet(PetType.cat).copyWith(name: 'Luna', introSeen: false),
      height: 1700,
    );
  });
  testShot('care large text', (tester) async {
    await care(
      tester,
      '320-large',
      width: 320,
      height: 1700,
      textScale: 2,
      cycleDay: 2,
    );
  });
  testShot('care large text dark', (tester) async {
    await care(
      tester,
      '320-large-dark',
      width: 320,
      height: 740,
      textScale: 2,
      dark: true,
      hour: 22,
    );
  });
  testShot('care, a record saved', (tester) async {
    await pumpShotApp(
      tester,
      route: '/pet',
      reducedMotion: false,
      prefs: _with(ShotSeed.typical(), _pet(PetType.cat)),
      overrides: [clockProvider.overrideWithValue(() => at(11))],
    );
    final container = ProviderScope.containerOf(
      tester.element(find.byType(CycleCareApp)),
    );
    await tester.runAsync(
      () => container
          .read(cycleTrackerControllerProvider.notifier)
          .patchLog(today, (log) => log.copyWith(energy: 'High')),
    );
    for (var i = 1; i <= 70; i++) {
      await tester.pump(const Duration(milliseconds: 25));
      if (const [16, 30, 45, 70].contains(i)) {
        await captureShot(tester, 'care-hop-$i');
      }
    }
  });
  for (final dark in [false, true]) {
    testShot('care, the whole page ${dark ? 'dark' : 'light'}', (tester) async {
      await care(
        tester,
        'full${dark ? '-dark' : ''}',
        height: 2900,
        dark: dark,
      );
    });
  }
  testShot('care after a loss', (tester) async {
    await care(
      tester,
      'loss',
      height: 1700,
      prefs: {
        ...ShotSeed.empty(),
        'cc.life.postpartum_since': today
            .subtract(const Duration(days: 9))
            .toIso8601String(),
        'cc.life.postpartum_birth': false,
      },
    );
  });

  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';
    final prefs = _with(ShotSeed.typical(), _pet(PetType.cat));
    testShot('garden $mode', (tester) async {
      await pumpShotScreen(
        tester,
        const GardenScreen(),
        dark: dark,
        prefs: prefs,
      );
      await captureShot(tester, 'garden-$mode');
      await tester.tap(find.text('List'));
      await settleShot(tester);
      await captureShot(tester, 'garden-list-$mode');
      expect(tester.takeException(), isNull);
    });
    testShot('found $mode', (tester) async {
      await pumpShotScreen(
        tester,
        const FoundThingsScreen(),
        dark: dark,
        prefs: prefs,
      );
      await captureShot(tester, 'found-$mode');
      await tester.tap(find.text('Teapot'));
      await settleShot(tester);
      await captureShot(tester, 'found-sheet-$mode');
      expect(tester.takeException(), isNull);
    });
    testShot('options $mode', (tester) async {
      await pumpShotScreen(
        tester,
        const CompanionSettingsPage(),
        dark: dark,
        prefs: prefs,
        height: 1200,
      );
      await captureShot(tester, 'companion-options-$mode');
      expect(tester.takeException(), isNull);
    });
    testShot('breathe $mode', (tester) async {
      await pumpShotScreen(
        tester,
        const BreatheScreen(),
        dark: dark,
        prefs: prefs,
        overrides: [clockProvider.overrideWithValue(() => at(dark ? 22 : 11))],
      );
      await captureShot(tester, 'breathe-ready-$mode');
      await tester.tap(find.byKey(const ValueKey('breathe-start')));
      await tester.pump(const Duration(seconds: 3));
      await captureShot(tester, 'breathe-$mode');
      await tester.tap(find.byKey(const ValueKey('breathe-end')));
      await settleShot(tester);
      await captureShot(tester, 'breathe-done-$mode');
      expect(tester.takeException(), isNull);
    });
  }
  testShot('garden, breathe and options large text', (tester) async {
    final prefs = _with(ShotSeed.typical(), _pet(PetType.cat));
    for (final (name, screen) in const [
      ('garden', GardenScreen()),
      ('breathe', BreatheScreen()),
      ('options', CompanionSettingsPage()),
    ]) {
      await pumpShotScreen(
        tester,
        screen,
        prefs: prefs,
        width: 320,
        height: 740,
        textScale: 2,
      );
      await captureShot(tester, '$name-320-large');
      expect(tester.takeException(), isNull);
    }
  });
  testShot('home companion card', (tester) async {
    await pumpShotApp(
      tester,
      route: '/home',
      height: 4200,
      prefs: _with(ShotSeed.typical(), _pet(PetType.fox)),
      overrides: [clockProvider.overrideWithValue(() => at(11))],
    );
    await captureShot(tester, 'home-with-companion');
  });
}
