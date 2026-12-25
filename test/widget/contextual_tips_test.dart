import 'package:cyclecare/core/theme/app_theme.dart';
import 'package:cyclecare/features/tour/contextual_tips.dart';
import 'package:cyclecare/widgets/app_feedback.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<ProviderContainer> pump(
    WidgetTester tester,
    String path, {
    ProviderContainer? container,
    double scale = 1,
  }) async {
    final c = container ?? ProviderContainer();
    if (container == null) addTearDown(c.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
          theme: AppTheme.light(const Color(0xff79516a)),
          // Mounted above the navigator, as in the app.
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              disableAnimations: true,
              textScaler: TextScaler.linear(scale),
            ),
            child: ContextualTipLayer(path: path, child: child!),
          ),
          home: Scaffold(
            body: Align(
              alignment: Alignment.bottomCenter,
              child: TextButton(onPressed: () {}, child: const Text('Page')),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return c;
  }

  testWidgets('nothing shows until tips are on', (tester) async {
    await pump(tester, '/calendar');
    expect(find.text(contextualTips['/calendar']!), findsNothing);
  });

  testWidgets('a tip shows once, and closing it is remembered', (tester) async {
    final container = await pump(tester, '/calendar');
    await container.read(contextualTipsProvider.notifier).restart();
    await tester.pumpAndSettle();
    expect(find.text(contextualTips['/calendar']!), findsOneWidget);
    expect(tester.takeException(), isNull);

    // The page underneath still works.
    await tester.tap(find.text('Page'));
    await tester.tap(find.bySemanticsLabel('Close tip'));
    await tester.pumpAndSettle();
    expect(find.text(contextualTips['/calendar']!), findsNothing);

    final reopened = ProviderContainer();
    addTearDown(reopened.dispose);
    final state = await reopened.read(contextualTipsProvider.future);
    expect(state.tipFor('/calendar'), isNull);
    expect(state.tipFor('/log'), isNotNull);
  });

  testWidgets('a tip steps aside for a sheet and comes back', (tester) async {
    final container = await pump(tester, '/calendar');
    await container.read(contextualTipsProvider.notifier).restart();
    await tester.pumpAndSettle();
    final tip = find.text(contextualTips['/calendar']!);
    showAppSheet<void>(
      context: tester.element(find.text('Page')),
      title: 'Edit',
      child: const SizedBox(height: 200),
    );
    await tester.pumpAndSettle();
    expect(tip, findsNothing);
    Navigator.of(tester.element(find.text('Edit'))).pop();
    await tester.pumpAndSettle();
    expect(tip, findsOneWidget);
  });

  testWidgets('a tip can be swiped away', (tester) async {
    final container = await pump(tester, '/log');
    await container.read(contextualTipsProvider.notifier).restart();
    await tester.pumpAndSettle();
    await tester.fling(
      find.text(contextualTips['/log']!),
      const Offset(0, 200),
      1000,
    );
    await tester.pumpAndSettle();
    expect(find.text(contextualTips['/log']!), findsNothing);
  });

  testWidgets('fits a small phone at 200% text', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = await pump(tester, '/home', scale: 2);
    await container.read(contextualTipsProvider.notifier).restart();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
