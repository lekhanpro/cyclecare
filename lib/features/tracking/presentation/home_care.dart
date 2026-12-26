import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/app_settings_provider.dart';
import '../../../core/providers/today_provider.dart';
import '../../../core/router/app_router.dart';
import '../../../core/services/haptics.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/date_helpers.dart';
import '../../../core/utils/units.dart';
import '../../../widgets/widgets.dart';
import '../../birth_control/application/birth_control_controller.dart';
import '../../birth_control/domain/birth_control_method.dart';
import '../../health/application/medicine_controller.dart';
import '../../reminders/application/reminders_controller.dart';
import '../../reminders/domain/reminder.dart';
import '../../reminders/domain/reminder_planner.dart';
import '../application/cycle_tracker_controller.dart';
import '../domain/hydration.dart';

/// Water, today's pill, a tick for each medicine and the reminders still to
/// come today, in one card.
class HomeCareCard extends ConsumerWidget {
  const HomeCareCard({super.key});

  /// Methods taken by mouth every day.
  static const pills = {
    BirthControlMethod.pill,
    BirthControlMethod.progestinPill,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pill = ref.watch(
      birthControlProvider.select((s) => s.valueOrNull?.method),
    );
    return AppCard(
      key: const ValueKey('home-care-card'),
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: RowDividers(
        visible: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const HomeWaterRow(),
            if (pills.contains(pill)) const _PillRow(),
            const _MedicineRows(),
            for (final (reminder, at) in _dueToday(ref))
              ListRow(
                title: reminder.name,
                icon: AppIcons.reminders,
                value: DateFormat.jm().format(at),
                showChevron: true,
                onTap: () => context.push(AppRoutes.reminders),
              ),
          ],
        ),
      ),
    );
  }

  /// At most three, soonest first. Water, pills and medicines have their own
  /// rows.
  static List<(Reminder, DateTime)> _dueToday(WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final now = ref.watch(clockProvider)();
    final facts = ref.watch(reminderFactsProvider);
    final due = <(Reminder, DateTime)>[
      for (final reminder
          in ref.watch(remindersControllerProvider).valueOrNull ??
              const <Reminder>[])
        if (reminder.enabled &&
            reminder.type != ReminderType.waterReminder &&
            reminder.type != ReminderType.pillReminder &&
            reminder.type != ReminderType.medicationReminder)
          if (planReminder(reminder, facts: facts, now: now).notices.firstOrNull
              case final next? when isSameDate(next.when, today))
            (reminder, next.when),
    ]..sort((a, b) => a.$2.compareTo(b.$2));
    return due.take(3).toList();
  }
}

String _shownWater(VolumeUnit unit, int ml) =>
    unit == VolumeUnit.millilitres ? formatWaterMl(ml) : unit.show(ml);

/// Adds [ml] to today's water, with an undo.
Future<void> addWater(BuildContext context, WidgetRef ref, int ml) async {
  final today = ref.read(todayProvider);
  final unit = ref.read(appSettingsSyncProvider).units.volume;
  final controller = ref.read(cycleTrackerControllerProvider.notifier);
  WaterEdit? edit;
  try {
    await controller.patchLog(today, (latest) {
      final next = WaterEdit.add(latest, today, ml);
      edit = next;
      return next.isNoOp ? latest : next.log;
    });
  } catch (_) {
    if (context.mounted) {
      showAppToast(
        context,
        message: 'Could not save. Today’s log is unchanged.',
        kind: ToastKind.error,
      );
    }
    return;
  }
  final done = edit;
  if (!context.mounted || done == null) return;
  if (done.isNoOp) {
    showAppToast(
      context,
      message: 'That is the most water a day can hold',
      kind: ToastKind.info,
    );
    return;
  }
  showUndoToast(
    context,
    message: '${_shownWater(unit, done.appliedMl)} added',
    onUndo: () => controller.patchLog(today, done.undo),
  );
}

/// Marks today's pill as taken or takes the mark back, with an undo.
Future<void> markPill(BuildContext context, WidgetRef ref, bool taken) async {
  final today = ref.read(todayProvider);
  final notifier = ref.read(birthControlProvider.notifier);
  Future<void> record(bool taken) => notifier.recordDay(
    today,
    taken ? CheckInStatus.taken : CheckInStatus.unrecorded,
  );
  try {
    await record(taken);
  } catch (_) {
    if (context.mounted) {
      showAppToast(
        context,
        message: 'Could not save. Try again.',
        kind: ToastKind.error,
      );
    }
    return;
  }
  if (!context.mounted) return;
  showUndoToast(
    context,
    message: taken ? 'Pill marked as taken' : 'Pill mark removed',
    onUndo: () => record(!taken),
  );
}

