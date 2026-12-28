import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/today_provider.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../pregnancy/data/json_record_store.dart' show newRecordId;
import '../../pregnancy/presentation/care_widgets.dart';
import '../../reminders/application/reminders_controller.dart';
import '../../reminders/domain/reminder.dart';
import '../../reminders/reminder_editor.dart' show switchReminder;
import '../application/medicine_controller.dart';
import '../../reminders/domain/open_only.dart';

/// Adds a medicine, or edits [entry]: its name, the dose as typed, the days,
/// and a reminder if one is wanted. No dose or interval is ever suggested.
Future<void> openMedicineEditor(
  BuildContext context, {
  MedicineEntry? entry,
  bool remind = false,
}) => showAppSheet<void>(
  context: context,
  title: entry?.medicine.name ?? 'New medicine',
  child: _MedicineEditor(entry: entry, remind: remind),
);

enum _Days { every, some, needed }

class _MedicineEditor extends ConsumerStatefulWidget {
  const _MedicineEditor({this.entry, this.remind = false});

  final MedicineEntry? entry;

  /// A new medicine that starts with its reminder on.
  final bool remind;

  @override
  ConsumerState<_MedicineEditor> createState() => _MedicineEditorState();
}

class _MedicineEditorState extends ConsumerState<_MedicineEditor> {
  late final Medicine? _before = widget.entry?.medicine;
  late final Reminder? _reminder = widget.entry?.reminder;
  late final _name = TextEditingController(text: _before?.name);
  late final _dose = TextEditingController(text: _before?.dose);
  late _Days _kind = switch (_before?.days.length) {
    null || 7 => _Days.every,
    0 => _Days.needed,
    _ => _Days.some,
  };
  late Set<int> _days = switch (_before) {
    final m? when m.days.length < 7 => {...m.days},
    _ => {},
  };
  late bool _remind = _reminder?.enabled ?? widget.remind;
  late TimeOfDay _time = TimeOfDay(
    hour: _reminder?.hour ?? 9,
    minute: _reminder?.minute ?? 0,
  );
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _dose.dispose();
    super.dispose();
  }

  Set<int> get _chosen => switch (_kind) {
    _Days.every => Medicine.everyDay,
    _Days.needed => const {},
    _Days.some => _days,
  };

  Future<void> _pickTime() async {
    final picked = await showTimePicker(context: context, initialTime: _time);
    if (picked != null && mounted) setState(() => _time = picked);
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    final dose = _dose.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Give the medicine a name.');
      return;
    }
    if (_kind == _Days.some && _days.isEmpty) {
      setState(() => _error = 'Choose at least one day.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final remind = _remind && _kind != _Days.needed;
    final reminder = remind || _reminder != null
        ? _reminderFor(name, _chosen)
        : null;
    final medicine = (_before ?? Medicine(id: newRecordId('med'), name: name))
        .copyWith(
          name: name,
          dose: dose.isEmpty ? null : dose,
          days: _chosen,
          reminderId: reminder?.id,
        );
    final ok = await trySave(context, () async {
      final reminders = ref.read(remindersControllerProvider.notifier);
      // The reminder first and switched off: it only turns on once the phone
      // agrees, below.
      if (reminder != null) {
        if (_reminder == null) {
          await reminders.add(reminder.copyWith(enabled: false));
        } else {
          await reminders.updateReminder(
            reminder.copyWith(enabled: remind && _reminder.enabled),
          );
        }
      }
      await ref.read(medicinesProvider.notifier).save(medicine);
    });
    if (!mounted) return;
    if (!ok) {
      setState(() => _saving = false);
      return;
    }
    if (remind && !(_reminder?.enabled ?? false)) {
      await switchReminder(context, ref, reminder!, true);
      if (!mounted) return;
    }
    Navigator.of(context).pop();
  }

  Reminder _reminderFor(String name, Set<int> days) {
    final now = ref.read(clockProvider)();
    final weekly = days.length == 1;
    final base =
        _reminder ??
        Reminder(
          id: 'custom_${now.microsecondsSinceEpoch}',
          type: ReminderType.medicationReminder,
          title: name,
          body: 'It’s time.',
          hour: _time.hour,
          minute: _time.minute,
          createdAt: now,
        );
    // One day a week keeps the shape every version can read.
    final today = ref.read(todayProvider);
    return base.copyWith(
      title: name,
      hour: _time.hour,
      minute: _time.minute,
      everyDays: weekly ? 7 : 1,
      startDate: weekly
          ? DateTime(
              today.year,
              today.month,
              today.day + (days.single - today.weekday) % 7,
            )
          : base.startDate,
      weekdays: days.isEmpty || weekly || days.length == 7
          ? null
          : (days.toList()..sort()),
    );
  }

  Future<void> _remove() async {
    final before = _before!;
    final messenger = Navigator.of(context, rootNavigator: true).context;
    final medicines = ref.read(medicinesProvider.notifier);
    final reminders = ref.read(remindersControllerProvider.notifier);
    final stored = (ref.read(medicinesProvider).valueOrNull ?? const []).any(
      (m) => m.id == before.id,
    );
    final ok = await trySave(context, () async {
      if (_reminder != null) await reminders.remove(_reminder.id);
      if (stored) await medicines.remove(before.id);
    });
    if (!ok || !mounted) return;
    Navigator.of(context).pop();
    if (!messenger.mounted) return;
    showUndoToast(
      messenger,
      message: '${before.name} removed. Its record stays.',
      onUndo: () async {
        if (_reminder != null) await reminders.add(_reminder);
        if (stored) await medicines.save(before);
      },
    );
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextField(
        key: const ValueKey('medicine-name'),
        controller: _name,
        autofocus: _before == null,
        maxLength: Medicine.nameMaxLength,
        textCapitalization: TextCapitalization.sentences,
        textInputAction: TextInputAction.next,
        decoration: const InputDecoration(labelText: 'Name', counterText: ''),
      ),
      const SizedBox(height: AppSpacing.md),
      TextField(
        key: const ValueKey('medicine-dose'),
        controller: _dose,
        maxLength: Medicine.doseMaxLength,
        textInputAction: TextInputAction.done,
        decoration: const InputDecoration(
          labelText: 'Dose (optional)',
          hintText: 'As written on the label',
          counterText: '',
        ),
      ),
      const SizedBox(height: AppSpacing.lg),
      SegmentedTabs<_Days>(
        semanticLabel: 'Days',
        segments: const [
          SegmentOption(value: _Days.every, label: 'Every day'),
          SegmentOption(value: _Days.some, label: 'Some days'),
          SegmentOption(value: _Days.needed, label: 'When needed'),
        ],
        value: _kind,
        onChanged: (kind) => setState(() => _kind = kind),
      ),
      if (_kind == _Days.some) ...[
        const SizedBox(height: AppSpacing.md),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          children: [
            for (final (i, day) in const [
              'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun', //
            ].indexed)
              ItemPill(
                label: day,
                tone: AppTone.sage,
                selected: _days.contains(i + 1),
                onTap: () => setState(
                  () => _days = _days.contains(i + 1)
                      ? ({..._days}..remove(i + 1))
                      : {..._days, i + 1},
                ),
              ),
          ],
        ),
      ],
      if (_kind != _Days.needed) ...[
        const SizedBox(height: AppSpacing.sm),
        SwitchRow(
          title: 'Remind me',
          description: reminderWords(
            'The name stays off your lock screen unless you choose full '
            'text.',
          ),
          value: _remind,
          showDivider: false,
          onChanged: (on) => setState(() => _remind = on),
        ),
        if (_remind)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: ItemPill(
              key: const ValueKey('medicine-time'),
              icon: AppIcons.clock,
              tone: AppTone.sage,
              label: _time.format(context),
              semanticHint: 'Changes the time',
              onTap: _pickTime,
            ),
          ),
      ],
      if (_error != null)
        Padding(
          padding: const EdgeInsets.only(top: AppSpacing.md),
          child: Semantics(
            liveRegion: true,
            child: Text(
              _error!,
              style: careBody(
                context,
                size: 13,
              ).copyWith(color: Theme.of(context).colorScheme.error),
            ),
          ),
        ),
      const SizedBox(height: AppSpacing.xl),
      PrimaryButton(
        label: _before == null ? 'Add medicine' : 'Save',
        loading: _saving,
        onPressed: _saving ? null : _save,
      ),
      if (_before != null) ...[
        const SizedBox(height: AppSpacing.sm),
        GlassButton(
          label: 'Remove medicine',
          kind: GlassButtonKind.tonal,
          expand: true,
          onPressed: _saving ? null : _remove,
        ),
      ],
    ],
  );
}
