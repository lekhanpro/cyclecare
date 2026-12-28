import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/platform/platform_parts.dart';
import '../../core/providers/today_provider.dart';
import '../../core/services/notification_access.dart';
import '../../core/services/notification_service.dart';
import '../../core/theme/cyclecare_theme.dart';
import '../../core/utils/calendar_day.dart';
import '../../widgets/widgets.dart';
import '../birth_control/application/birth_control_controller.dart';
import '../birth_control/domain/birth_control_method.dart';
import '../health/application/medicine_controller.dart';
import '../health/presentation/medicine_editor.dart';
import '../settings/presentation/settings_rows.dart';
import '../tracking/application/life_stage_provider.dart';
import 'application/reminders_controller.dart';
import 'presentation/calendar_card.dart';
import 'reminder_editor.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Reminders
//
// One screen owns every notification the app can send. What is on is a row that
// says what the phone will actually do next: a date, every day, or why it is
// waiting, with its time one tap from changing. What is off is a pill, one tap
// from on. A switch never shows "on" while the phone would throw the reminder
// away.
// ─────────────────────────────────────────────────────────────────────────────

class RemindersScreen extends ConsumerWidget {
  const RemindersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reminders = ref.watch(remindersControllerProvider);
    return GlassPageScaffold(
      title: 'Reminders',
      children: reminders.when(
        skipLoadingOnReload: true,
        loading: () => const [SkeletonListRows()],
        error: (_, __) => [
          ErrorRetryView(
            noteTitle: 'Could not open your reminders',
            noteMessage: 'They are still saved on this phone.',
            retryLabel: 'Try again',
            onRetry: () => ref.invalidate(remindersControllerProvider),
          ),
        ],
        data: (list) => _body(context, ref, list),
      ),
    );
  }

  List<Widget> _body(
    BuildContext context,
    WidgetRef ref,
    List<Reminder> reminders,
  ) {
    final method = ref.watch(birthControlProvider).valueOrNull?.method;
    final policy = ref.watch(estimatePolicyProvider);
    // A paused life stage is not offered more reminders about a cycle. One
    // that is on stays, so it can say why it waits and be switched off.
    final cycle = [
      for (final r in reminders)
        if (r.type.isCycle &&
            (r.enabled ||
                (policy.phases &&
                    (policy.fertility || !r.type.needsFertilityEstimate))))
          r,
    ];
    final doses = reminders
        .where((r) => r.type.isDose && _fitsMethod(r, method))
        .toList();
    final care = reminders
        .where((r) => !r.type.isCycle && !r.type.isDose)
        .toList();

    return [
      const _Notices(),
      if (!canNotifyWhenClosed) ...[
        const CalendarCard(),
        const SectionGap(),
      ],
      if (cycle.isNotEmpty) ...[
        _Group(title: 'Your cycle', reminders: cycle),
        const SectionGap(),
      ],
      _Group(
        title: 'Contraception and medicine',
        reminders: doses,
        add: ItemPill(
          label: 'Add a medicine',
          icon: AppIcons.plus,
          tone: AppTone.sage,
          onTap: () => openMedicineEditor(context, remind: true),
        ),
      ),
      const SectionGap(),
      _Group(
        title: 'Daily care',
        reminders: care,
        add: ItemPill(
          label: 'Add your own',
          icon: AppIcons.plus,
          onTap: () => openReminderEditor(context),
        ),
      ),
      const SectionGap(),
      const _Discretion(),
      if (canNotifyWhenClosed) ...[const SectionGap(), const _Delivery()],
    ];
  }

  /// A recorded method hides the reminders of the others. One already switched
  /// on always stays visible, so it can be switched off.
  static bool _fitsMethod(Reminder reminder, BirthControlMethod? method) {
    if (reminder.enabled) return true;
    final needed = switch (reminder.type) {
      ReminderType.pillReminder => const [
        BirthControlMethod.pill,
        BirthControlMethod.progestinPill,
      ],
      ReminderType.patchReminder => const [BirthControlMethod.patch],
      ReminderType.ringReminder => const [BirthControlMethod.ring],
      ReminderType.injectionReminder => const [BirthControlMethod.injection],
      _ => null,
    };
    return needed == null ||
        method == null ||
        method == BirthControlMethod.none ||
        method == BirthControlMethod.other ||
        needed.contains(method);
  }
}

bool _canDeliver(NotificationEnvironment env) =>
    !env.blocked && !env.canRequest;

