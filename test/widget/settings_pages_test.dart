import 'dart:convert';
import 'dart:io';

import 'package:cyclecare/core/providers/app_settings_provider.dart';
import 'package:cyclecare/core/services/haptics.dart';
import 'package:cyclecare/core/services/notification_service.dart';
import 'package:cyclecare/core/theme/app_colors.dart';
import 'package:cyclecare/core/theme/glass_quality.dart';
import 'package:cyclecare/core/theme/app_theme.dart';
import 'package:cyclecare/features/birth_control/application/birth_control_controller.dart';
import 'package:cyclecare/features/birth_control/domain/birth_control_method.dart';
import 'package:cyclecare/features/onboarding/companion_choice.dart';
import 'package:cyclecare/features/pet/pet_models.dart';
import 'package:cyclecare/features/pet/pet_provider.dart';
import 'package:cyclecare/features/reminders/application/reminders_controller.dart';
import 'package:cyclecare/features/settings/app_version.dart';
import 'package:cyclecare/features/settings/data_settings_screen.dart';
import 'package:cyclecare/features/settings/presentation/about_settings_page.dart';
import 'package:cyclecare/features/settings/presentation/appearance_settings_page.dart';
import 'package:cyclecare/features/settings/presentation/companion_settings_page.dart';
import 'package:cyclecare/features/settings/presentation/predictions_settings_page.dart';
import 'package:cyclecare/features/settings/settings_screen.dart';
import 'package:cyclecare/features/tour/contextual_tips.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/tracking/application/life_stage_provider.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../unit/reminder_scheduling_test.dart' show FakeNotificationGateway;

