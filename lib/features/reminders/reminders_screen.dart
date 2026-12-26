import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/providers/today_provider.dart';
import '../../core/services/notification_access.dart';
import '../../core/services/notification_service.dart';
import '../../core/theme/cyclecare_theme.dart';
import '../../core/utils/calendar_day.dart';
import '../../widgets/widgets.dart';
import '../birth_control/application/birth_control_controller.dart';
import '../birth_control/domain/birth_control_method.dart';
import '../settings/presentation/settings_rows.dart';
import '../tracking/application/life_stage_provider.dart';
import 'application/reminders_controller.dart';
import 'reminder_editor.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Reminders
//
// One screen owns every notification the app can send. Each row says what the
// phone will actually do next: a date, a daily time, or why it is waiting. A
// switch never shows "on" while the phone would throw the reminder away.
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
    final cycle = reminders.where((r) => r.type.isCycle).toList();
    final doses = reminders
        .where((r) => r.type.isDose && _fitsMethod(r, method))
        .toList();
    final care = reminders
        .where((r) => !r.type.isCycle && !r.type.isDose)
        .toList();

    return [
      const _Notices(),
      _Group(title: 'Your cycle', reminders: cycle),
      const SectionGap(),
      _Group(title: 'Contraception and medicine', reminders: doses),
      const SectionGap(),
      _Group(title: 'Daily care', reminders: care),
      const SectionGap(),
      PrimaryButton(
        label: 'Add a reminder',
        icon: AppIcons.bellAdd,
        outlined: true,
        onPressed: () => openReminderEditor(context),
      ),
      const SectionGap(),
      const _Discretion(),
      const SectionGap(),
      const _Delivery(),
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

class _Group extends StatelessWidget {
  const _Group({required this.title, required this.reminders});

  final String title;
  final List<Reminder> reminders;

  @override
  Widget build(BuildContext context) => GlassGroup(
    title: title,
    padding: EdgeInsets.zero,
    children: [for (final r in reminders) _ReminderRow(r)],
  );
}

class _ReminderRow extends ConsumerWidget {
  const _ReminderRow(this.reminder);

  final Reminder reminder;

  Future<void> _toggle(BuildContext context, WidgetRef ref, bool on) async {
    if (on && reminder.type.needsStartDate && reminder.startDate == null) {
      await openReminderEditor(context, reminder: reminder, turnOn: true);
      return;
    }
    await switchReminder(context, ref, reminder, on);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final report = ref.watch(reminderScheduleReportProvider);
    final today = ref.watch(todayProvider);
    final on = reminder.enabled && _canDeliver(report.environment);
    final status = _status(context, report, today, on: on);
    final large = MediaQuery.textScalerOf(context).scale(14) > 14 * 1.3;
    final tone = on ? context.accent.onSurface : context.subtleColor;

    return Padding(
      padding: const EdgeInsets.only(right: AppSpacing.lg),
      child: Row(
        children: [
          Expanded(
            child: Pressable(
              onTap: () => openReminderEditor(context, reminder: reminder),
              scale: 0.99,
              semanticLabel: reminder.name,
              semanticValue: status,
              semanticHint: 'Change time and text',
              excludeChildSemantics: true,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.md,
                ),
                child: Row(
                  children: [
                    if (!large) ...[
                      Container(
                        width: settingsLeadingTile,
                        height: settingsLeadingTile,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: on
                              ? context.accent.surface
                              : context.lineColor.withValues(alpha: 0.4),
                          borderRadius: BorderRadius.circular(AppRadii.compact),
                        ),
                        child: Icon(
                          reminderIcon(reminder.type),
                          size: AppSpacing.xl,
                          color: tone,
                        ),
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
                              fontSize: 15,
                              height: 1.3,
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
          AppToggle(
            value: on,
            semanticLabel: reminder.name,
            onChanged: (next) => _toggle(context, ref, next),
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
      return 'Every ${reminder.everyHours ?? 3} hours, next at $time';
    }
    final day = switch (calendarDaysBetween(today, next)) {
      0 => 'today',
      1 => 'tomorrow',
      _ => DateFormat('EEE d MMM').format(next),
    };
    return switch (reminder.type) {
      _ when reminder.everyDays == 7 && reminder.type.isUserNamed =>
        '${DateFormat.EEEE().format(next)}s at $time',
      ReminderType.pillReminder ||
      ReminderType.medicationReminder ||
      ReminderType.temperatureReminder ||
      ReminderType.dailyLogReminder ||
      ReminderType.customReminder => 'Daily, next $day at $time',
      _ => 'Next $day at $time',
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
          label: 'On the lock screen',
          description: settings.privacy.explanation,
          segments: {for (final p in ReminderPrivacy.values) p: p.label},
          value: settings.privacy,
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
