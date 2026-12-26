import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_settings_provider.dart';
import '../../../core/providers/today_provider.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../tracking/application/cycle_tracker_controller.dart';
import '../../tracking/domain/cycle_models.dart';
import 'settings_rows.dart';

/// Name and birth year.
Future<void> showAboutYouSheet(
  BuildContext context,
  CyclePreferences preferences,
) => showAppSheet<void>(
  context: context,
  title: 'About you',
  child: _ProfileForm(preferences: preferences),
);

/// How much to drink a day, or no goal.
Future<void> showWaterGoalSheet(BuildContext context, WidgetRef ref) async {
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
          ItemPill(
            label: 'No goal',
            symbol: 'none',
            tone: AppTone.blue,
            exclusive: true,
            selected: settings.hydrationGoalMl == null,
            onTap: () => Navigator.of(sheet).pop(0),
          ),
          for (final ml in volume.goals)
            ItemPill(
              label: volume.show(ml),
              symbol: 'water',
              tone: AppTone.blue,
              exclusive: true,
              selected: settings.hydrationGoalMl == ml,
              onTap: () => Navigator.of(sheet).pop(ml),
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