void main() {
  late List<Uri> opened;

  setUp(() {
    opened = [];
    SharedPreferences.setMockInitialValues({
      'cyclecare.preferences.v1': jsonEncode(
        const CyclePreferences(
          onboardingCompleted: true,
          profileBirthYear: 1990,
        ).toJson(),
      ),
      'cyclecare.periods.v1': jsonEncode([
        CycleEvent(
          id: 'kept',
          startDate: DateTime(2026, 10, 8),
          endDate: DateTime(2026, 10, 12),
          notes: 'My note',
        ).toJson(),
      ]),
    });
  });
  tearDown(() => Haptics.enabled = true);

  Future<ProviderContainer> pump(
    WidgetTester tester,
    Widget page, {
    Size size = const Size(420, 2600),
    double scale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(
      overrides: [
        notificationServiceProvider.overrideWithValue(
          NotificationService(gateway: FakeNotificationGateway()),
        ),
        openLinkProvider.overrideWithValue((uri) async {
          opened.add(uri);
          return true;
        }),
      ],
    );
    addTearDown(container.dispose);
    await container.read(cycleTrackerControllerProvider.future);
    await container.read(appSettingsProvider.future);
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

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(text).first);
    await tester.pumpAndSettle();
  }

  Future<AppSettings> reload() async {
    final fresh = ProviderContainer();
    addTearDown(fresh.dispose);
    return fresh.read(appSettingsProvider.future);
  }

  group('appearance', () {
    testWidgets('every choice changes the app and is remembered', (
      tester,
    ) async {
      final container = await pump(tester, const AppearanceSettingsPage());
      AppSettings now() => container.read(appSettingsSyncProvider);

      await tapText(tester, 'Dark');
      expect(now().themeMode, ThemeMode.dark);
      final other = AppPalette.values.last;
      await tapText(tester, other.label);
      expect(now().palette, other);
      await tapText(tester, 'Reduced');
      expect(now().motionPreference, AppMotionPreference.pause);
      await tapText(tester, 'Simple');
      expect(
        container.read(glassQualityProvider).choice,
        GlassQuality.simple,
      );
      expect(find.text(GlassQuality.simple.description), findsOneWidget);
      await tapText(tester, 'Reduce transparency');
      expect(find.text(GlassQuality.simple.description), findsNothing);
      expect(now().reduceTransparency, isTrue);
      await tapText(tester, 'Haptics');
      expect(now().hapticsEnabled, isFalse);
      expect(Haptics.enabled, isFalse, reason: 'vibration stops at once');
      await tapText(tester, '°F');
      await tapText(tester, 'lb');
      await tapText(tester, 'oz');
      await tapText(tester, 'Sunday');
      expect(now().weekStart, WeekStart.sunday);

      final saved = await reload();
      expect(saved.themeMode, ThemeMode.dark);
      expect(saved.palette, other);
      expect(saved.motionPreference, AppMotionPreference.pause);
      expect(saved.reduceTransparency, isTrue);
      expect(saved.hapticsEnabled, isFalse);
      expect(saved.weekStart, WeekStart.sunday);
      expect(saved.units, now().units);
      expect(saved.units.temperature.symbol, '°F');
      expect(saved.units.weight.symbol, 'lb');
      expect(saved.units.volume.symbol, 'oz');
    });
  });

  group('predictions', () {
    testWidgets('each switch reaches the estimate policy', (tester) async {
      final container = await pump(tester, const PredictionsSettingsPage());
      expect(container.read(estimatePolicyProvider).fertility, isTrue);
      await tapText(tester, 'Ovulation day');
      expect(container.read(appSettingsSyncProvider).showOvulation, isFalse);
      expect(container.read(reminderFactsProvider).showOvulation, isFalse);
      await tapText(tester, 'Fertile window');
      expect(container.read(estimatePolicyProvider).fertility, isFalse);
      await tapText(tester, 'Estimate my next period');
      expect(container.read(estimatePolicyProvider).period, isFalse);
      expect(find.text('You turned period predictions off.'), findsOneWidget);
      await tapText(tester, 'Cycle pattern checks');
      final saved = await reload();
      expect(saved.predictPeriods, isFalse);
      expect(saved.showFertileWindow, isFalse);
      expect(saved.showOvulation, isFalse);
      expect(saved.showDeviationNotices, isFalse);
    });

    testWidgets('fertility switches are disabled, with the reason, on a '
        'hormonal method', (tester) async {
      final container = await pump(tester, const PredictionsSettingsPage());
      await container.read(birthControlProvider.future);
      await container
          .read(birthControlProvider.notifier)
          .setMethod(BirthControlMethod.pill);
      await tester.pumpAndSettle();
      expect(find.textContaining('Hormonal contraception'), findsOneWidget);
      await tapText(tester, 'Fertile window');
      expect(container.read(appSettingsSyncProvider).showFertileWindow, isTrue);
    });

    testWidgets('lengths move the estimate, and the luteal choice can be '
        'handed back', (tester) async {
      // A recent start, so the estimate is still ahead whatever the date.
      final clock = DateTime.now();
      final start = DateTime(clock.year, clock.month, clock.day - 12);
      SharedPreferences.setMockInitialValues({
        'cyclecare.preferences.v1': jsonEncode(
          const CyclePreferences(
            onboardingCompleted: true,
            profileBirthYear: 1990,
          ).toJson(),
        ),
        'cyclecare.periods.v1': jsonEncode([
          CycleEvent(
            id: 'recent',
            startDate: start,
            endDate: DateTime(start.year, start.month, start.day + 4),
          ).toJson(),
        ]),
      });
      final container = await pump(tester, const PredictionsSettingsPage());
      CycleTrackerState now() =>
          container.read(cycleTrackerControllerProvider).requireValue;
      final before = now().prediction!.nextPeriodStart;
      await tester.tap(find.bySemanticsLabel('Increase usual cycle length'));
      await tester.pumpAndSettle();
      expect(now().preferences.averageCycleLength, 29);
      expect(now().prediction!.nextPeriodStart.isAfter(before), isTrue);
      await tester.tap(find.bySemanticsLabel('Decrease usual period length'));
      await tester.pumpAndSettle();
      expect(now().preferences.averagePeriodLength, 4);

      expect(find.text('Let CycleCare learn it'), findsNothing);
      await tester.tap(find.bySemanticsLabel('Increase luteal phase'));
      await tester.pumpAndSettle();
      expect(now().preferences.lutealPhaseLengthChosen, isTrue);
      await tapText(tester, 'Let CycleCare learn it');
      expect(now().preferences.lutealPhaseLengthChosen, isFalse);
      expect(now().preferences.lutealPhaseLength, 13);
    });

    testWidgets('a cycle can be left out without touching its record', (
      tester,
    ) async {
      final container = await pump(tester, const ExcludedCyclesPage());
      CycleEvent period() => container
          .read(cycleTrackerControllerProvider)
          .requireValue
          .periods
          .single;
      await tapText(tester, '8 Oct 2026');
      expect(period().excludeFromPredictions, isTrue);
      expect(period().endDate, DateTime(2026, 10, 12));
      expect(period().notes, 'My note');
      await tapText(tester, '8 Oct 2026');
      expect(period().excludeFromPredictions, isFalse);
    });
  });

  group('you', () {
    testWidgets('a birth year can be removed again', (tester) async {
      final container = await pump(tester, const SettingsScreen());
      expect(find.text('1990'), findsOneWidget);
      await tapText(tester, 'Birth year');
      await tester.enterText(find.byType(TextField).last, '');
      await tapText(tester, 'Save');
      expect(
        container
            .read(cycleTrackerControllerProvider)
            .requireValue
            .preferences
            .profileBirthYear,
        isNull,
      );
    });

    testWidgets('an impossible year is refused', (tester) async {
      await pump(tester, const SettingsScreen());
      await tapText(tester, 'Birth year');
      await tester.enterText(find.byType(TextField).last, '1700');
      await tapText(tester, 'Save');
      expect(find.textContaining('Enter a year from 1920'), findsOneWidget);
    });

    testWidgets('the water goal is offered in the chosen unit', (tester) async {
      final container = await pump(tester, const AppearanceSettingsPage());
      await tapText(tester, 'oz');
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.light(const Color(0xff79516a)),
            home: const SettingsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tapText(tester, 'Daily water goal');
      await tapText(tester, '64 oz');
      expect(container.read(appSettingsSyncProvider).hydrationGoalMl, 1893);
      expect(find.text('64 oz'), findsOneWidget);
    });

    testWidgets('paused estimates can be resumed', (tester) async {
      final container = await pump(tester, const SettingsScreen());
      expect(find.text('Estimates are paused'), findsNothing);
      await container.read(postpartumProvider.future);
      await container
          .read(postpartumProvider.notifier)
          .begin(DateTime(2026, 12, 1), birth: false);
      await tester.pumpAndSettle();
      await tapText(tester, 'Estimates are paused');
      await tapText(tester, 'Start again');
      expect(container.read(postpartumProvider).requireValue, isNull);
      expect(container.read(estimatePolicyProvider).period, isTrue);
    });
  });

  testWidgets('no companion means none, until one is chosen again', (
    tester,
  ) async {
    final container = await pump(tester, const CompanionSettingsPage());
    await tapText(tester, 'Hide');
    expect(container.read(companionEnabledProvider).requireValue, isFalse);
    expect(find.textContaining('Visit'), findsNothing);
    await tapText(tester, 'Miso');
    expect(container.read(companionEnabledProvider).requireValue, isTrue);
    expect(container.read(petProvider).requireValue.type, PetType.cat);
    expect(find.text('Visit Miso'), findsOneWidget);
  });

  group('about', () {
    test('the version shown is the version built', () {
      final line = File('pubspec.yaml')
          .readAsLinesSync()
          .firstWhere((l) => l.startsWith('version:'));
      expect(line.split(':').last.trim().split('+').first, appVersion);
    });

    testWidgets('links, tips and the required disclaimer', (tester) async {
      final container = await pump(tester, const AboutSettingsPage());
      expect(find.text(appVersion), findsOneWidget);
      expect(
        find.textContaining(
          'CycleCare is not a medical device and does not diagnose, treat, '
          'cure, or prevent any medical condition.',
        ),
        findsOneWidget,
      );
      await tapText(tester, 'Privacy policy');
      await tapText(tester, 'Terms');
      await tapText(tester, 'Get support');
      expect(opened.map((u) => u.toString()), [
        'https://cyclecare.lekhanhr.online/privacy/',
        'https://cyclecare.lekhanhr.online/terms/',
        'https://cyclecare.lekhanhr.online/support/',
      ]);
      await tapText(tester, 'Show tips again');
      expect(container.read(contextualTipsProvider).requireValue.on, isTrue);
    });
  });

  group('search', () {
    test('finds settings by the words people use', () {
      List<String> find(String query) => [
        for (final (_, entry) in searchSettings(query)) entry.title,
      ];
      expect(find('fahrenheit'), ['Temperature']);
      expect(find('dark mode'), ['Theme']);
      expect(find('PIN'), contains('App lock'));
      expect(find('delete'), ['Erase everything']);
      expect(find('  '), isEmpty);
      expect(find('zzz'), isEmpty);
    });

    Future<void> search(WidgetTester tester, String words) async {
      await tester.tap(find.byKey(const ValueKey('settings-search')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), words);
      await tester.pumpAndSettle();
    }

    testWidgets('a result opens on the setting itself', (tester) async {
      await pump(tester, const SettingsScreen(), size: const Size(390, 700));
      await search(tester, 'monday');
      await tapText(tester, 'Week starts on');
      expect(find.byType(AppearanceSettingsPage), findsOneWidget);
      // Far down its page, and in sight without scrolling.
      final at = tester.getCenter(find.text('Week starts on'));
      expect(at.dy, inInclusiveRange(60, 640));
      await tester.pumpAndSettle();
      // Back leads to the You page, not to the search.
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsNothing);
      expect(find.text('Your goal'), findsOneWidget);
    });

    testWidgets('a setting on the You page is scrolled to', (tester) async {
      await pump(tester, const SettingsScreen(), size: const Size(390, 700));
      expect(find.text('Daily water goal').hitTestable(), findsNothing);
      await search(tester, 'hydration');
      await tapText(tester, 'Daily water goal');
      expect(find.text('Daily water goal').hitTestable(), findsOneWidget);
    });

    testWidgets('every listed setting is really on its page', (tester) async {
      // Reminders and partner are listed by what they are for, not by a title.
      const pages = {
        SettingsSection.you: SettingsScreen(),
        SettingsSection.tools: SettingsScreen(),
        SettingsSection.predictions: PredictionsSettingsPage(),
        SettingsSection.appearance: AppearanceSettingsPage(),
        SettingsSection.companion: CompanionSettingsPage(),
        SettingsSection.data: DataSettingsScreen(),
        SettingsSection.about: AboutSettingsPage(),
      };
      for (final MapEntry(key: section, value: page) in pages.entries) {
        await pump(tester, page);
        for (final entry in section.entries) {
          expect(
            find.text(entry.title),
            findsWidgets,
            reason: '${section.title}: ${entry.title}',
          );
        }
        await tester.pumpWidget(const SizedBox.shrink());
      }
    });
  });

  group('arrows', () {
    testWidgets('only rows that open a page have one', (tester) async {
      await pump(tester, const SettingsScreen());
      bool arrow(String title) =>
          tester.widget<ListRow>(find.widgetWithText(ListRow, title)).showChevron;
      for (final page in ['Predictions', 'Contraception', 'Journal']) {
        expect(arrow(page), isTrue, reason: page);
      }
      for (final here in ['Birth year', 'Daily water goal']) {
        expect(arrow(here), isFalse, reason: here);
      }
    });
  });

  group('goal', () {
    testWidgets('the chosen card is marked, and another one asks first', (
      tester,
    ) async {
      final container = await pump(tester, const SettingsScreen());
      PictureChoice card(TrackingGoal goal) =>
          tester.widget(find.byKey(ValueKey('goal-${goal.name}')));
      expect(card(TrackingGoal.trackPeriods).selected, isTrue);
      await tapText(tester, 'Understand perimenopause');
      expect(find.text('Confirm switch'), findsOneWidget);
      await tapText(tester, 'Keep current mode');
      expect(
        container
            .read(cycleTrackerControllerProvider)
            .requireValue
            .preferences
            .goal,
        TrackingGoal.trackPeriods,
      );
    });
  });

  for (final (name, page) in const [
    ('You', SettingsScreen()),
    ('Predictions', PredictionsSettingsPage()),
    ('Appearance', AppearanceSettingsPage()),
    ('Companion', CompanionSettingsPage()),
    ('Data', DataSettingsScreen()),
    ('About', AboutSettingsPage()),
  ]) {
    testWidgets('$name fits a 320 px phone at 200% text', (tester) async {
      await pump(tester, page, size: const Size(320, 4000), scale: 2);
      expect(tester.takeException(), isNull);
    });
  }
}
