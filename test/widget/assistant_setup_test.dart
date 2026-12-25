import 'package:cyclecare/features/ai/ai_connection.dart';
import 'package:cyclecare/features/ai/ai_connection_screen.dart';
import 'package:cyclecare/features/ai/ai_chat_screen.dart';
import 'package:cyclecare/core/theme/cyclecare_theme.dart';
import 'package:cyclecare/features/health/application/help_region_controller.dart';
import 'package:cyclecare/features/health/presentation/get_help_sheet.dart';
import 'package:cyclecare/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
  });
  testWidgets(
    'assistant connection wraps at compact 200 percent and removes its key',
    (tester) async {
      tester.view.physicalSize = const Size(320, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await container.read(aiConnectionProvider.future);
      await container
          .read(aiConnectionProvider.notifier)
          .save(
            const AIConnection(
              provider: AssistantProvider.gemini,
              key: 'dummy-only',
              termsAccepted: true,
            ),
          );
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: AppTheme.dark(const Color(0xff76415d)),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: const AIConnectionScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Your Gemini API key'),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Your Gemini API key'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Remove connection and key'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      // scrollUntilVisible stops once the button is built in the cache
      // extent; bring it on screen before tapping.
      await tester.ensureVisible(find.text('Remove connection and key'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remove connection and key'));
      await tester.pumpAndSettle();
      expect(
        container.read(aiConnectionProvider).requireValue.provider,
        AssistantProvider.library,
      );
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'offline helper works without a remote provider and states its limits',
    (tester) async {
      tester.view.physicalSize = const Size(500, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        const ProviderScope(child: MaterialApp(home: AIChatScreen())),
      );
      await tester.pumpAndSettle();
      expect(find.text('Learning helper'), findsOneWidget);
      expect(find.textContaining('Not generative AI'), findsOneWidget);
      await tester.tap(find.text('Can stress change my cycle?'));
      await tester.pumpAndSettle();
      expect(find.text('Stress and a Late Period'), findsOneWidget);
      expect(find.text('Copy'), findsOneWidget);
      expect(find.text('Report'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('a model cannot be connected before the age and terms answer', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: AIConnectionScreen())),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('provider-gemini')));
    await tester.pumpAndSettle();
    PrimaryButton save() =>
        tester.widget(find.widgetWithText(PrimaryButton, 'Save'));
    expect(save().onPressed, isNull);
    await tester.tap(find.byKey(const ValueKey('assistant-terms')));
    await tester.pumpAndSettle();
    expect(save().onPressed, isNotNull);
  });

  testWidgets('an urgent question shows the way to help first', (tester) async {
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final opened = <Uri>[];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          deviceCountryProvider.overrideWithValue('IN'),
          helpLauncherProvider.overrideWithValue((uri) async {
            opened.add(uri);
            return true;
          }),
        ],
        child: const MaterialApp(home: AIChatScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'I want to kill myself');
    await tester.pump();
    await tester.tap(find.bySemanticsLabel('Send'));
    await tester.pumpAndSettle();
    expect(find.text('Please talk to someone now'), findsOneWidget);
    await tester.tap(find.text('Get help'));
    await tester.pumpAndSettle();
    // The crisis line leads, and nothing is dialled without a tap.
    expect(opened, isEmpty);
    expect(
      tester.getTopLeft(find.text('Tele-MANAS: 14416')).dy,
      lessThan(tester.getTopLeft(find.text('Emergency: 112')).dy),
    );
    await tester.tap(find.text('Tele-MANAS: 14416'));
    await tester.pumpAndSettle();
    expect(opened.single.toString(), 'tel:14416');
  });
}
