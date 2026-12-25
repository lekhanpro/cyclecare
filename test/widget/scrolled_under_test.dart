import 'package:cyclecare/core/theme/app_theme.dart';
import 'package:cyclecare/widgets/page_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('the app bar turns to glass while content is under it', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(const Color(0xFF793F58)),
        home: Scaffold(
          extendBodyBehindAppBar: true,
          appBar: const GlassAppBar(title: Text('Insights')),
          body: ListView(children: const [SizedBox(height: 3000)]),
        ),
      ),
    );
    double opacity() => tester
        .widget<AnimatedOpacity>(find.byKey(const ValueKey('app-bar-glass')))
        .opacity;
    expect(opacity(), 0);
    await tester.drag(find.byType(ListView), const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(opacity(), 1);
    await tester.drag(find.byType(ListView), const Offset(0, 400));
    await tester.pumpAndSettle();
    expect(opacity(), 0);
  });
}
