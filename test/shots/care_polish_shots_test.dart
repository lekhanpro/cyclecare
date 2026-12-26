// Pages and sheets of Care and Health the other shot files do not open.
// Run with --dart-define=SHOTS=true; writes build/shots/polish-*.png.
import 'dart:convert';

import 'package:cyclecare/core/router/app_router.dart';
import 'package:cyclecare/features/health/domain/condition_packs.dart';
import 'package:cyclecare/features/health/health_screen.dart';
import 'package:cyclecare/features/health/presentation/bleeding_detail_sheet.dart';
import 'package:cyclecare/features/health/presentation/pain_sheet.dart';
import 'package:cyclecare/features/pregnancy/presentation/contraction_timer_screen.dart';
import 'package:cyclecare/features/pregnancy/presentation/pregnancy_lists_view.dart';
import 'package:cyclecare/features/reminders/reminder_editor.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'shot_harness.dart';

void main() {
  Widget opener(Future<void> Function(BuildContext) open) => Builder(
    builder: (context) => Scaffold(
      body: Center(
        child: TextButton(
          onPressed: () => open(context),
          child: const Text('Open'),
        ),
      ),
    ),
  );
  final screens = <(String, Widget, double)>[
    ('condition', ConditionScreen(pack: conditionPacks.first), 1500),
    ('conditions', const ConditionsScreen(), 1100),
    ('bag', const HospitalBagScreen(), 1300),
    ('preferences', const BirthPreferencesScreen(), 1000),
    ('contractions', const ContractionTimerScreen(), 1300),
  ];
  final sheets = <(String, Future<void> Function(BuildContext), double)>[
    ('pain', (context) => showPainSheet(context), 1600),
    ('bleeding', (context) => showBleedingDetailSheet(context), 1600),
    ('reminder', (context) => openReminderEditor(context), 900),
  ];
  Map<String, Object> goal(TrackingGoal goal) {
    final prefs = ShotSeed.typical();
    const key = 'cyclecare.preferences.v1';
    return {
      ...prefs,
      key: jsonEncode(
        CyclePreferences.fromJson(
          (jsonDecode(prefs[key]! as String) as Map).cast<String, dynamic>(),
        ).copyWith(goal: goal).toJson(),
      ),
    };
  }

  final routes = <(String, String, Map<String, Object>, double)>[
    ('journal', AppRoutes.journal, ShotSeed.typical(), 1300),
    ('journal-empty', AppRoutes.journal, ShotSeed.empty(), 844),
    (
      'mode-intro',
      AppRoutes.modeIntroduction,
      goal(TrackingGoal.perimenopause),
      844,
    ),
    ('mode', AppRoutes.mode, goal(TrackingGoal.symptomWellness), 1000),
    ('pregnancy-none', AppRoutes.pregnancy, ShotSeed.typical(), 1000),
  ];
  for (final (mode, dark, width, scale) in const [
    ('light', false, 390.0, 1.0),
    ('dark', true, 390.0, 1.0),
    ('large', false, 320.0, 2.0),
  ]) {
    final tall = scale == 1 ? 1.0 : 1.9;
    for (final (name, screen, height) in screens) {
      testShot('polish-$name-$mode', (tester) async {
        await pumpShotScreen(
          tester,
          screen,
          dark: dark,
          width: width,
          textScale: scale,
          height: height * tall,
        );
        await captureShot(tester, 'polish-$name-$mode');
      });
    }
    for (final (name, open, height) in sheets) {
      testShot('polish-$name-$mode', (tester) async {
        await pumpShotScreen(
          tester,
          opener(open),
          dark: dark,
          width: width,
          textScale: scale,
          height: height * tall,
        );
        await tester.tap(find.text('Open'));
        await settleShot(tester);
        await captureShot(tester, 'polish-$name-$mode');
      });
    }
    for (final (name, route, prefs, height) in routes) {
      testShot('polish-$name-$mode', (tester) async {
        await pumpShotApp(
          tester,
          route: route,
          prefs: prefs,
          dark: dark,
          width: width,
          textScale: scale,
          height: height * tall,
        );
        await captureShot(tester, 'polish-$name-$mode');
      });
    }
  }
}
