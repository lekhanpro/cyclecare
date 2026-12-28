import 'package:cyclecare/core/platform/platform_parts.dart';
import 'package:cyclecare/core/theme/cyclecare_theme.dart';
import 'package:cyclecare/features/app/web/install_guide.dart';
import 'package:cyclecare/features/reminders/reminders_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _app(Widget child, {double text = 1, Brightness? look}) => ProviderScope(
  child: MaterialApp(
    theme: look == Brightness.dark
        ? AppTheme.dark(AppPalette.pinkRose.seed)
        : AppTheme.light(AppPalette.pinkRose.seed),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(text),
        disableAnimations: true,
      ),
      child: child!,
    ),
    home: child,
  ),
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => debugWebApp = false);

  testWidgets('Reminders on the web promise only what works', (tester) async {
    debugWebApp = true;
    tester.view.physicalSize = const Size(390 * 3, 3000 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app(const RemindersScreen()));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Let your calendar ring'), findsOneWidget);
    expect(find.text('In your calendar'), findsOneWidget);
    // Rows for things only a real app can do.
    expect(find.text('Send a test'), findsNothing);
    expect(find.text('Hidden'), findsNothing);
    expect(find.text('Allow notifications'), findsNothing);
    debugWebApp = false;
  });

  for (final browser in InstallBrowser.values) {
    for (final look in Brightness.values) {
      testWidgets('the guide fits, $browser, $look, large text', (
        tester,
      ) async {
        tester.view.physicalSize = const Size(320 * 2, 568 * 2);
        tester.view.devicePixelRatio = 2;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          _app(
            Scaffold(
              body: SingleChildScrollView(
                child: InstallGuide(browser: browser),
              ),
            ),
            text: 2,
            look: look,
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(
          find.textContaining(
            browser == InstallBrowser.insideApp
                ? 'Open Safari'
                : 'Add to Home Screen',
          ),
          findsWidgets,
        );
      });
    }
  }
}
