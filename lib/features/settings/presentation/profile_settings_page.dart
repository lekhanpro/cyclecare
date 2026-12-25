import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/app_settings_provider.dart';
import '../../../core/providers/today_provider.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../birth_control/application/birth_control_controller.dart';
import '../../birth_control/domain/birth_control_method.dart';
import '../../modes/mode_screens.dart';
import '../../tracking/application/cycle_tracker_controller.dart';
import '../../tracking/application/life_stage_provider.dart';
import '../../tracking/domain/cycle_models.dart';
import 'settings_rows.dart';

class ProfileSettingsPage extends ConsumerWidget {
  const ProfileSettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preferences = ref
        .watch(cycleTrackerControllerProvider)
        .valueOrNull
        ?.preferences;
    final units = ref.watch(appSettingsSyncProvider.select((s) => s.units));
    final goalMl = ref.watch(
      appSettingsSyncProvider.select((s) => s.hydrationGoalMl),
    );
    final method = ref.watch(birthControlProvider).valueOrNull?.method;
    final paused = ref.watch(postpartumProvider).valueOrNull;
    if (preferences == null) {
      return const GlassPageScaffold(
        title: 'Profile and goal',
        children: [SkeletonListRows()],
      );
    }
    final name = preferences.profileName.trim();

    return GlassPageScaffold(
      title: 'Profile and goal',
      children: [
        SettingsGroup(
          children: [
            SettingsNavRow(
              icon: AppIcons.person,
              title: 'Your name',
              value: name.isEmpty ? 'Not set' : name,
              onTap: () => _edit(context, preferences),
            ),
            SettingsNavRow(
              icon: AppIcons.calendar,
              title: 'Birth year',
              subtitle: 'Used only for notes that depend on age',
              value: preferences.profileBirthYear?.toString() ?? 'Not set',
              onTap: () => _edit(context, preferences),
            ),
          ],
        ),
        const SectionGap(),
        SettingsGroup(
          children: [
            SettingsBlockRow(
              label: 'Tracking for',
              child: Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final goal in TrackingGoal.values)
                    SelectableChip(
                      label: goal.label,
                      selected: goal == preferences.goal,
                      onSelected: (_) {
                        if (goal != preferences.goal) {
                          showModeChange(context, ref, goal);
                        }
                      },
                    ),
                ],
              ),
            ),
            SettingsNavRow(
              icon: AppIcons.pill,
              title: 'Contraception',
              subtitle: 'Hormonal methods pause fertile estimates',
              value: method == null || method == BirthControlMethod.none
                  ? 'Not set'
                  : method.shortLabel,
              onTap: () => context.push(AppRoutes.birthControl),
            ),
            if (paused != null)
              SettingsNavRow(
                icon: AppIcons.pauseCircle,
                title: 'Estimates are paused',
                subtitle: 'Since ${DateFormat('d MMM yyyy').format(paused.since)}. '
                    'They return with your next recorded period.',
                value: 'Resume',
                hint: 'Starts period estimates again now',
                onTap: () => _resume(context, ref),
              ),
          ],
        ),
        const SectionGap(),
        SettingsGroup(
          children: [
            SettingsNavRow(
              icon: AppIcons.water,
              title: 'Daily water goal',
              subtitle: 'Optional, for the water card on Today',
              value: goalMl == null ? 'Off' : units.volume.show(goalMl),
              onTap: () => _editWaterGoal(context, ref),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _edit(BuildContext context, CyclePreferences preferences) =>
      showAppSheet<void>(
        context: context,
        title: 'About you',
        child: _ProfileForm(preferences: preferences),
      );

  Future<void> _resume(BuildContext context, WidgetRef ref) async {
    final confirmed = await confirmAction(
      context,
      title: 'Start estimates again?',
      message: 'The first cycles after a pregnancy are often irregular, so '
          'early estimates may be well off.',
      confirmLabel: 'Start again',
      destructive: false,
    );
    if (confirmed) await ref.read(postpartumProvider.notifier).end();
  }

  Future<void> _editWaterGoal(BuildContext context, WidgetRef ref) async {
    final settings = ref.read(appSettingsSyncProvider);
    final volume = settings.units.volume;
    final chosen = await showAppSheet<int>(
      context: context,
      title: 'Daily water goal',
      child: Builder(
        builder: (sheet) => Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            SelectableChip(
              label: 'Off',
              selected: settings.hydrationGoalMl == null,
              onSelected: (_) => Navigator.of(sheet).pop(0),
            ),
            for (final ml in volume.goals)
              SelectableChip(
                label: volume.show(ml),
                selected: settings.hydrationGoalMl == ml,
                onSelected: (_) => Navigator.of(sheet).pop(ml),
              ),
          ],
        ),
      ),
    );
    if (chosen == null || !context.mounted) return;
    await saveSetting(
      context,
      () => ref
          .read(appSettingsProvider.notifier)
          .setHydrationGoalMl(chosen == 0 ? null : chosen),
    );
  }
}

class _ProfileForm extends ConsumerStatefulWidget {
  const _ProfileForm({required this.preferences});

  final CyclePreferences preferences;

  @override
  ConsumerState<_ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends ConsumerState<_ProfileForm> {
  late final _name = TextEditingController(
    text: widget.preferences.profileName,
  );
  late final _year = TextEditingController(
    text: widget.preferences.profileBirthYear?.toString() ?? '',
  );
  bool _saving = false;
  String? _yearError;

  @override
  void dispose() {
    _name.dispose();
    _year.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final thisYear = ref.read(todayProvider).year;
    final raw = _year.text.trim();
    final year = int.tryParse(raw);
    if (raw.isNotEmpty && (year == null || year < 1920 || year > thisYear)) {
      setState(() => _yearError = 'Enter a year from 1920 to $thisYear.');
      return;
    }
    setState(() {
      _saving = true;
      _yearError = null;
    });
    final saved = await saveSetting(context, () {
      final latest = ref
          .read(cycleTrackerControllerProvider)
          .requireValue
          .preferences;
      return ref
          .read(cycleTrackerControllerProvider.notifier)
          .updatePreferences(
            // Through JSON because copyWith cannot clear a birth year.
            CyclePreferences.fromJson({
              ...latest.toJson(),
              'profileName': _name.text.trim(),
              'profileBirthYear': year,
            }),
          );
    });
    if (!mounted) return;
    if (saved) {
      Navigator.of(context).pop();
    } else {
      setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextField(
        controller: _name,
        maxLength: 40,
        textCapitalization: TextCapitalization.words,
        textInputAction: TextInputAction.next,
        decoration: const InputDecoration(labelText: 'Name', counterText: ''),
      ),
      const SizedBox(height: AppSpacing.lg),
      TextField(
        controller: _year,
        keyboardType: TextInputType.number,
        maxLength: 4,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(
          labelText: 'Birth year (optional)',
          counterText: '',
          errorText: _yearError,
        ),
      ),
      const SizedBox(height: AppSpacing.xl),
      PrimaryButton(label: 'Save', loading: _saving, onPressed: _save),
    ],
  );
}