/// Whatever stands between the person and their reminders, and nothing else.
class _Notices extends ConsumerWidget {
  const _Notices();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final report = ref.watch(reminderScheduleReportProvider);
    final saveError = ref.watch(reminderSaveErrorProvider);
    final policy = ref.watch(estimatePolicyProvider);
    final reminders =
        ref.watch(remindersControllerProvider).valueOrNull ?? const [];
    final env = report.environment;
    final controller = ref.read(remindersControllerProvider.notifier);
    final pillOn = reminders.any(
      (r) => r.enabled && r.type == ReminderType.pillReminder,
    );

    final notices = [
      if (saveError != null)
        InfoBanner(
          icon: AppIcons.warning,
          tone: AppColors.error,
          title: 'Change not saved',
          message: saveError,
          actionLabel: 'Retry change',
          onAction: () =>
              performReminderEdit(context, controller.retryLastEdit),
        ),
      if (env.canRequest)
        InfoBanner(
          icon: AppIcons.bellOff,
          tone: AppColors.info,
          title: 'Notifications are off',
          message: 'Your phone will ask once. Tracking works either way.',
          actionLabel: 'Allow notifications',
          onAction: () =>
              performReminderEdit(context, controller.requestPermission),
        )
      else if (env.blocked)
        InfoBanner(
          icon: AppIcons.bellOff,
          tone: AppColors.warning,
          title: 'Notifications are blocked',
          message:
              'Your choices are saved. Allow CycleCare in your phone’s '
              'settings and they start again.',
          actionLabel: env.canOpenSystemSettings ? 'Open phone settings' : null,
          onAction: env.canOpenSystemSettings
              ? () => openPhoneSettings(context, ref)
              : null,
        ),
      if (_canDeliver(env) && pillOn && !env.exactAlarms)
        InfoBanner(
          icon: AppIcons.clock,
          tone: AppColors.info,
          title: 'Your pill reminder may arrive late',
          message:
              'Android groups reminders to save battery. You can let '
              'CycleCare send this one on the minute.',
          actionLabel: 'Allow exact time',
          onAction: () =>
              performReminderEdit(context, controller.requestExactAlarms),
        ),
      if (report.hasFailures)
        InfoBanner(
          icon: AppIcons.warning,
          tone: AppColors.warning,
          title: 'Some reminders are not set',
          message: {for (final f in report.failures) f.reason}.join('\n'),
          actionLabel: 'Try again',
          onAction: () =>
              performReminderEdit(context, controller.refreshSchedule),
        ),
      if (!policy.phases && policy.explanation != null)
        InfoBanner(
          icon: AppIcons.pauseCircle,
          tone: AppColors.info,
          message: policy.explanation!,
        ),
    ];
    return Column(
      children: [
        for (final notice in notices) ...[
          notice,
          const SizedBox(height: AppSpacing.lg),
        ],
      ],
    );
  }
}

/// What is on as rows, then everything else that can be, as pills. One tap on
/// a pill switches it on and it becomes a row.
class _Group extends ConsumerWidget {
  const _Group({required this.title, required this.reminders, this.add});

  final String title;
  final List<Reminder> reminders;
  final Widget? add;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Something the person made themselves stays a row while it is off.
    final rows = [
      for (final r in reminders)
        if (r.enabled || r.type.isUserNamed) r,
    ];
    final offered = [
      for (final r in reminders)
        if (!r.enabled && !r.type.isUserNamed) r,
    ];
    final pills = [
      for (final r in offered)
        ItemPill(
          key: ValueKey('offer-${r.id}'),
          label: r.name,
          symbol: reminderSymbol(r.type),
          tone: reminderTone(r.type),
          semanticLabel: '${r.name}, off',
          semanticHint: 'Switches this reminder on',
          onTap: () => _toggleReminder(context, ref, r, true),
        ),
      ?add,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(title: title),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, r) in rows.indexed) ...[
                if (i > 0) const _Line(),
                _ReminderRow(r),
              ],
              if (rows.isNotEmpty && pills.isNotEmpty) const _Line(),
              if (pills.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (offered.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.xs,
                            0,
                            AppSpacing.xs,
                            AppSpacing.xs,
                          ),
                          child: Text(
                            'Tap to turn on',
                            style: AppTextStyles.footnote.copyWith(
                              color: context.mutedColor,
                            ),
                          ),
                        ),
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.xs,
                        children: pills,
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Line extends StatelessWidget {
  const _Line();

  @override
  Widget build(BuildContext context) => Divider(
    height: AppStrokes.hairline,
    thickness: AppStrokes.hairline,
    indent: AppSpacing.lg,
    endIndent: AppSpacing.lg,
    color: context.lineColor,
  );
}

