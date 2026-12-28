import 'package:flutter/material.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/liquid_backdrop.dart';
import '../../settings/presentation/page_intro.dart';

/// The app around a page that comes before the records are open.
class WebPageApp extends StatelessWidget {
  const WebPageApp({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'CycleCare',
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light(AppPalette.values.first.seed),
    darkTheme: AppTheme.dark(AppPalette.values.first.seed),
    home: MotionScope(
      reduced: true,
      child: LiquidBackdrop(child: child),
    ),
  );
}

/// One message, and what can be done.
class WebPage extends StatelessWidget {
  const WebPage({
    super.key,
    required this.symbol,
    required this.title,
    required this.text,
    this.children = const [],
  });

  final String symbol;
  final String title;
  final String text;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.transparent,
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PageIntro(symbol, text, title: title),
                const SizedBox(height: AppSpacing.xl),
                for (final child in children) ...[
                  child,
                  const SizedBox(height: AppSpacing.md),
                ],
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
