import 'package:cyclecare/core/theme/app_colors.dart';
import 'package:cyclecare/core/theme/app_theme.dart';
import 'package:cyclecare/features/partner/domain/partner_share_code.dart';
import 'package:cyclecare/features/partner/partner_flows.dart';
import 'package:cyclecare/features/partner/application/partner_share_settings_controller.dart';
import 'package:cyclecare/features/partner/domain/partner_share_settings.dart';
import 'package:cyclecare/features/partner/partner_hub_screen.dart';
import 'package:cyclecare/features/partner/partner_view.dart';
import 'package:cyclecare/widgets/widgets.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/cycle_prediction_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _SeededController extends CycleTrackerController {
  @override
  Future<CycleTrackerState> build() async {
    final today = DateTime.now();
    final lastStart = DateTime(today.year, today.month, today.day)
        .subtract(const Duration(days: 2));
    final periods = [
      for (var i = 0; i < 4; i++)
        CycleEvent(
          id: 'p$i',
          startDate: lastStart.subtract(Duration(days: 28 * i)),
          endDate: lastStart.subtract(Duration(days: 28 * i - 4)),
        ),
    ];
    const prefs = CyclePreferences(
      profileName: 'Ava',
      onboardingCompleted: true,
    );
    return CycleTrackerState(
      periods: periods,
      logs: [DailyLog(date: today, mood: 'Calm', painLevel: 2)],
      preferences: prefs,
      prediction: const CyclePredictionService()
          .buildPrediction(periods: periods, preferences: prefs),
      selectedDate: today,
    );
  }
}

Widget _app(Widget home) => ProviderScope(
      overrides: [
        cycleTrackerControllerProvider.overrideWith(_SeededController.new),
      ],
      child: MaterialApp(
        theme: AppTheme.light(AppPalette.pinkRose.seed),
        home: home,
      ),
    );

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
}

