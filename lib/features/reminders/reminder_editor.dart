import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/providers/today_provider.dart';
import '../../core/services/notification_service.dart';
import '../../core/theme/cyclecare_theme.dart';
import '../../core/utils/calendar_day.dart';
import '../../widgets/widgets.dart';
import '../birth_control/application/birth_control_controller.dart';
import 'application/reminders_controller.dart';

/// One glyph per kind, shared with the rest of the app's registry.
IconData reminderIcon(ReminderType type) => switch (type) {
  ReminderType.periodReminder => AppIcons.period,
  ReminderType.latePeriodReminder => AppIcons.calendarEvent,
  ReminderType.periodEndReminder => AppIcons.calendarAvailable,
  ReminderType.pmsReminder => AppIcons.pms,
  ReminderType.fertileWindowReminder => AppIcons.fertile,
  ReminderType.ovulationReminder => AppIcons.ovulation,
  ReminderType.ovulationTestReminder => AppIcons.science,
  ReminderType.temperatureReminder => AppIcons.temperature,
  ReminderType.pillReminder => AppIcons.pill,
  ReminderType.patchReminder => AppIcons.patch,
  ReminderType.ringReminder => AppIcons.ring,
  ReminderType.injectionReminder => AppIcons.injection,
  ReminderType.medicationReminder => AppIcons.medicine,
  ReminderType.waterReminder => AppIcons.water,
  ReminderType.dailyLogReminder => AppIcons.notes,
  ReminderType.breastCheckReminder => AppIcons.breast,
  ReminderType.customReminder => AppIcons.reminders,
};

/// The colour of each kind, the same as its records have elsewhere.
AppTone reminderTone(ReminderType type) => switch (type) {
  ReminderType.periodReminder ||
  ReminderType.latePeriodReminder ||
  ReminderType.periodEndReminder => AppTone.rose,
  ReminderType.pmsReminder => AppTone.violet,
  ReminderType.fertileWindowReminder ||
  ReminderType.ovulationReminder ||
  ReminderType.ovulationTestReminder => AppTone.teal,
  ReminderType.temperatureReminder => AppTone.peach,
  ReminderType.waterReminder => AppTone.blue,
  ReminderType.pillReminder ||
  ReminderType.patchReminder ||
  ReminderType.ringReminder ||
  ReminderType.injectionReminder ||
  ReminderType.medicationReminder => AppTone.sage,
  ReminderType.dailyLogReminder => AppTone.honey,
  ReminderType.breastCheckReminder => AppTone.magenta,
  ReminderType.customReminder => AppTone.neutral,
};

/// Runs an edit and says so if it could not be saved.
Future<bool> performReminderEdit(
  BuildContext context,
  Future<void> Function() edit,
) async {
  try {
    await edit();
    return true;
  } catch (_) {
    if (context.mounted) {
      showAppToast(
        context,
        message: 'Could not save that. Try again.',
        kind: ToastKind.warning,
      );
    }
    return false;
  }
}

Future<void> openPhoneSettings(BuildContext context, WidgetRef ref) async {
  final opened = await ref
      .read(remindersControllerProvider.notifier)
      .openSystemSettings();
  if (!opened && context.mounted) {
    showAppToast(
      context,
      message:
          'Open your phone’s settings, then CycleCare, then notifications.',
      kind: ToastKind.info,
    );
  }
}

/// Flips [reminder], asking for notification access when it is needed. When
/// the phone still refuses, the reminder stays off and the way out is offered.
Future<bool> switchReminder(
  BuildContext context,
  WidgetRef ref,
  Reminder reminder,
  bool on,
) async {
  final controller = ref.read(remindersControllerProvider.notifier);
  ReminderSwitch? result;
  await performReminderEdit(context, () async {
    result = await controller.setEnabled(reminder.id, on);
  });
  if (result != ReminderSwitch.blocked) return result != null;
  if (!context.mounted) return false;
  final open = await confirmAction(
    context,
    title: 'Notifications are blocked',
    message:
        '${reminder.name} stays off until your phone allows CycleCare to '
        'notify you.',
    confirmLabel: 'Open phone settings',
    cancelLabel: 'Not now',
    destructive: false,
  );
  if (open && context.mounted) await openPhoneSettings(context, ref);
  return false;
}

