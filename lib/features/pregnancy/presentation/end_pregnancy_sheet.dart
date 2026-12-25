import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/today_provider.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../application/pregnancy_controller.dart';
import 'care_widgets.dart';

enum PregnancyEnding { birth, ended, mistake }

/// The three ways to stop pregnancy tracking. Asks for no reason, and the day
/// is optional. Returns what was chosen once it has been saved.
Future<PregnancyEnding?> openEndPregnancy(BuildContext context) =>
    showAppSheet<PregnancyEnding>(
      context: context,
      title: 'Stop pregnancy tracking',
      child: const _EndSheet(),
    );

class _EndSheet extends ConsumerStatefulWidget {
  const _EndSheet();

  @override
  ConsumerState<_EndSheet> createState() => _EndSheetState();
}

class _EndSheetState extends ConsumerState<_EndSheet> {
  PregnancyEnding? _choice;
  DateTime? _day;
  bool _saving = false;

  Future<void> _save() async {
    final choice = _choice;
    if (choice == null) return;
    setState(() => _saving = true);
    final notifier = ref.read(pregnancyProvider.notifier);
    final DateTime day = _day ?? ref.read(todayProvider);
    final ok = await trySave(
      context,
      () => switch (choice) {
        PregnancyEnding.birth => notifier.endWithBirth(day),
        PregnancyEnding.ended => notifier.endWithoutBirth(day),
        PregnancyEnding.mistake => notifier.deactivate(),
      },
    );
    if (!mounted) return;
    setState(() => _saving = false);
    if (ok) Navigator.of(context).pop(choice);
  }

  Future<void> _pickDay() async {
    final today = ref.read(todayProvider);
    final start = ref.read(pregnancyProvider).valueOrNull?.gestationStart;
    final picked = await showDatePicker(
      context: context,
      initialDate: _day ?? today,
      firstDate: start != null && start.isBefore(today) ? start : today,
      lastDate: today,
      helpText: 'Which day?',
    );
    if (picked != null && mounted) setState(() => _day = picked);
  }

  @override
  Widget build(BuildContext context) {
    final day = _day;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (choice, title, subtitle) in const [
          (
            PregnancyEnding.birth,
            'My baby is here',
            'Move to after-birth tracking',
          ),
          (
            PregnancyEnding.ended,
            'My pregnancy has ended',
            'Everything about a baby stops at once',
          ),
          (
            PregnancyEnding.mistake,
            'I turned this on by mistake',
            'Go back to how things were',
          ),
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: Semantics(
              selected: _choice == choice,
              inMutuallyExclusiveGroup: true,
              child: AppCard(
                key: ValueKey('ending-${choice.name}'),
                emphasis: _choice == choice
                    ? CardEmphasis.tinted
                    : CardEmphasis.outlined,
                borderColor: _choice == choice ? context.accent.border : null,
                padding: AppInsets.compactCard,
                onTap: () => setState(() => _choice = choice),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: careTitle(context, size: 15)),
                          const SizedBox(height: 2),
                          Text(subtitle, style: careBody(context, size: 13)),
                        ],
                      ),
                    ),
                    Icon(
                      _choice == choice
                          ? AppIcons.checkCircle
                          : AppIcons.radioOff,
                      size: 20,
                      color: _choice == choice
                          ? context.accent.text
                          : context.mutedColor,
                    ),
                  ],
                ),
              ),
            ),
          ),
        if (_choice != null && _choice != PregnancyEnding.mistake) ...[
          const SizedBox(height: AppSpacing.sm),
          OutlinedButton.icon(
            onPressed: _pickDay,
            icon: const Icon(AppIcons.calendar, size: 18),
            label: Text(
              day == null
                  ? 'Today, or choose another day'
                  : DateFormat.yMMMEd().format(day),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        PrimaryButton(
          label: 'Continue',
          loading: _saving,
          onPressed: _choice == null ? null : _save,
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Your records stay on this phone.',
          textAlign: TextAlign.center,
          style: careBody(context, size: 13),
        ),
      ],
    );
  }
}
