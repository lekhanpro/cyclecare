import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../application/calendar_controller.dart';
import '../application/reminders_controller.dart';
import '../domain/reminder.dart';

/// What the privacy setting means for a calendar instead of a lock screen.
String calendarPrivacyNote(ReminderPrivacy privacy) =>
    privacy == ReminderPrivacy.full
    ? 'Anyone who can see your calendar or your lock screen can read your '
          'reminders.'
    : 'Your calendar says only “Reminder”. Reminders you word yourself appear '
          'as you wrote them.';

/// Says plainly what the web version cannot do, and offers what works.
class CalendarCard extends ConsumerWidget {
  const CalendarCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final calendar = ref.watch(calendarControllerProvider).valueOrNull;
    final entries = calendar?.entries ?? const [];
    final made = calendar?.last.madeAt;
    final outdated = calendar?.outdated ?? false;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const AppSymbol('reminders', size: 52),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      outdated
                          ? 'Your calendar has older times'
                          : 'Let your calendar ring',
                      style: AppTextStyles.heading(
                        fontSize: 19,
                      ).copyWith(color: context.inkColor),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      outdated
                          ? 'Something changed since '
                                '${DateFormat('d MMMM').format(made!)}. Put '
                                'them in again. That updates what is there.'
                          : 'This version reminds you only while CycleCare is '
                                'open. Your calendar can ring at any time.',
                      style: AppTextStyles.body(
                        fontSize: 15,
                      ).copyWith(color: context.mutedColor),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          if (entries.isEmpty && made == null)
            Text(
              'Turn on a reminder first.',
              style: AppTextStyles.body(
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ).copyWith(color: context.inkColor),
            )
          else ...[
            // On its own for screen readers, or the whole card is the button.
            Semantics(
              container: true,
              child: PrimaryButton(
                label: 'Put my reminders in Calendar',
                icon: AppIcons.calendar,
                onPressed: () => _open(context),
              ),
            ),
            if (made != null && !outdated)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.sm),
                child: Text(
                  'In your calendar since ${DateFormat('d MMMM').format(made)}.',
                  style: AppTextStyles.footnote.copyWith(
                    color: context.mutedColor,
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  static Future<void> _open(BuildContext context) => showAppSheet<void>(
    context: context,
    title: 'Put my reminders in Calendar',
    child: const _CalendarSheet(),
  );
}

class _CalendarSheet extends ConsumerStatefulWidget {
  const _CalendarSheet();

  @override
  ConsumerState<_CalendarSheet> createState() => _CalendarSheetState();
}

class _CalendarSheetState extends ConsumerState<_CalendarSheet> {
  bool _busy = false;

  Future<void> _put() async {
    setState(() => _busy = true);
    var handed = false;
    var failed = false;
    try {
      handed = await ref.read(calendarControllerProvider.notifier).put();
    } catch (_) {
      failed = true;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (failed) {
      showAppToast(
        context,
        message: 'Could not make the file. Try again.',
        kind: ToastKind.warning,
      );
    } else if (handed) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final calendar = ref.watch(calendarControllerProvider).valueOrNull;
    final full =
        ref.watch(reminderSettingsProvider).valueOrNull?.privacy ==
        ReminderPrivacy.full;
    final count = calendar?.entries.length ?? 0;
    final again = calendar?.made ?? false;
    Widget line(IconData icon, String text) => Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 20, color: context.inkColor),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              text,
              style: AppTextStyles.body(
                fontSize: 16,
              ).copyWith(color: context.inkColor),
            ),
          ),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        line(
          AppIcons.calendar,
          again
              ? 'Your calendar gets the new times. What is there is updated, '
                    'and what you switched off is taken out.'
              : count == 1
              ? 'One entry with an alarm, made on this phone.'
              : '$count entries with an alarm, made on this phone.',
        ),
        line(
          full ? AppIcons.eye : AppIcons.eyeOff,
          full
              ? 'They show your reminders in full. Anyone who sees your '
                    'calendar can read them.'
              : 'They say only “Reminder”, not what it is about.',
        ),
        line(
          AppIcons.share,
          'Your calendar may copy them to iCloud or Google. To avoid that, '
              'choose a calendar that stays on your phone.',
        ),
        line(
          AppIcons.info,
          'When your dates change, put them in again. CycleCare tells you '
              'on the Reminders page.',
        ),
        const SizedBox(height: AppSpacing.sm),
        PrimaryButton(
          label: 'Open in Calendar',
          onPressed: _busy || calendar == null ? null : _put,
        ),
      ],
    );
  }
}