void main() {
  GoogleFonts.config.allowRuntimeFetching = false;

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  void tall(WidgetTester tester) {
    tester.view.physicalSize = const Size(900, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  Map<String, Object> setUpWith(Set<PartnerCategory> categories,
          {bool paused = false}) =>
      {
        PartnerShareSettingsController.storageKey: PartnerShareSettings(
          categories: categories,
          paused: paused,
          consentedAt: DateTime(2026, 1, 1),
        ).encode(),
      };

  Future<void> openPreview(WidgetTester tester) async {
    await tester.ensureVisible(find.byKey(const ValueKey('partner-preview')));
    await tester.tap(find.byKey(const ValueKey('partner-preview')));
    await _settle(tester);
  }

  Future<void> back(WidgetTester tester) async {
    Navigator.of(tester.element(find.byType(PartnerTodayView))).pop();
    await _settle(tester);
  }

  testWidgets('switching mood on adds it to the live preview', (tester) async {
    tall(tester);
    SharedPreferences.setMockInitialValues(
      setUpWith({PartnerCategory.phase}),
    );
    await tester.pumpWidget(_app(const PartnerHubScreen()));
    await _settle(tester);

    await openPreview(tester);
    expect(find.text('This is what your partner sees'), findsOneWidget);
    expect(find.text('Calm'), findsNothing);

    await back(tester);
    final mood = find.descendant(
      of: find.byKey(const ValueKey('partner-category-mood')),
      matching: find.byType(AppToggle),
    );
    await tester.ensureVisible(mood);
    await tester.tap(mood);
    await _settle(tester);
    await openPreview(tester);
    expect(find.text('Calm'), findsOneWidget);
  });

  testWidgets('setup starts small and saves nothing until consent is ticked',
      (tester) async {
    tall(tester);
    await tester.pumpWidget(_app(const PartnerHubScreen()));
    await _settle(tester);
    expect(find.text('Never shared'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('partner-start-setup')));
    await _settle(tester);
    await tester.enterText(
      find.byKey(const ValueKey('partner-setup-name')),
      'Sam',
    );
    await tester.tap(find.byKey(const ValueKey('partner-setup-next')));
    await _settle(tester);
    // Step 2: the suggestions are on, fertility and mood are off.
    bool toggled(String wire) => tester
        .widget<AppToggle>(find.descendant(
          of: find.byKey(ValueKey('partner-setup-$wire')),
          matching: find.byType(AppToggle),
        ))
        .value;
    expect(toggled('phase'), isTrue);
    expect(toggled('next_period'), isTrue);
    expect(toggled('fertile'), isFalse);
    expect(toggled('mood'), isFalse);
    expect(toggled('symptoms'), isFalse);
    await tester.tap(find.byKey(const ValueKey('partner-setup-next')));
    await _settle(tester);

    final container = ProviderScope.containerOf(
      tester.element(find.byType(PartnerSetupScreen)),
    );
    // Step 3: Start sharing is disabled until the consent box is ticked.
    await tester.tap(find.byKey(const ValueKey('partner-setup-next')));
    await _settle(tester);
    expect(
      container.read(partnerShareSettingsProvider).value!.isSetUp,
      isFalse,
    );
    await tester.tap(find.byKey(const ValueKey('partner-setup-consent')));
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('partner-setup-next')));
    await _settle(tester);

    final saved = container.read(partnerShareSettingsProvider).value!;
    expect(saved.isSetUp, isTrue);
    expect(saved.partnerName, 'Sam');
    expect(saved.categories, PartnerShareSettings.suggestedCategories);
    expect(find.text('Sharing with Sam'), findsOneWidget);
  });

  testWidgets('pausing empties the preview; stopping withdraws consent',
      (tester) async {
    tall(tester);
    SharedPreferences.setMockInitialValues(
      setUpWith({PartnerCategory.phase, PartnerCategory.mood}),
    );
    await tester.pumpWidget(_app(const PartnerHubScreen()));
    await _settle(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(PartnerHubScreen)),
    );

    final pause = find.descendant(
      of: find.byKey(const ValueKey('partner-pause')),
      matching: find.byType(AppToggle),
    );
    await tester.ensureVisible(pause);
    await tester.tap(pause);
    await _settle(tester);
    expect(find.text('Sharing is paused'), findsOneWidget);
    await openPreview(tester);
    expect(find.text('Nothing shared yet'), findsOneWidget);
    expect(find.text('Calm'), findsNothing);
    await back(tester);

    await tester.ensureVisible(find.byKey(const ValueKey('partner-stop')));
    await tester.tap(find.byKey(const ValueKey('partner-stop')));
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('partner-confirm-stop')));
    await _settle(tester);
    final after = container.read(partnerShareSettingsProvider).value!;
    expect(after.isSetUp, isFalse);
    expect(after.categories, isEmpty);
    expect(find.byKey(const ValueKey('partner-start-setup')), findsOneWidget);
  });

  testWidgets('a code from encode() opens the dashboard', (tester) async {
    tall(tester);
    final now = DateTime.now();
    final code = encodeShareCode(PartnerSnapshot(
      createdAt: now,
      expiresAt: now.add(const Duration(days: 7)),
      ownerName: 'Ava',
      phase: 'Luteal',
      cycleDay: 20,
      note: 'Pizza tonight?',
    ));

    await tester.pumpWidget(_app(const PartnerOpenCodeScreen()));
    await _settle(tester);
    await tester.enterText(find.byKey(const Key('partner-code-field')), code);
    await tester.tap(find.text('Open'));
    await _settle(tester);

    expect(find.text('Luteal phase'), findsOneWidget);
    expect(find.text('Cycle day 20'), findsOneWidget);
    expect(find.text('Pizza tonight?'), findsOneWidget);
  });

  testWidgets('a mistyped code shows the checksum error', (tester) async {
    tall(tester);
    final now = DateTime.now();
    final code = encodeShareCode(PartnerSnapshot(
      createdAt: now,
      expiresAt: now.add(const Duration(days: 7)),
      phase: 'Luteal',
    ));
    final broken = code.replaceRange(6, 7, code[6] == 'A' ? 'B' : 'A');

    await tester.pumpWidget(_app(const PartnerOpenCodeScreen()));
    await _settle(tester);
    await tester.enterText(find.byKey(const Key('partner-code-field')), broken);
    await tester.tap(find.text('Open'));
    await _settle(tester);

    expect(
      find.text(const ShareCodeException(ShareCodeError.checksum).message),
      findsOneWidget,
    );
    expect(find.byType(PartnerDashboard), findsNothing);
  });
}