Future<void> _toggleReminder(
  BuildContext context,
  WidgetRef ref,
  Reminder reminder,
  bool on,
) async {
  if (on && reminder.type.needsStartDate && reminder.startDate == null) {
    await openReminderEditor(context, reminder: reminder, turnOn: true);
    return;
  }
  await switchReminder(context, ref, reminder, on);
}

class _ReminderRow extends ConsumerWidget {
  const _ReminderRow(this.reminder);

  final Reminder reminder;

  void _open(BuildContext context, WidgetRef ref) {
    if (reminder.type != ReminderType.medicationReminder) {
      openReminderEditor(context, reminder: reminder);
      return;
    }
    // A medicine has one place where its name, days and time are edited.
    openMedicineEditor(
      context,
      entry:
          ref
              .read(medicineEntriesProvider)
              .where((e) => e.reminder?.id == reminder.id)
              .firstOrNull ??
          (medicine: medicineOfReminder(reminder), reminder: reminder),
    );
  }

  Future<void> _pickTime(BuildContext context, WidgetRef ref) async {
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: reminder.hour, minute: reminder.minute),
      helpText: reminder.name,
    );
    if (time == null || !context.mounted) return;
    await performReminderEdit(
      context,
      () => ref
          .read(remindersControllerProvider.notifier)
          .setTime(reminder.id, time.hour, time.minute),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final report = ref.watch(reminderScheduleReportProvider);
    final today = ref.watch(todayProvider);
    final on = reminder.enabled && _canDeliver(report.environment);
    final status = _status(context, report, today, on: on);
    final large = MediaQuery.textScalerOf(context).scale(14) > 14 * 1.3;
    final time = TimeOfDay(
      hour: reminder.hour,
      minute: reminder.minute,
    ).format(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.xs,
        AppSpacing.lg,
        AppSpacing.xs,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Pressable(
                  onTap: () => _open(context, ref),
                  scale: 0.99,
                  semanticLabel: reminder.name,
                  semanticValue: status,
                  semanticHint: 'Edits this reminder',
                  excludeChildSemantics: true,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.sm,
                    ),
                    child: Row(
                      children: [
                        if (!large) ...[
                          AppSymbol(
                            reminderSymbol(reminder.type),
                            size: 44,
                            muted: !on,
                          ),
                          const SizedBox(width: AppSpacing.md),
                        ],
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                reminder.name,
                                style: AppTextStyles.body(
                                  fontSize: 16,
                                  height: 1.3,
                                  letterSpacing: -0.2,
                                  fontWeight: FontWeight.w600,
                                ).copyWith(color: context.inkColor),
                              ),
                              const SizedBox(height: AppSpacing.xxs),
                              Text(
                                status,
                                style: AppTextStyles.body(
                                  fontSize: 13,
                                  height: 1.35,
                                ).copyWith(color: context.mutedColor),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              AppToggle(
                value: on,
                semanticLabel: reminder.name,
                onChanged: (next) =>
                    _toggleReminder(context, ref, reminder, next),
              ),
            ],
          ),
          if (on)
            Padding(
              padding: EdgeInsetsDirectional.only(
                start: large ? 0 : 44 + AppSpacing.md,
                bottom: AppSpacing.xs,
              ),
              child: ItemPill(
                key: ValueKey('time-${reminder.id}'),
                icon: AppIcons.clock,
                tone: reminderTone(reminder.type),
                label: time,
                semanticLabel: '${reminder.name}, time, $time',
                semanticHint: 'Changes the time',
                onTap: () => _pickTime(context, ref),
              ),
            ),
        ],
      ),
    );
  }

  String _status(
    BuildContext context,
    ReminderScheduleReport report,
    DateTime today, {
    required bool on,
  }) {
    if (!reminder.enabled) return 'Off';
    if (!on) return 'Waiting for notifications to be allowed';
    final waiting = report.reasonFor(reminder.id);
    if (waiting != null) return waiting;
    final next = report.next[reminder.id];
    if (next == null) return 'Setting up';
    final time = TimeOfDay.fromDateTime(next).format(context);
    if (reminder.type == ReminderType.waterReminder) {
      return 'Every ${reminder.everyHours ?? 3} hours, next $time';
    }
    final day = switch (calendarDaysBetween(today, next)) {
      0 => 'today',
      1 => 'tomorrow',
      _ => DateFormat('EEE d MMM').format(next),
    };
    // The time itself is on the pill underneath.
    return switch (reminder.type) {
      _ when reminder.everyDays == 7 && reminder.type.isUserNamed =>
        '${DateFormat.EEEE().format(next)}s',
      _ when reminder.weekdays?.isNotEmpty ?? false =>
        '${medicineOfReminder(reminder).daysLabel}, next $day',
      ReminderType.pillReminder ||
      ReminderType.medicationReminder ||
      ReminderType.temperatureReminder ||
      ReminderType.dailyLogReminder ||
      ReminderType.customReminder => 'Every day, next $day',
      _ => 'Next $day',
    };
  }
}