/// Edits [reminder], or creates one in the person's own words when it is null.
/// Medicines have their own sheet, `openMedicineEditor`.
Future<void> openReminderEditor(
  BuildContext context, {
  Reminder? reminder,
  bool turnOn = false,
}) => showAppSheet<void>(
  context: context,
  title: reminder?.name ?? 'New reminder',
  child: _ReminderEditor(reminder: reminder, turnOn: turnOn),
);

class _ReminderEditor extends ConsumerStatefulWidget {
  const _ReminderEditor({this.reminder, this.turnOn = false});

  final Reminder? reminder;

  /// Opened by its switch, because a date is needed first.
  final bool turnOn;

  @override
  ConsumerState<_ReminderEditor> createState() => _ReminderEditorState();
}

class _ReminderEditorState extends ConsumerState<_ReminderEditor> {
  late Reminder _draft;
  late final TextEditingController _title;
  late final TextEditingController _body;
  bool _saving = false;
  String? _error;

  bool get _isNew => widget.reminder == null;

  @override
  void initState() {
    super.initState();
    _draft =
        widget.reminder ??
        const Reminder(
          id: '',
          type: ReminderType.customReminder,
          title: '',
          body: '',
          hour: 9,
          minute: 0,
        );
    _title = TextEditingController(text: _draft.title);
    _body = TextEditingController(text: _draft.body);
  }

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  void _set(Reminder next) => setState(() {
    _draft = next;
    _error = null;
  });

