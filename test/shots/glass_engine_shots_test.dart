// Liquid Glass engine, light and dark: content panes over the backdrop, the
// floating tab bar with its lens, controls (toggle, segmented thumb, chips,
// buttons), a sheet and an alert over a blurred page.
//
// Run: flutter test --dart-define=SHOTS=true test/shots/glass_engine_shots_test.dart
//
// flutter_tester has no Impeller, so these frames show the frosted tier. They
// say nothing about refraction: see "Glass checks" in DESIGN.md.

import 'package:cyclecare/core/router/app_router.dart';
import 'package:cyclecare/core/theme/app_icons.dart';
import 'package:cyclecare/core/theme/app_tokens.dart';
import 'package:cyclecare/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'shot_harness.dart';

class _Panes extends StatefulWidget {
  const _Panes();

  @override
  State<_Panes> createState() => _PanesState();
}

class _PanesState extends State<_Panes> {
  int _segment = 1;
  bool _on = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.xxl),
          children: [
            const PageHeader(eyebrow: 'Liquid Glass', title: 'Panes'),
            AppCard(
              child: Text(
                'A regular pane. Lit from the top-left, with a soft glow '
                'inside its top edge.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            GlassGroup(
              title: 'Grouped list',
              children: [
                ListRow(
                  icon: AppIcons.calendar,
                  title: 'Calendar',
                  onTap: () {},
                ),
                ListRow(
                  icon: AppIcons.reminders,
                  title: 'Reminders',
                  onTap: () {},
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            SegmentedTabs<int>(
              segments: const [
                SegmentOption(value: 0, label: 'Month'),
                SegmentOption(value: 1, label: 'Week'),
                SegmentOption(value: 2, label: 'Year'),
              ],
              value: _segment,
              onChanged: (v) => setState(() => _segment = v),
            ),
            const SizedBox(height: AppSpacing.md),
            Row(
              children: [
                AppToggle(
                  value: _on,
                  onChanged: (v) => setState(() => _on = v),
                ),
                const SizedBox(width: AppSpacing.md),
                AppToggle(
                  value: !_on,
                  onChanged: (v) => setState(() => _on = !v),
                ),
                const Spacer(),
                GlassIconButton(
                  icon: AppIcons.search,
                  semanticLabel: 'Search',
                  onTap: () {},
                ),
                const SizedBox(width: AppSpacing.sm),
                GlassIconButton(
                  icon: AppIcons.close,
                  semanticLabel: 'Close',
                  blur: true,
                  onTap: () {},
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                SelectableChip(
                  label: 'Cramps',
                  selected: true,
                  onSelected: (_) {},
                ),
                SelectableChip(
                  label: 'Headache',
                  selected: false,
                  onSelected: (_) {},
                ),
                SelectableChip(
                  label: 'Bloating',
                  icon: AppIcons.bloating,
                  selected: false,
                  onSelected: (_) {},
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            PrimaryButton(
              label: 'Log today',
              icon: AppIcons.plus,
              onPressed: () {},
            ),
            const SizedBox(height: AppSpacing.sm),
            PrimaryButton(label: 'Not now', outlined: true, onPressed: () {}),
            const SizedBox(height: AppSpacing.lg),
            Builder(
              builder: (context) => TextButton(
                key: const ValueKey('open-sheet'),
                onPressed: () => showAppSheet<void>(
                  context: context,
                  title: 'Period started today?',
                  child: const Text(
                    'A sheet is thick glass over a blurred, dimmed page.',
                  ),
                ),
                child: const Text('Open sheet'),
              ),
            ),
            Builder(
              builder: (context) => TextButton(
                key: const ValueKey('open-dialog'),
                onPressed: () => showGlassDialog<void>(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('Delete this entry?'),
                    content: const Text('An alert floats over a blurred page.'),
                    actions: [
                      TextButton(onPressed: () {}, child: const Text('Cancel')),
                    ],
                  ),
                ),
                child: const Text('Open dialog'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

void main() {
  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';

    testShot('glass panes $mode', (tester) async {
      await pumpShotScreen(tester, const _Panes(), dark: dark, height: 1200);
      await captureShot(tester, 'glass-panes-$mode');
      await tester.tap(find.byKey(const ValueKey('open-sheet')));
      await settleShot(tester);
      await captureShot(tester, 'glass-sheet-$mode');
      Navigator.of(tester.element(find.text('Period started today?'))).pop();
      await settleShot(tester);
      await tester.tap(find.byKey(const ValueKey('open-dialog')));
      await settleShot(tester);
      await captureShot(tester, 'glass-dialog-$mode');
      expect(tester.takeException(), isNull);
    });

    testShot('glass home and tab bar $mode', (tester) async {
      await pumpShotApp(
        tester,
        route: AppRoutes.home,
        dark: dark,
        height: 1000,
      );
      await captureShot(tester, 'glass-home-$mode');
      await tester.tap(find.byKey(const ValueKey('main-nav-2')));
      await settleShot(tester);
      await captureShot(tester, 'glass-insights-$mode');
      for (final (tab, name) in [
        ('1', 'calendar'),
        ('3', 'care'),
        ('log', 'log'),
      ]) {
        await tester.tap(find.byKey(ValueKey('main-nav-$tab')));
        await settleShot(tester);
        await captureShot(tester, 'glass-$name-$mode');
      }
      expect(tester.takeException(), isNull);
    });
  }
}
