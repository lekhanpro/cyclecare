// Kit gallery and the bottom navigation, light and dark.
//
// Run: tool/dev/flutterq.sh test --dart-define=SHOTS=true test/shots/kit_shots_test.dart
// Layout evidence only; behaviour lives in test/widget/kit_controls_test.dart.

import 'package:cyclecare/core/theme/cyclecare_theme.dart';
import 'package:cyclecare/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'shot_harness.dart';

/// The 3.1 choices: pills by category, discs, a rail of picture cards.
class _Choices extends StatelessWidget {
  const _Choices();

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.transparent,
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xl,
          vertical: AppSpacing.xl,
        ),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              ItemDisc(
                icon: AppIcons.flow,
                label: 'Period',
                tone: AppTone.rose,
                solid: true,
                onTap: () {},
              ),
              ItemDisc(
                symbol: 'headache',
                label: 'Symptoms',
                tone: AppTone.violet,
                onTap: () {},
              ),
              ItemDisc(
                symbol: 'happy',
                label: 'Mood',
                tone: AppTone.peach,
                selected: true,
                onTap: () {},
              ),
              ItemDisc(
                icon: AppIcons.pill,
                label: 'Pill',
                tone: AppTone.sage,
                onTap: () {},
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xl),
          Rail(
            height: 168,
            itemCount: 5,
            itemBuilder: (context, i) => PictureCard(
              eyebrow: 'Day 23',
              title: 'What this part of your cycle can feel like',
              symbol: const ['cramps', 'happy', 'headache', 'cravings', 'sleepy'][i],
              tone: AppTone.values[i],
              done: i == 1,
              onTap: () {},
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          for (final tone in AppTone.values) ...[
            AppCard(
              padding: AppInsets.compactCard,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tone.name, style: AppTextStyles.headline),
                  const SizedBox(height: AppSpacing.md),
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.xs,
                    children: [
                      for (final (i, label) in const [
                        'Cramps',
                        'Headache',
                        'Tender breasts',
                        'Tired',
                      ].indexed)
                        ItemPill(
                          label: label,
                          symbol: const [
                            'cramps',
                            'headache',
                            'tender_breasts',
                            'fatigue',
                          ][i],
                          tone: tone,
                          selected: i.isOdd,
                          strength: i == 1 ? 2 : 0,
                          onTap: () {},
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
        ],
      ),
    ),
  );
}

