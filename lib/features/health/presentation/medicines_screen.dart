import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/today_provider.dart';
import '../../../core/services/haptics.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/calendar_day.dart';
import '../../../widgets/widgets.dart';
import '../../birth_control/presentation/dose_month.dart'
    show DoseDot, DoseMark;
import '../../pregnancy/presentation/care_widgets.dart';
import '../application/medicine_controller.dart';
import 'medicine_editor.dart';

/// Every medicine with its last seven days, each day a tick.
class MedicinesScreen extends ConsumerWidget {
  const MedicinesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(medicineEntriesProvider);
    return GlassPageScaffold(
      title: 'Medicines',
      children: [
        if (entries.isEmpty)
          EmptyState(
            icon: AppIcons.medicine,
            title: 'What do you take?',
            message:
                'Add each medicine or supplement, then tick it off on Today. '
                'It can go into your doctor’s report.',
            actionLabel: 'Add a medicine',
            onAction: () => openMedicineEditor(context),
          )
        else ...[
          for (final entry in entries) ...[
            MedicineCard(entry: entry),
            const SizedBox(height: AppSpacing.md),
          ],
          GlassButton(
            label: 'Add a medicine',
            icon: AppIcons.plus,
            kind: GlassButtonKind.tonal,
            expand: true,
            onPressed: () => openMedicineEditor(context),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        Text(
          'CycleCare only keeps the record. For a missed or extra dose, read '
          'the leaflet or ask a pharmacist.',
          style: careBody(context, size: 13),
        ),
      ],
    );
  }
}

class MedicineCard extends ConsumerWidget {
  const MedicineCard({super.key, required this.entry});

  final MedicineEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final medicine = entry.medicine;
    final reminder = entry.reminder;
    final today = ref.watch(todayProvider);
    final days =
        ref.watch(medicineDaysProvider).valueOrNull ?? const MedicineDays();
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SpringPressable(
            onTap: () => openMedicineEditor(context, entry: entry),
            growth: -4,
            haptic: false,
            semanticLabel: [
              medicine.name,
              ?medicine.dose,
              medicine.daysLabel,
            ].join(', '),
            semanticHint: 'Edits this medicine',
            excludeChildSemantics: true,
            child: Row(
              children: [
                const ToneDisc(
                  icon: AppIcons.medicine,
                  tone: AppTone.sage,
                  diameter: 44,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(medicine.name, style: careTitle(context)),
                      if (medicine.dose != null)
                        Text(
                          medicine.dose!,
                          style: careBody(
                            context,
                          ).copyWith(color: context.inkColor),
                        ),
                      Text(
                        [
                          medicine.daysLabel,
                          if (reminder != null && reminder.enabled)
                            'reminder at ${TimeOfDay(hour: reminder.hour, minute: reminder.minute).format(context)}',
                        ].join(', '),
                        style: careBody(context, size: 13),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Icon(AppIcons.edit, size: 18, color: context.mutedColor),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              for (var ago = 6; ago >= 0; ago--)
                Expanded(
                  child: _DayTick(
                    medicine: medicine,
                    day: addCalendarDays(today, -ago),
                    isToday: ago == 0,
                    taken: days.isTaken(
                      medicine.id,
                      addCalendarDays(today, -ago),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DayTick extends ConsumerWidget {
  const _DayTick({
    required this.medicine,
    required this.day,
    required this.isToday,
    required this.taken,
  });

  final Medicine medicine;
  final DateTime day;
  final bool isToday;
  final bool taken;

  @override
  Widget build(BuildContext context, WidgetRef ref) => SpringPressable(
    onTap: () async {
      final ok = await trySave(
        context,
        () => ref
            .read(medicineDaysProvider.notifier)
            .setTaken(medicine, day, !taken),
      );
      if (ok) Haptics.commit();
    },
    haptic: false,
    growth: 4,
    selected: taken,
    semanticLabel:
        '${medicine.name}, '
        '${isToday ? 'today' : DateFormat.MMMEd().format(day)}',
    semanticValue: taken ? 'Taken' : 'Not marked',
    excludeChildSemantics: true,
    minimumSize: const Size(0, 54),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        children: [
          Text(
            isToday ? 'Today' : DateFormat.E().format(day).substring(0, 1),
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.visible,
            textScaler: TextScaler.noScaling,
            style: careBody(context, size: 12).copyWith(
              color: isToday ? context.inkColor : null,
              fontWeight: isToday ? FontWeight.w600 : null,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          // A day it is not due is quieter, and can still be ticked.
          DoseDot(
            mark: taken ? DoseMark.taken : DoseMark.open,
            faint: !medicine.whenNeeded && !medicine.isDueOn(day),
          ),
        ],
      ),
    ),
  );
}
