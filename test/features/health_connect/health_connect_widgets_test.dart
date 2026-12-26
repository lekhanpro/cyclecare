import 'package:cyclecare/core/router/app_router.dart';
import 'package:cyclecare/core/theme/app_theme.dart';
import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/health_connect/application/health_connect_controller.dart';
import 'package:cyclecare/features/health_connect/data/health_connect_bridge.dart';
import 'package:cyclecare/features/health_connect/domain/phone_merge.dart';
import 'package:cyclecare/features/health_connect/domain/phone_record.dart';
import 'package:cyclecare/features/health_connect/domain/phone_report.dart';
import 'package:cyclecare/features/health_connect/presentation/health_connect_screen.dart';
import 'package:cyclecare/features/health_connect/presentation/phone_cards.dart';
import 'package:cyclecare/features/health_connect/presentation/phone_words.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/tracking/application/log_preferences_controller.dart';
import 'package:cyclecare/features/tracking/domain/cycle_health_report.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/cycle_report.dart';
import 'package:cyclecare/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../shots/shot_harness.dart' show ShotSeed;
import 'fake_phone_bridge.dart';
import 'phone_seed.dart';

void main() {
  final today = ShotSeed.today;

  Future<ProviderContainer> pump(
    WidgetTester tester,
    Widget page,
    FakePhoneBridge phone, {
    Map<String, Object>? prefs,
    Size size = const Size(390, 2600),
    double scale = 1,
  }) async {
    SharedPreferences.setMockInitialValues(prefs ?? ShotSeed.typical());
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(
      overrides: [phoneBridgeProvider.overrideWithValue(phone)],
    );
    addTearDown(container.dispose);
    await container.read(cycleTrackerControllerProvider.future);
    await container.read(healthConnectProvider.future);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.light(const Color(0xff79516a)),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              disableAnimations: true,
              textScaler: TextScaler.linear(scale),
            ),
            child: child!,
          ),
          home: page,
        ),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  testWidgets('a switch asks, reads and shows as on', (tester) async {
    final phone = FakePhoneBridge();
    final container = await pump(tester, const HealthConnectScreen(), phone);
    // Looking at the page asks for nothing.
    expect(phone.asked, isEmpty);
    expect(find.text('Read now'), findsNothing);
    expect(find.text('Forget what was read'), findsNothing);

    final line = find.byKey(const ValueKey('phone-read-weight'));
    expect(
      tester.getSemantics(line),
      isSemantics(label: 'Weight', hasToggledState: true, isToggled: false),
    );
    await tester.tap(line);
    await tester.pumpAndSettle();
    expect(phone.asked, [
      {PhoneType.weight.permission},
    ]);
    expect(
      tester.getSemantics(line),
      isSemantics(label: 'Weight', hasToggledState: true, isToggled: true),
    );
    expect(find.textContaining('Last read today'), findsOneWidget);

    phone.put(
      PhoneRecord(
        id: 'w',
        kind: PhoneKind.weight,
        start: DateTime(today.year, today.month, today.day).millisecondsSinceEpoch,
        value: 61.2,
        app: 'Scale',
      ),
    );
    await tester.tap(find.byKey(const ValueKey('phone-read-now')));
    await tester.pumpAndSettle();
    expect(find.text('Up to date'), findsOneWidget);
    expect(
      container
          .read(cycleTrackerControllerProvider)
          .requireValue
          .logFor(today)!
          .weightKg,
      61.2,
    );
    await tester.pumpAndSettle(const Duration(seconds: 5));

    await tester.tap(find.text('Forget what was read'));
    await tester.pumpAndSettle();
    expect(
      container
          .read(cycleTrackerControllerProvider)
          .requireValue
          .logFor(today)!
          .weightKg,
      isNull,
    );
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(
      container
          .read(cycleTrackerControllerProvider)
          .requireValue
          .logFor(today)!
          .weightKg,
      61.2,
    );
    await tester.pumpAndSettle(const Duration(seconds: 10));
  });

  testWidgets('a refusal leaves the switch off and says so', (tester) async {
    final phone = FakePhoneBridge()..grants = false;
    await pump(tester, const HealthConnectScreen(), phone);
    final line = find.byKey(const ValueKey('phone-write-hydration'));
    await tester.tap(line);
    await tester.pumpAndSettle();
    expect(find.textContaining('did not allow it'), findsOneWidget);
    expect(
      tester.getSemantics(line),
      isSemantics(hasToggledState: true, isToggled: false),
    );
    await tester.pumpAndSettle(const Duration(seconds: 10));
  });

  testWidgets('a missing app is explained, its switches wait', (tester) async {
    final phone = FakePhoneBridge()..accessState = PhoneAccess.needsApp;
    await pump(tester, const HealthConnectScreen(), phone);
    expect(find.text('Get Health Connect'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('phone-read-sleep')));
    await tester.pumpAndSettle();
    expect(phone.asked, isEmpty);
  });

  testWidgets('a phone that cannot have it has no way in', (tester) async {
    final phone = FakePhoneBridge()..accessState = PhoneAccess.unsupported;
    await pump(tester, const Scaffold(body: HealthConnectEntry()), phone);
    expect(find.text('Health Connect'), findsNothing);
    expect(
      tester.getSize(find.byType(HealthConnectEntry)).height,
      anyOf(0, 2600),
    );
    await pump(tester, const HealthConnectScreen(), phone);
    expect(find.text('Not on this phone'), findsOneWidget);
    expect(find.byType(AppToggle), findsNothing);
  });

  testWidgets('a permission taken back is named', (tester) async {
    final phone = FakePhoneBridge();
    await pump(
      tester,
      const HealthConnectScreen(),
      phone,
      prefs: phoneSeed(ShotSeed.typical(), today),
    );
    expect(find.text('No longer allowed'), findsOneWidget);
    expect(find.text('Not allowed in Health Connect'), findsNWidgets(5));
  });

  testWidgets('the page holds at 320 wide with text at 200%', (tester) async {
    await pump(
      tester,
      const HealthConnectScreen(),
      FakePhoneBridge(),
      prefs: phoneSeed(ShotSeed.typical(), today),
      size: const Size(320, 700),
      scale: 2,
    );
    await tester.drag(find.byType(ListView), const Offset(0, -3000));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('cards show a number and where it is from', (tester) async {
    await pump(
      tester,
      Scaffold(
        body: ListView(
          children: [
            const StepsCard(),
            SleepFromPhoneRow(day: today),
            const StepsSection(),
          ],
        ),
      ),
      FakePhoneBridge(),
      prefs: phoneSeed(ShotSeed.typical(), today),
    );
    expect(find.text('4,812 steps'), findsOneWidget);
    expect(find.text('Today, from Galaxy Watch'), findsOneWidget);
    expect(find.text('Slept 7 h 20 min'), findsOneWidget);
    expect(find.textContaining(RegExp('goal|great|keep', caseSensitive: false)),
        findsNothing);
  });

  testWidgets('and take no room while there is nothing', (tester) async {
    await pump(
      tester,
      Scaffold(
        body: Column(
          children: [
            const StepsCard(gap: 20),
            SleepFromPhoneRow(day: today),
            const StepsSection(),
          ],
        ),
      ),
      FakePhoneBridge(),
    );
    expect(tester.getSize(find.byType(StepsCard)).height, 0);
    expect(tester.getSize(find.byType(SleepFromPhoneRow)).height, 0);
    expect(tester.getSize(find.byType(StepsSection)).height, 0);
  });

  testWidgets('the log names the source and hides what is private', (
    tester,
  ) async {
    final container = await pump(
      tester,
      Scaffold(
        body: Consumer(
          builder: (context, ref, _) => PhoneDayCard(
            day: today,
            log: ref
                .watch(cycleTrackerControllerProvider)
                .requireValue
                .logFor(today)!,
          ),
        ),
      ),
      FakePhoneBridge(),
      prefs: phoneSeed(ShotSeed.typical(), today),
    );
    expect(find.text('Walking, Yoga, 55 min'), findsOneWidget);
    expect(find.text('From Oura'), findsNWidgets(2));
    expect(find.text('Sexual activity, protected'), findsOneWidget);
    await container.read(logPrivacyProvider.notifier).set(true);
    await tester.pumpAndSettle();
    expect(find.text('Sexual activity, protected'), findsNothing);
  });

  test('the route is known', () => expect(AppRoutes.healthConnect, '/health-connect'));

  test('hours in words', () {
    expect(hoursAndMinutes(7.33), '7 h 20 min');
    expect(hoursAndMinutes(8), '8 h');
    expect(hoursAndMinutes(0.5), '30 min');
  });

  test('an average needs three whole days and leaves today out', () {
    final now = DateTime(2026, 5, 20);
    Map<String, PhoneSteps> days(int count) => {
      for (var ago = 0; ago < count; ago++)
        dayKey(addCalendarDays(now, -ago)): PhoneSteps(
          ago == 0 ? 90000 : 5000,
          'Watch',
        ),
    };
    expect(stepAverages(days(3), now), isNull);
    expect(stepAverages(days(4), now)!.week, 5000);
    expect(stepAverages(days(4), now)!.before, isNull);
  });

  group('the report', () {
    final start = DateTime(2026, 5, 1), end = DateTime(2026, 5, 31);
    final period = CycleEvent(
      id: 'hc-2026-05-04',
      startDate: DateTime(2026, 5, 4),
      endDate: DateTime(2026, 5, 8),
    );
    final marks = {
      periodMark(period.id): const PhoneMark({}, 'Other tracker'),
      fieldMark(DateTime(2026, 5, 5), 'flow'): const PhoneMark(
        'light',
        'Other tracker',
      ),
      fieldMark(DateTime(2026, 5, 9), 'temperatureCelsius'): const PhoneMark(
        36.4,
        'Oura',
      ),
      fieldMark(DateTime(2026, 5, 9), 'sleepHours'): const PhoneMark(8, 'Watch'),
      fieldMark(DateTime(2026, 5, 6), 'flow'): const PhoneMark(
        'light',
        'Changed here',
        theirs: true,
      ),
      fieldMark(DateTime(2026, 6, 9), 'flow'): const PhoneMark('light', 'Later'),
    };
    CycleReport report({required bool tests}) => withPhoneSources(
      buildCycleReport(
        periods: [period],
        logs: const [],
        options: HealthReportOptions(start: start, end: end),
        today: end,
      ),
      marks,
      [period],
      tests: tests,
    );

    test('says what was read, and only about what it shows', () {
      final text = report(tests: false).allText;
      expect(text, contains('4 May 2026 to 8 May 2026'));
      expect(text, contains('Other tracker'));
      for (final word in ['Oura', 'Watch', 'Changed here', 'Later']) {
        expect(text, isNot(contains(word)));
      }
      expect(report(tests: true).allText, contains('Oura'));
      expect(
        phoneSourcesText(report(tests: true)),
        contains('9 May 2026: Basal temperature, from Oura'),
      );
    });

    test('is unchanged when nothing was read', () {
      final plain = buildCycleReport(
        periods: [period],
        logs: const [],
        options: HealthReportOptions(start: start, end: end),
        today: end,
      );
      expect(
        identical(
          withPhoneSources(plain, const {}, [period], tests: true),
          plain,
        ),
        isTrue,
      );
      expect(phoneSourcesText(plain), '');
    });
  });
}