class _Gallery extends StatelessWidget {
  const _Gallery();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xxl),
          children: [
            const PageHeader(eyebrow: 'Kit', title: 'Controls'),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    onPressed: () {},
                    child: const Text('Save'),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () {},
                    child: const Text('Later'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                TextButton(onPressed: () {}, child: const Text('See all')),
                const Spacer(),
                IconButton(
                  onPressed: () {},
                  tooltip: 'Search',
                  icon: const Icon(AppIcons.search),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            PrimaryButton(
              label: 'Log today',
              icon: AppIcons.plus,
              onPressed: () {},
            ),
            const SizedBox(height: AppSpacing.md),
            const TextField(
              decoration: InputDecoration(hintText: 'Add a note'),
            ),
            const SizedBox(height: AppSpacing.md),
            SegmentedTabs<int>(
              segments: const [
                SegmentOption(value: 0, label: 'Month'),
                SegmentOption(value: 1, label: 'Week'),
                SegmentOption(value: 2, label: 'Year'),
              ],
              value: 0,
              onChanged: (_) {},
            ),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.sm,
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
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  ListRow(
                    title: 'Reminders',
                    subtitle: 'Period, pill and check-in',
                    icon: AppIcons.reminders,
                    value: '3 on',
                    showChevron: true,
                    onTap: () {},
                  ),
                  SwitchRow(
                    title: 'Show fertile window',
                    value: true,
                    onChanged: (_) {},
                    showDivider: false,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            const InfoBanner(
              title: 'Estimates',
              message: 'Predictions improve as you log more cycles.',
            ),
            const SizedBox(height: AppSpacing.md),
            const SkeletonListRows(count: 2, animate: false),
            const SizedBox(
              height: 360,
              child: EmptyStateView(
                title: 'Nothing logged yet',
                message: 'Your first check-in starts the picture.',
                icon: AppIcons.notes,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The 3.0 controls, in the states a still can show.
class _Controls extends StatelessWidget {
  const _Controls();

  static const _flow = [
    Choice('spot', 'Spotting', icon: AppIcons.flow, level: 0.12),
    Choice('light', 'Light', icon: AppIcons.flow, level: 0.35),
    Choice('medium', 'Medium', icon: AppIcons.flow, level: 0.65),
    Choice('heavy', 'Heavy', icon: AppIcons.flow, level: 1),
  ];

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: AppSpacing.lg);
    return Scaffold(
      floatingActionButton: GlassFab(
        icon: AppIcons.plus,
        label: 'Log',
        semanticLabel: 'Log today',
        onPressed: () {},
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
          children: [
            const PageHeader(title: 'Controls'),
            const SectionHeader(
              title: 'Buttons',
              subtitle: 'One solid colour per screen',
              actionLabel: 'See all',
              onAction: _nothing,
            ),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final kind in GlassButtonKind.values)
                  GlassButton(
                    label: switch (kind) {
                      GlassButtonKind.primary => 'Save',
                      GlassButtonKind.tonal => 'Edit',
                      GlassButtonKind.glass => 'Later',
                      GlassButtonKind.quiet => 'Skip',
                      GlassButtonKind.destructive => 'Delete',
                      GlassButtonKind.destructiveGlass => 'Remove',
                    },
                    kind: kind,
                    onPressed: () {},
                  ),
                const GlassButton(label: 'Off', onPressed: null),
                GlassButton(
                  label: 'Done',
                  state: GlassButtonState.success,
                  onPressed: () {},
                ),
                GlassButton(
                  label: 'Compact',
                  compact: true,
                  kind: GlassButtonKind.tonal,
                  onPressed: () {},
                ),
              ],
            ),
            gap,
            ChoiceChipGroup<String>(
              columns: 4,
              single: true,
              choices: _flow,
              selected: const {'medium'},
              onChanged: (_) {},
            ),
            gap,
            ChoiceChipGroup<String>(
              choices: const [
                Choice('calm', 'Calm', icon: AppIcons.heart),
                Choice('tired', 'Tired'),
                Choice('cramps', 'Cramps'),
              ],
              selected: const {'tired'},
              onChanged: (_) {},
            ),
            gap,
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  GlassSlider(
                    value: 6,
                    max: 10,
                    divisions: 10,
                    semanticLabel: 'Pain',
                    onChanged: (_) {},
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Wrap(
                    spacing: AppSpacing.md,
                    runSpacing: AppSpacing.md,
                    children: [
                      NumberStepper(
                        value: 6.5,
                        step: 0.5,
                        semanticLabel: 'Sleep',
                        format: (v) => '$v h',
                        onChanged: (_) {},
                      ),
                      NumberStepper(
                        value: null,
                        semanticLabel: 'Water',
                        onChanged: (_) {},
                      ),
                    ],
                  ),
                ],
              ),
            ),
            gap,
            const StatGrid(
              children: [
                StatTile(
                  label: 'Average cycle',
                  value: '28',
                  unit: 'days',
                  icon: AppIcons.calendar,
                  caption: 'From 6 cycles',
                ),
                StatTile(
                  label: 'Variation',
                  value: 'Not enough yet',
                  icon: AppIcons.chart,
                ),
              ],
            ),
            gap,
            Row(
              children: [
                ProgressRing(
                  value: 0.62,
                  semanticLabel: '5 of 8 glasses',
                  child: Text('5/8', style: AppTextStyles.title2),
                ),
                const SizedBox(width: AppSpacing.lg),
                const Expanded(
                  child: RangeBar(
                    start: 0.45,
                    end: 0.75,
                    likely: 0.6,
                    marker: 0.2,
                    startLabel: 'Dec 14',
                    endLabel: 'Dec 18',
                    semanticLabel: 'Estimated December 14 to 18',
                  ),
                ),
              ],
            ),
            gap,
            const InlineBanner(
              title: 'Estimated',
              message: 'Two more cycles will narrow this range.',
            ),
            gap,
            const SkeletonShimmer(
              animate: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ShimmerBlock(width: 180),
                  SizedBox(height: AppSpacing.sm),
                  ShimmerBlock(),
                ],
              ),
            ),
            const SizedBox(height: 120),
          ],
        ),
      ),
    );
  }
}

void _nothing() {}

void main() {
  for (final dark in [false, true]) {
    testShot('choices ${dark ? 'dark' : 'light'}', (tester) async {
      await pumpShotScreen(tester, const _Choices(), dark: dark, height: 1500);
      await captureShot(tester, 'kit-choices${dark ? '-dark' : ''}');
    });
  }

  testShot('controls at 320 and 200 percent', (tester) async {
    await pumpShotScreen(
      tester,
      const _Controls(),
      width: 320,
      height: 2600,
      textScale: 2,
    );
    await captureShot(tester, 'kit-controls-320-200');
    expect(tester.takeException(), isNull);
  });
  for (final route in ['home', 'calendar', 'log', 'insights', 'pet']) {
    testShot('$route at 320 and 200 percent', (tester) async {
      await pumpShotApp(
        tester,
        route: '/$route',
        width: 320,
        height: 700,
        textScale: 2,
      );
      await captureShot(tester, 'kit-$route-320-200');
    });
  }
  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';
    testShot('kit gallery $mode', (tester) async {
      await pumpShotScreen(tester, const _Gallery(), dark: dark, height: 1500);
      await captureShot(tester, 'kit-gallery-$mode');
    });
    testShot('controls $mode', (tester) async {
      await pumpShotScreen(tester, const _Controls(), dark: dark, height: 1500);
      await captureShot(tester, 'kit-controls-$mode');
      expect(tester.takeException(), isNull);
    });
    testShot('home nav $mode', (tester) async {
      await pumpShotApp(tester, route: '/home', dark: dark);
      await captureShot(tester, 'kit-home-nav-$mode');
    });
  }
}
