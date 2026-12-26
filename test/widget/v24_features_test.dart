// Behaviour of the v2.4 features wired into the app in the final pass: each
// test drives the real app (CycleCareApp + router + local storage mocks) and
// checks stored state or visible results, not just layout.
import 'package:cyclecare/core/platform/launch_route_bridge.dart';
import 'package:cyclecare/core/providers/app_settings_provider.dart';
import 'package:cyclecare/core/router/app_router.dart';
import 'package:cyclecare/core/utils/date_helpers.dart';
import 'package:cyclecare/features/app/cyclecare_app.dart';
import 'package:cyclecare/features/pregnancy/application/contraction_controller.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/widgets/glass.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shots/shot_harness.dart';

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(CycleCareApp)));

Future<void> _pump(WidgetTester tester, [int frames = 6]) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}

void main() {
  testWidgets('journal lists logged days and narrows on search', (tester) async {
    await pumpShotApp(tester, route: AppRoutes.journal, height: 1400);
    expect(find.textContaining('days recorded'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'headache');
    await _pump(tester);
    expect(find.textContaining('match'), findsOneWidget);
    expect(find.textContaining('Found in symptoms'), findsWidgets);
    await tester.enterText(find.byType(TextField), 'zzzz-no-such-entry');
    await _pump(tester);
    expect(find.text('No matching days'), findsOneWidget);
  });

  testWidgets('water card adds to today and undo restores it', (tester) async {
    await pumpShotApp(tester, route: AppRoutes.home, height: 2600);
    final container = _container(tester);
    final today = dateOnly(DateTime.now());
    int? water() => container
        .read(cycleTrackerControllerProvider)
        .valueOrNull
        ?.logFor(today)
        ?.waterMl;
    final before = water();
    // The round button adds the first glass, and then there is a row for more.
    final add = find.text('+250 ml');
    expect(add, findsNothing);
    await tester.tap(find.byKey(const ValueKey('home-water')));
    await _pump(tester);
    expect(water(), (before ?? 0) + 250);
    await tester.tap(find.text('Undo'));
    await _pump(tester);
    expect(water(), before);
    expect(add, findsNothing);

    await tester.tap(find.byKey(const ValueKey('home-water')));
    await _pump(tester);
    await tester.ensureVisible(add);
    await tester.tap(add);
    await _pump(tester);
    expect(water(), (before ?? 0) + 500);
    await tester.tap(find.text('Undo'));
    await _pump(tester);
    expect(water(), (before ?? 0) + 250);
  });

  testWidgets('period-start shortcut asks first, then records today',
      (tester) async {
    await pumpShotApp(tester, route: AppRoutes.home, height: 1400);
    final container = _container(tester);
    final today = dateOnly(DateTime.now());
    container.read(appRouterProvider).go('/home?action=period-start');
    await _pump(tester, 10);
    expect(find.text('Period started today?'), findsOneWidget);
    expect(
      container.read(cycleTrackerControllerProvider).value!.periodFor(today),
      isNull,
      reason: 'nothing is recorded before the person confirms',
    );
    await tester.tap(find.text('Record period start'));
    await _pump(tester, 10);
    final period =
        container.read(cycleTrackerControllerProvider).value!.periodFor(today);
    expect(period, isNotNull);
    expect(dateOnly(period!.startDate), today);
    expect(
      container
          .read(appRouterProvider)
          .routerDelegate
          .currentConfiguration
          .uri
          .queryParameters,
      isNot(contains('action')),
      reason: 'the action is cleared so returning Home never asks again',
    );
  });

  testWidgets('contraction timer records a start and an end', (tester) async {
    await pumpShotApp(tester, route: AppRoutes.contractions, height: 1400);
    final container = _container(tester);
    await tester.tap(find.byKey(const ValueKey('contraction-toggle')));
    await _pump(tester);
    expect(container.read(contractionControllerProvider).value!.isTiming, isTrue);
    await tester.tap(find.byKey(const ValueKey('contraction-toggle')));
    await _pump(tester);
    final state = container.read(contractionControllerProvider).value!;
    expect(state.isTiming, isFalse);
    expect(state.contractions, hasLength(1));
    expect(state.contractions.single.end, isNotNull);
    expect(find.text('Recorded'), findsOneWidget);
  });

  testWidgets('breathing session starts and can be ended', (tester) async {
    await pumpShotApp(tester, route: AppRoutes.selfCare, height: 1400);
    await tester.tap(find.byKey(const ValueKey('breathing-toggle')));
    await _pump(tester, 3);
    expect(find.text('End session'), findsOneWidget);
    expect(find.text('Breathe in'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('breathing-toggle')));
    await _pump(tester, 3);
    expect(find.text('Start breathing'), findsOneWidget);
  });

  testWidgets('cycle review shows records and the four pattern checks',
      (tester) async {
    await pumpShotApp(tester, route: AppRoutes.cycleReview, height: 2600);
    expect(find.text('Periods started'), findsOneWidget);
    for (final title in [
      'Irregular cycles',
      'Infrequent periods',
      'Prolonged periods',
      'Persistent spotting',
    ]) {
      expect(find.text(title), findsOneWidget);
    }
  });

  testWidgets('reduce transparency setting reaches the glass layer',
      (tester) async {
    await pumpShotApp(tester, route: AppRoutes.home);
    bool flag() => tester
        .widget<GlassPreferences>(find.byType(GlassPreferences))
        .reduceTransparency;
    expect(flag(), isFalse);
    await _container(tester)
        .read(appSettingsProvider.notifier)
        .setReduceTransparency(true);
    await _pump(tester);
    expect(flag(), isTrue);
  });

  testWidgets('privacy mode sets FLAG_SECURE through the platform channel',
      (tester) async {
    final calls = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('com.lekhanpro.cyclecare/privacy'),
      (call) async {
        if (call.method == 'setSecure') calls.add(call.arguments);
        return true;
      },
    );
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(
            const MethodChannel('com.lekhanpro.cyclecare/privacy'), null));
    await pumpShotApp(tester, route: AppRoutes.home);
    await _container(tester).read(appSettingsProvider.notifier).setPrivacy(true);
    await _pump(tester);
    expect(calls, contains(true));
  });

  testWidgets('an allow-listed launch route opens its screen', (tester) async {
    await pumpShotApp(tester, route: AppRoutes.home);
    LaunchRouteBridge.instance.offerUri('cyclecare://calendar');
    await _pump(tester, 8);
    expect(
      _container(tester)
          .read(appRouterProvider)
          .routerDelegate
          .currentConfiguration
          .uri
          .path,
      AppRoutes.calendar,
    );
  });
}
