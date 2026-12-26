import 'dart:convert';

import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/app/cyclecare_app.dart';
import 'package:cyclecare/features/system/data/system_bridge.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shots/patterns_shots_test.dart' show syncPatterns;
import '../shots/shot_harness.dart';

export '../shots/patterns_shots_test.dart' show patternsSeed, syncPatterns;
export '../shots/shot_harness.dart';
export '../support/home_seeds.dart';

// The whole app, for the fixes brought over to 3.1.0.

DateTime ago(int days) => addCalendarDays(ShotSeed.today, -days);

Finder key(String value) => find.byKey(ValueKey(value));

/// A pregnancy that ended [days] ago.
Map<String, Object> ended({required bool birth, int days = 10}) => {
  'cc.life.postpartum_since': ago(days).toIso8601String(),
  'cc.life.postpartum_birth': birth,
};

final Map<String, Object> firstPeriodsOn = {
  'cc.stages.first_period.v1': jsonEncode({'version': 1, 'on': true}),
};

/// No home screen to talk to. Its answers would come after a test has closed
/// the app.
class _NoPhone extends SystemBridge {
  const _NoPhone();

  @override
  bool get supported => false;
}

Future<ProviderContainer> openApp(
  WidgetTester tester,
  String route,
  Map<String, Object> prefs, {
  List<Override> overrides = const [],
  double height = 9000,
}) async {
  await tester.runAsync(loadShotFonts);
  await pumpShotApp(
    tester,
    route: route,
    prefs: prefs,
    overrides: [
      ...syncPatterns,
      systemBridgeProvider.overrideWithValue(const _NoPhone()),
      ...overrides,
    ],
    height: height,
  );
  return ProviderScope.containerOf(tester.element(find.byType(CycleCareApp)));
}

Future<void> tapOn(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.pump();
  await tester.tap(target);
  await settleShot(tester);
}

Future<void> closeApp(WidgetTester tester) async {
  expect(tester.takeException(), isNull);
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 8));
}

CycleTrackerState records(ProviderContainer container) =>
    container.read(cycleTrackerControllerProvider).requireValue;

DailyLog? logToday(ProviderContainer container) =>
    records(container).logFor(ShotSeed.today);

/// Every word on the page inside [within], or on the whole screen.
String wordsOn(WidgetTester tester, {Finder? within}) {
  final texts = find.byType(Text);
  return [
    for (final text in tester.widgetList<Text>(
      within == null ? texts : find.descendant(of: within, matching: texts),
    ))
      text.data ?? text.textSpan?.toPlainText() ?? '',
  ].join('\n');
}

/// Every tool on Home's rail. It builds only what is near, so it is drawn
/// along.
Future<Set<String>> toolsOnHome(WidgetTester tester) async {
  final found = <String>{};
  final rail = find.descendant(
    of: key('home-tools'),
    matching: find.byType(Scrollable),
  );
  final position = tester.state<ScrollableState>(rail.first).position;
  for (var at = 0.0; ; at += 150) {
    position.jumpTo(at.clamp(0, position.maxScrollExtent));
    await tester.pump();
    for (final e in find.byType(SpringPressable).evaluate()) {
      if (e.widget.key case ValueKey<String>(:final value)
          when value.startsWith('tool-')) {
        found.add(value.substring(5));
      }
    }
    if (at >= position.maxScrollExtent) return found;
  }
}