/// Today's water, with one-tap amounts and an undo.
///
/// With no goal set this shows only what was logged. A goal is the person's own
/// number from Settings, never a recommendation.
class HomeWaterRow extends ConsumerStatefulWidget {
  const HomeWaterRow({super.key});

  @override
  ConsumerState<HomeWaterRow> createState() => _HomeWaterRowState();
}

class _HomeWaterRowState extends ConsumerState<HomeWaterRow> {
  VolumeUnit get _volume => ref.read(appSettingsSyncProvider).units.volume;

  String _show(int ml) => _shownWater(_volume, ml);

  Future<void> _choose() async {
    final ml = await showAppSheet<int>(
      context: context,
      title: 'Add water',
      child: Builder(
        builder: (sheet) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final ml in _volume.quickAdds)
              ListRow(
                title: _show(ml),
                icon: AppIcons.water,
                showChevron: false,
                showDivider: ml != _volume.quickAdds.last,
                onTap: () => Navigator.of(sheet).pop(ml),
              ),
          ],
        ),
      ),
    );
    if (ml != null && mounted) await addWater(context, ref, ml);
  }

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(todayProvider);
    final goal = ref.watch(
      appSettingsSyncProvider.select((s) => s.hydrationGoalMl),
    );
    final log = ref.watch(
      cycleTrackerControllerProvider.select(
        (s) => s.valueOrNull?.logFor(today),
      ),
    );
    final volume = ref.watch(
      appSettingsSyncProvider.select((s) => s.units.volume),
    );
    // A glass: 250 ml, or 8 oz.
    final glass = volume.quickAdds[1];
    final progress = hydrationProgress(log, goalMl: goal, unit: volume);
    return _CareRow(
      key: const ValueKey('home-water-card'),
      title: 'Water',
      subtitle: progress.summary,
      semanticLabel: progress.semanticsLabel,
      semanticHint: 'Shows other amounts',
      leading: progress.hasGoal
          ? ProgressRing(
              value: progress.fraction,
              size: 44,
              strokeWidth: 4,
              semanticLabel: '',
              child: Icon(
                progress.goalReached ? AppIcons.check : AppIcons.water,
                size: 19,
                color: context.accent.text,
              ),
            )
          : const _Tile(icon: AppIcons.water),
      onTap: _choose,
      action: GlassButton(
        label: '+${_show(glass)}',
        kind: GlassButtonKind.tonal,
        compact: true,
        onPressed: () => addWater(context, ref, glass),
      ),
    );
  }
}

/// A row with its own button. The two are separate targets, so the button can
/// be reached with a screen reader.
class _CareRow extends StatelessWidget {
  const _CareRow({
    super.key,
    required this.leading,
    required this.title,
    required this.subtitle,
    required this.onTap,
    required this.action,
    this.semanticLabel,
    this.semanticHint,
  });

  final Widget leading;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Widget action;
  final String? semanticLabel;
  final String? semanticHint;

  @override
  Widget build(BuildContext context) {
    final text = Pressable(
      onTap: onTap,
      scale: 0.99,
      haptic: false,
      semanticLabel: semanticLabel ?? '$title, $subtitle',
      semanticHint: semanticHint,
      excludeChildSemantics: true,
      child: Row(
        children: [
          SizedBox.square(dimension: 44, child: leading),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTextStyles.body(
                    fontSize: 16,
                    height: 1.3,
                    letterSpacing: -0.2,
                    fontWeight: FontWeight.w600,
                  ).copyWith(color: context.inkColor),
                ),
                Text(
                  subtitle,
                  style: AppTextStyles.footnote.copyWith(
                    color: context.mutedColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    final large = MediaQuery.textScalerOf(context).scale(10) > 13;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: large
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                text,
                const SizedBox(height: AppSpacing.sm),
                action,
              ],
            )
          : Row(
              children: [
                Expanded(child: text),
                const SizedBox(width: AppSpacing.md),
                action,
              ],
            ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.icon});
  final IconData icon;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: context.accent.surface,
      borderRadius: BorderRadius.circular(AppRadii.field),
    ),
    child: Icon(icon, size: 22, color: context.accent.text),
  );
}

