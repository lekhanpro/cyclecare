import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_settings_provider.dart';
import '../../../core/platform/web_frame.dart';
import '../../../core/services/haptics.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/units.dart';
import '../../../widgets/widgets.dart';
import 'settings_rows.dart';

class AppearanceSettingsPage extends ConsumerWidget {
  const AppearanceSettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(appSettingsSyncProvider);
    final glass = ref.watch(glassQualityProvider.select((q) => q.choice));
    final notifier = ref.read(appSettingsProvider.notifier);
    void save(Future<void> Function() write) => saveSetting(context, write);

    return GlassPageScaffold(
      title: 'Appearance and units',
      children: [
        SettingsGroup(
          children: [
            SettingsChoiceRow<ThemeMode>(
              label: 'Theme',
              segments: const {
                ThemeMode.system: 'Phone',
                ThemeMode.light: 'Light',
                ThemeMode.dark: 'Dark',
              },
              value: settings.themeMode,
              onChanged: (v) => save(() => notifier.setThemeMode(v)),
            ),
            SettingsBlockRow(
              label: 'Colours',
              child: Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final palette in AppPalette.values)
                    _PaletteOption(
                      palette: palette,
                      selected: palette == settings.palette,
                      onTap: () => save(() => notifier.setPalette(palette)),
                    ),
                ],
              ),
            ),
            SettingsChoiceRow<AppMotionPreference>(
              label: 'Motion',
              segments: const {
                AppMotionPreference.system: 'Phone',
                AppMotionPreference.play: 'Full',
                AppMotionPreference.pause: 'Reduced',
              },
              value: settings.motionPreference,
              onChanged: (v) => save(() => notifier.setMotionPreference(v)),
            ),
            SettingsChoiceRow<GlassQuality>(
              label: 'Glass',
              segments: {for (final q in GlassQuality.values) q: q.label},
              value: glass,
              description: settings.reduceTransparency
                  ? 'Reduce transparency is on, so surfaces stay solid.'
                  : glass.description,
              onChanged: (v) =>
                  save(() => ref.read(glassQualityProvider.notifier).choose(v)),
            ),
            SettingsSwitchRow(
              icon: AppIcons.contrast,
              title: 'Reduce transparency',
              subtitle: 'Solid surfaces instead of glass',
              value: settings.reduceTransparency,
              onChanged: (v) => save(() => notifier.setReduceTransparency(v)),
            ),
            // An iPhone does not let a website vibrate.
            if (webVibrates) SettingsSwitchRow(
              icon: AppIcons.vibrate,
              title: 'Haptics',
              subtitle: 'Small vibrations when you tap',
              value: settings.hapticsEnabled,
              onChanged: (v) => save(() => notifier.setHaptics(v)),
            ),
          ],
        ),
        const SectionGap(),
        SettingsGroup(
          title: 'Units and calendar',
          subtitle: 'Changes how values are shown. Your records stay exact.',
          children: [
            SettingsChoiceRow<TemperatureUnit>(
              label: 'Temperature',
              segments: {for (final u in TemperatureUnit.values) u: u.symbol},
              value: settings.units.temperature,
              onChanged: (v) => save(() => notifier.setTemperatureUnit(v)),
            ),
            SettingsChoiceRow<WeightUnit>(
              label: 'Weight',
              segments: {for (final u in WeightUnit.values) u: u.symbol},
              value: settings.units.weight,
              onChanged: (v) => save(() => notifier.setWeightUnit(v)),
            ),
            SettingsChoiceRow<VolumeUnit>(
              label: 'Water',
              segments: {for (final u in VolumeUnit.values) u: u.symbol},
              value: settings.units.volume,
              onChanged: (v) => save(() => notifier.setVolumeUnit(v)),
            ),
            SettingsChoiceRow<WeekStart>(
              label: 'Week starts on',
              segments: {for (final s in WeekStart.values) s: s.label},
              value: settings.weekStart,
              onChanged: (v) => save(() => notifier.setWeekStart(v)),
            ),
          ],
        ),
      ],
    );
  }
}

/// A named swatch. A pill keeps its label readable at 200% text, which a
/// fixed grid of circles cannot.
class _PaletteOption extends StatelessWidget {
  const _PaletteOption({
    required this.palette,
    required this.selected,
    required this.onTap,
  });

  final AppPalette palette;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadii.pill);
    final tone = palette.seed;
    return Pressable(
      onTap: selected
          ? null
          : () {
              Haptics.selection();
              onTap();
            },
      enabled: true,
      haptic: false,
      selected: selected,
      semanticLabel: '${palette.label} colours',
      excludeChildSemantics: true,
      inMutuallyExclusiveGroup: true,
      scale: 0.96,
      borderRadius: radius,
      child: AnimatedContainer(
        duration: Motion.of(context)(AppDurations.fast),
        curve: AppCurves.out,
        constraints: const BoxConstraints(minHeight: AppLayout.minTouchTarget),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        decoration: BoxDecoration(
          color: selected
              ? tone.withValues(alpha: context.isDark ? 0.28 : 0.13)
              : context.cardColor,
          borderRadius: radius,
          border: Border.all(
            color: selected ? tone : context.lineColor,
            width: selected ? AppStrokes.selected : AppStrokes.hairline,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: AppSpacing.xxl,
              height: AppSpacing.xxl,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: tone, shape: BoxShape.circle),
              child: selected
                  ? Icon(
                      AppIcons.check,
                      size: AppSpacing.lg,
                      color: context.cardColor,
                    )
                  : null,
            ),
            const SizedBox(width: AppSpacing.sm),
            Flexible(
              child: Text(
                palette.label,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: selected ? context.inkColor : context.mutedColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