/// Lock-screen wording and quiet hours.
class _Discretion extends ConsumerWidget {
  const _Discretion();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings =
        ref.watch(reminderSettingsProvider).valueOrNull ??
        const ReminderSettings();
    // An iPhone cannot keep one app's notice off the lock screen from here, only
    // in its own settings. A choice restored from Android reads as discreet.
    final privacy =
        !canHideFromLockScreen && settings.privacy == ReminderPrivacy.hidden
        ? ReminderPrivacy.discreet
        : settings.privacy;
    Future<void> save(ReminderSettings next) => performReminderEdit(
      context,
      () => ref.read(reminderSettingsProvider.notifier).save(next),
    );
    Future<void> pick(int minutes, ReminderSettings Function(int) apply) async {
      final time = await showTimePicker(
        context: context,
        initialTime: TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60),
      );
      if (time != null) await save(apply(time.hour * 60 + time.minute));
    }

    String clock(int minutes) =>
        TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60).format(context);

    return SettingsGroup(
      title: 'Privacy and quiet hours',
      children: [
        SettingsChoiceRow<ReminderPrivacy>(
          label: canNotifyWhenClosed ? 'On the lock screen' : 'In your calendar',
          description: canNotifyWhenClosed
              ? privacy.explanation
              : calendarPrivacyNote(privacy),
          segments: {
            for (final p in ReminderPrivacy.values)
              if (canHideFromLockScreen || p != ReminderPrivacy.hidden)
                p: p.label,
          },
          value: privacy,
          onChanged: (p) => save(settings.copyWith(privacy: p)),
        ),
        SettingsSwitchRow(
          icon: AppIcons.moonOff,
          title: 'Quiet hours',
          subtitle:
              'Reminders wait until quiet hours end. Contraception, '
              'medicine and appointments still arrive on time.',
          value: settings.quietHours,
          onChanged: (on) => save(settings.copyWith(quietHours: on)),
        ),
        if (settings.quietHours) ...[
          SettingsNavRow(
            icon: AppIcons.bellPause,
            title: 'From',
            opens: false,
            value: clock(settings.quietFrom),
            hint: 'Change when quiet hours start',
            onTap: () => pick(
              settings.quietFrom,
              (m) => settings.copyWith(quietFrom: m),
            ),
          ),
          SettingsNavRow(
            icon: AppIcons.bellRing,
            title: 'Until',
            opens: false,
            value: clock(settings.quietUntil),
            hint: 'Change when quiet hours end',
            onTap: () => pick(
              settings.quietUntil,
              (m) => settings.copyWith(quietUntil: m),
            ),
          ),
        ],
      ],
    );
  }
}

/// The one way to know a reminder will appear is to send one.
class _Delivery extends ConsumerWidget {
  const _Delivery();

  Future<void> _test(BuildContext context, WidgetRef ref) async {
    String message;
    var kind = ToastKind.warning;
    try {
      final report = await ref
          .read(remindersControllerProvider.notifier)
          .sendTestNotification();
      message = report.handedToSystem
          ? 'Test sent. If you do not see it, check your phone’s settings.'
          : report.failureReason ?? 'The test was not sent. Try again.';
      if (report.handedToSystem) kind = ToastKind.info;
    } catch (_) {
      message = 'The test was not sent. Check your phone’s settings.';
    }
    if (context.mounted) showAppToast(context, message: message, kind: kind);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final env = ref.watch(reminderScheduleReportProvider).environment;
    return SettingsGroup(
      title: 'If a reminder does not arrive',
      children: [
        SettingsNavRow(
          icon: AppIcons.bellRing,
          title: 'Send a test',
          opens: false,
          subtitle: 'Appears straight away if notifications work',
          onTap: () => _test(context, ref),
        ),
        if (env.canOpenSystemSettings)
          SettingsNavRow(
            icon: AppIcons.settings,
            title: 'Phone settings',
            opens: false,
            subtitle: 'Notifications and battery saving for CycleCare',
            onTap: () => openPhoneSettings(context, ref),
          ),
      ],
    );
  }
}