class _PillRow extends ConsumerWidget {
  const _PillRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final taken = ref.watch(
      birthControlCheckInsProvider.select((all) => all[bcDateKey(today)]),
    );
    final pack = ref.watch(pillPackProvider);
    final position = pack.dayOfPack(today);
    final pause = position != null && pack.isBreakDay(position);
    return _CareRow(
      key: const ValueKey('home-pill-row'),
      title: 'Pill',
      subtitle: taken == true
          ? 'Taken today'
          : pause
          ? 'Break day in your pack'
          : 'Not marked yet',
      leading: const _Tile(icon: AppIcons.pill),
      semanticHint: 'Opens birth control',
      onTap: () => context.push(AppRoutes.birthControl),
      action: GlassButton(
        label: taken == true ? 'Taken' : 'Mark taken',
        icon: taken == true ? AppIcons.check : null,
        kind: GlassButtonKind.tonal,
        compact: true,
        semanticHint: taken == true ? 'Removes the mark' : null,
        onPressed: () {
          Haptics.selection();
          markPill(context, ref, taken != true);
        },
      ),
    );
  }
}

/// Today's medicines, one tick each. Watched apart from the card, so a tick
/// rebuilds these rows and not the water above them.
class _MedicineRows extends ConsumerWidget {
  const _MedicineRows();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final days =
        ref.watch(medicineDaysProvider).valueOrNull ?? const MedicineDays();
    final due = [
      for (final entry in ref.watch(medicineEntriesProvider))
        if (entry.medicine.whenNeeded || entry.medicine.isDueOn(today)) entry,
    ];
    if (due.isEmpty) {
      // Always a way in, also before there is a first one.
      return ListRow(
        key: const ValueKey('home-medicines'),
        leading: const AppSymbol('medicine', size: 44),
        title: 'Medicines',
        subtitle: ref.watch(medicineEntriesProvider).isEmpty
            ? 'Add one and tick it off here'
            : 'None due today',
        showChevron: true,
        onTap: () => context.push(AppRoutes.medicines),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final entry in due)
          _MedicineRow(
            entry: entry,
            taken: days.isTaken(entry.medicine.id, today),
          ),
      ],
    );
  }
}

class _MedicineRow extends ConsumerWidget {
  _MedicineRow({required this.entry, required this.taken})
    : super(key: ValueKey('home-medicine-${entry.medicine.id}'));

  final MedicineEntry entry;
  final bool taken;

  Future<void> _set(BuildContext context, WidgetRef ref, bool taken) async {
    final today = ref.read(todayProvider);
    final notifier = ref.read(medicineDaysProvider.notifier);
    final medicine = entry.medicine;
    try {
      await notifier.setTaken(medicine, today, taken);
    } catch (_) {
      if (context.mounted) {
        showAppToast(
          context,
          message: 'Could not save. Try again.',
          kind: ToastKind.error,
        );
      }
      return;
    }
    if (!context.mounted) return;
    showUndoToast(
      context,
      message: taken
          ? '${medicine.name} marked as taken'
          : '${medicine.name} mark removed',
      onUndo: () => notifier.setTaken(medicine, today, !taken),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final medicine = entry.medicine;
    final reminder = entry.reminder;
    final details = [
      ?medicine.dose,
      if (medicine.whenNeeded)
        'when needed'
      else if (reminder != null && reminder.enabled)
        TimeOfDay(hour: reminder.hour, minute: reminder.minute).format(context),
    ].join(', ');
    return _CareRow(
      title: medicine.name,
      subtitle: details.isEmpty
          ? taken
                ? 'Taken today'
                : 'Not marked yet'
          : details[0].toUpperCase() + details.substring(1),
      leading: const _Tile(icon: AppIcons.medicine),
      semanticHint: 'Opens your medicines',
      onTap: () => context.push(AppRoutes.medicines),
      action: GlassButton(
        label: taken ? 'Taken' : 'Mark taken',
        icon: taken ? AppIcons.check : null,
        kind: GlassButtonKind.tonal,
        compact: true,
        semanticHint: taken
            ? 'Removes the mark for ${medicine.name}'
            : medicine.name,
        onPressed: () {
          Haptics.selection();
          _set(context, ref, !taken);
        },
      ),
    );
  }
}