  Future<void> _save() async {
    final now = ref.read(clockProvider)();
    final named = _draft.type.isUserNamed || _draft.textEdited;
    final title = named ? _title.text.trim() : _draft.title;
    if (title.isEmpty) {
      setState(() => _error = 'Give the reminder a name.');
      return;
    }
    if (_draft.type.needsStartDate && _draft.startDate == null) {
      setState(() => _error = 'Choose a date first.');
      return;
    }
    final body = named && _body.text.trim().isNotEmpty
        ? _body.text.trim()
        : named
        ? 'It’s time.'
        : _draft.body;
    var next = _draft.copyWith(title: title, body: body);
    if (_isNew) {
      next = next.copyWith(
        id: 'custom_${now.microsecondsSinceEpoch}',
        createdAt: now,
      );
    }
    if (next.problem case final problem?) {
      setState(() => _error = problem);
      return;
    }

    setState(() => _saving = true);
    final controller = ref.read(remindersControllerProvider.notifier);
    final saved = await performReminderEdit(context, () async {
      if (_isNew) {
        // Saved switched off first: it only turns on once the phone agrees.
        await controller.add(next.copyWith(enabled: false));
      } else {
        await controller.updateReminder(next);
      }
    });
    if (!mounted) return;
    if (saved && (_isNew || widget.turnOn)) {
      await switchReminder(context, ref, next, true);
      if (!mounted) return;
    }
    if (saved) {
      Navigator.of(context).pop();
    } else {
      setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final confirmed = await confirmAction(
      context,
      title: 'Delete this reminder?',
      message: '${_draft.name} will stop.',
    );
    if (!confirmed || !mounted) return;
    final removed = await performReminderEdit(
      context,
      () => ref.read(remindersControllerProvider.notifier).remove(_draft.id),
    );
    if (removed && mounted) Navigator.of(context).pop();
  }

  Future<void> _pickTime() async {
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _draft.hour, minute: _draft.minute),
    );
    if (time != null && mounted) {
      _set(_draft.copyWith(hour: time.hour, minute: time.minute));
    }
  }

  Future<void> _pickDate() async {
    final today = ref.read(todayProvider);
    final date = await showDatePicker(
      context: context,
      initialDate: _draft.startDate ?? today,
      firstDate: addCalendarDays(today, -366),
      lastDate: addCalendarDays(today, 60),
    );
    if (date != null && mounted) {
      _set(_draft.copyWith(startDate: calendarDay(date)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final type = _draft.type;
    final pack = ref.watch(pillPackProvider);
    final doneDays = ref.watch(reminderHistoryProvider).valueOrNull?[_draft.id];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (type.isUserNamed) ..._words(),
        _FieldTile(
          icon: AppIcons.clock,
          label: type == ReminderType.waterReminder ? 'First one' : 'Time',
          value: TimeOfDay(
            hour: _draft.hour,
            minute: _draft.minute,
          ).format(context),
          onTap: _pickTime,
        ),
        if (type.isUserNamed) ...[
          const SizedBox(height: AppSpacing.lg),
          SegmentedSelector<bool>(
            segments: const {false: 'Every day', true: 'Once a week'},
            value: _draft.everyDays == 7,
            onChanged: (weekly) => _set(
              _draft.copyWith(
                everyDays: weekly ? 7 : 1,
                startDate: _draft.startDate ?? ref.read(todayProvider),
              ),
            ),
          ),
          if (_draft.everyDays == 7) ...[
            const SizedBox(height: AppSpacing.md),
            _dateTile('Starting', 'EEEE d MMM'),
          ],
        ],
        if (type == ReminderType.waterReminder) ...[
          const _Label('How often'),
          _chips(
            {
              for (final h in const [2, 3, 4]) h: 'Every $h hours',
            },
            _draft.everyHours ?? 3,
            (h) => _draft.copyWith(everyHours: h),
          ),
          const _Label('Last one by'),
          _chips(
            {
              for (final h in const [18, 20, 21, 22])
                h: TimeOfDay(hour: h, minute: 0).format(context),
            },
            _draft.untilHour ?? 21,
            (h) => _draft.copyWith(untilHour: h),
          ),
        ],
        if (type.needsStartDate) ...[
          const SizedBox(height: AppSpacing.md),
          _dateTile(switch (type) {
            ReminderType.patchReminder => 'First patch of this set',
            ReminderType.ringReminder => 'Ring went in',
            _ => 'Last injection',
          }, 'EEE d MMM yyyy'),
          const SizedBox(height: AppSpacing.sm),
          Text(switch (type) {
            ReminderType.patchReminder =>
              'A new patch each week for three weeks, then a patch-free week. '
                  'If yours is used differently, follow its leaflet.',
            ReminderType.ringReminder =>
              'In for 21 days, out for 7. If yours is used differently, '
                  'follow its leaflet.',
            _ => 'Check the interval with whoever gives it.',
          }, style: _caption(context)),
        ],
        if (type == ReminderType.breastCheckReminder) ...[
          const SizedBox(height: AppSpacing.md),
          _dateTile('Day of the month', 'd', fallback: '1'),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'If you have periods, a few days after one ends is often easiest.',
            style: _caption(context),
          ),
        ],
        if (type == ReminderType.injectionReminder) ...[
          const _Label('Every'),
          _chips(
            const {56: '8 weeks', 84: '12 weeks', 91: '13 weeks'},
            _draft.everyDays ?? 91,
            (d) => _draft.copyWith(everyDays: d),
          ),
        ],
        if (type.hasNotice) ...[
          const _Label('How much notice'),
          _chips(
            {
              for (final d in const [0, 1, 2, 3, 5, 7])
                d: switch (d) {
                  0 => 'On the day',
                  1 => '1 day before',
                  _ => '$d days before',
                },
            },
            _draft.daysBefore ?? 0,
            (d) => _draft.copyWith(daysBefore: d),
          ),
        ],
        if (type == ReminderType.pillReminder && pack.isConfigured)
          SwitchRow(
            title: 'Skip break days',
            description:
                'Stays quiet on the break days of your '
                '${pack.layout.label} pack. Leave off if you take placebo '
                'pills.',
            value: _draft.skipBreakDays,
            onChanged: (on) => _set(_draft.copyWith(skipBreakDays: on)),
          ),
        if (!type.isUserNamed) ...[
          SwitchRow(
            title: 'Use my own words',
            description:
                'Shown exactly as you write them, also on the lock '
                'screen.',
            value: _draft.textEdited,
            showDivider: false,
            onChanged: (on) => _set(_draft.copyWith(textEdited: on)),
          ),
          if (_draft.textEdited) ..._words(),
        ],
        if (doneDays != null && doneDays.isNotEmpty) ...[
          const _Label('Marked done'),
          Text(
            [
              for (final day in doneDays.take(5))
                DateFormat('EEE d MMM').format(day),
            ].join(', '),
            style: _caption(context),
          ),
        ],
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.md),
            child: Semantics(
              liveRegion: true,
              child: Text(
                _error!,
                style: _caption(
                  context,
                ).copyWith(color: Theme.of(context).colorScheme.error),
              ),
            ),
          ),
        const SizedBox(height: AppSpacing.xl),
        PrimaryButton(
          label: _isNew
              ? 'Add reminder'
              : widget.turnOn
              ? 'Turn on'
              : 'Save',
          loading: _saving,
          onPressed: _save,
        ),
        if (!_isNew && type.isUserNamed) ...[
          const SizedBox(height: AppSpacing.sm),
          PrimaryButton(
            label: 'Delete reminder',
            outlined: true,
            destructive: true,
            onPressed: _saving ? null : _delete,
          ),
        ],
      ],
    );
  }

  List<Widget> _words() => [
    TextField(
      controller: _title,
      maxLength: 60,
      textCapitalization: TextCapitalization.sentences,
      decoration: const InputDecoration(labelText: 'Title', counterText: ''),
    ),
    const SizedBox(height: AppSpacing.md),
    TextField(
      controller: _body,
      maxLength: 120,
      minLines: 1,
      maxLines: 3,
      textCapitalization: TextCapitalization.sentences,
      decoration: const InputDecoration(
        labelText: 'Message (optional)',
        counterText: '',
      ),
    ),
    const SizedBox(height: AppSpacing.lg),
  ];

  Widget _dateTile(String label, String format, {String fallback = 'Choose'}) =>
      _FieldTile(
        icon: AppIcons.calendar,
        label: label,
        value: _draft.startDate == null
            ? fallback
            : DateFormat(format).format(_draft.startDate!),
        onTap: _pickDate,
      );

  Widget _chips(
    Map<int, String> options,
    int selected,
    Reminder Function(int) apply,
  ) => Wrap(
    spacing: AppSpacing.sm,
    runSpacing: AppSpacing.sm,
    children: [
      for (final entry in options.entries)
        SelectableChip(
          label: entry.value,
          selected: entry.key == selected,
          onSelected: (_) => _set(apply(entry.key)),
        ),
    ],
  );
}

TextStyle _caption(BuildContext context) => AppTextStyles.body(
  fontSize: 13,
  height: 1.45,
).copyWith(color: context.mutedColor);

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.lg, bottom: AppSpacing.sm),
    child: Text(
      text,
      style: AppTextStyles.body(
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ).copyWith(color: context.inkColor),
    ),
  );
}

/// A labelled value that opens a picker.
class _FieldTile extends StatelessWidget {
  const _FieldTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AppCard(
    emphasis: CardEmphasis.outlined,
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
    child: ListRow(
      icon: icon,
      title: label,
      value: value,
      showDivider: false,
      iconTileSize: 36,
      semanticLabel: label,
      onTap: onTap,
    ),
  );
}
