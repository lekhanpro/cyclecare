import 'dart:convert';

import 'package:cyclecare/core/providers/today_provider.dart';
import 'package:cyclecare/core/theme/app_theme.dart';
import 'package:cyclecare/features/modes/application/care_reminders.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeReminders implements CareReminders {
  final Map<String, DateTime> scheduled = {};
  bool allowed = true;

  @override
  Future<bool> schedule(
    String id, {
    required DateTime when,
    required String title,
    required String body,
  }) async {
    if (!allowed) return false;
    scheduled[id] = when;
    return true;
  }

  @override
  Future<void> cancel(String id) async => scheduled.remove(id);
}

/// A movable clock, plus a container that reads it.
class TestWorld {
  TestWorld(this.now);

  DateTime now;
  final reminders = FakeReminders();

  ProviderContainer container() {
    final container = ProviderContainer(
      overrides: [
        clockProvider.overrideWithValue(() => now),
        careRemindersProvider.overrideWithValue(reminders),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }
}

void seed({
  TrackingGoal goal = TrackingGoal.trackPeriods,
  List<CycleEvent> periods = const [],
  List<DailyLog> logs = const [],
  int? birthYear,
  Map<String, Object> extra = const {},
}) => SharedPreferences.setMockInitialValues({
  'cyclecare.preferences.v1': jsonEncode(
    CyclePreferences(
      goal: goal,
      onboardingCompleted: true,
      profileBirthYear: birthYear,
    ).toJson(),
  ),
  'cyclecare.periods.v1': jsonEncode([for (final p in periods) p.toJson()]),
  'cyclecare.daily_logs.v1': jsonEncode([for (final l in logs) l.toJson()]),
  ...extra,
});

CycleEvent period(DateTime start) =>
    CycleEvent(id: start.toIso8601String(), startDate: start);

/// Pumps [screen] with a router, so `context.push` lands on a named page.
Future<void> pumpScreen(
  WidgetTester tester,
  ProviderContainer container,
  Widget screen, {
  double scale = 1,
  Size size = const Size(390, 1600),
  bool dark = false,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    routes: [
      GoRoute(path: '/', builder: (_, __) => screen),
      for (final path in [
        '/log',
        '/pregnancy',
        '/contractions',
        '/birth-control',
        '/mode-introduction',
      ])
        GoRoute(
          path: path,
          builder: (_, __) => Scaffold(body: Text('Page $path')),
        ),
    ],
  );
  addTearDown(router.dispose);
  const seedColor = Color(0xff79516a);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(
        theme: dark ? AppTheme.dark(seedColor) : AppTheme.light(seedColor),
        routerConfig: router,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(scale),
            disableAnimations: true,
          ),
          child: child!,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Scrolls [finder] into view and taps it.
Future<void> tapOn(WidgetTester tester, Finder finder) async {
  // Centred, so the glass bars at either end never cover the target.
  await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Everything a scrollable page can show, checked for overflow on the way.
Future<void> scrollThrough(WidgetTester tester) async {
  expect(find.byType(ErrorWidget), findsNothing);
  final report = FlutterError.onError;
  FlutterError.onError = (d) { debugPrint(d.toString()); report?.call(d); };
  for (var i = 0; i < 60; i++) {
    expect(tester.takeException(), isNull);
    final position = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;
    if (position.pixels >= position.maxScrollExtent) break;
    await tester.drag(find.byType(Scrollable).first, const Offset(0, -500));
    await tester.pumpAndSettle();
  }
  expect(tester.takeException(), isNull);
}
