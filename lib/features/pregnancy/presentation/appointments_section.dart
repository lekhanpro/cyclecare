import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/platform/platform_parts.dart';
import '../../../core/providers/today_provider.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/calendar_day.dart';
import '../../../widgets/widgets.dart';
import '../application/appointments_controller.dart';
import '../domain/pregnancy_lists.dart';
import '../../reminders/domain/open_only.dart';
import 'care_widgets.dart';

/// Visits with their questions. Shows only those from [from] on, so an
/// earlier pregnancy never appears inside a new one.
class AppointmentsSection extends ConsumerStatefulWidget {
  const AppointmentsSection({super.key, this.from, this.week});

  final DateTime? from;

  /// Completed weeks, for suggested questions. Null outside a pregnancy.
  final int? week;

  @override
  ConsumerState<AppointmentsSection> createState() =>
      _AppointmentsSectionState();
}

class _AppointmentsSectionState extends ConsumerState<AppointmentsSection> {
  /// Past visits shown here. The rest have their own page.
  static const _pastShown = 5;

  bool _past = false;

  @override
  Widget build(BuildContext context) {
    final from = widget.from;
    bool inRange(Appointment a) => from == null || !a.dateTime.isBefore(from);
    final past = ref.watch(pastAppointmentsProvider).where(inRange).toList();
    final shown = _past
        ? past.take(_pastShown).toList()
        : ref.watch(upcomingAppointmentsProvider).where(inRange).toList();
    final more = _past && past.length > shown.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeader(title: 'Visits'),
        SegmentedTabs<bool>(
          semanticLabel: 'Visits',
          segments: const [
            SegmentOption(value: false, label: 'Upcoming'),
            SegmentOption(value: true, label: 'Past'),
          ],
          value: _past,
          onChanged: (past) => setState(() => _past = past),
        ),
        const SizedBox(height: AppSpacing.md),
        if (shown.isEmpty)
          CareCard(
            symbol: 'appointment',
            title: _past ? 'No visits yet' : 'Nothing booked',
            lines: [
              if (_past)
                'A visit moves here once its time has passed.'
              else
                'Keep your questions with the visit they are for.',
            ],
          )
        else
          GlassGroup(
            dividerInset: 72,
            padding: EdgeInsets.zero,
            children: [
              for (final a in shown) AppointmentRow(a, week: widget.week),
              if (more)
                ListRow(
                  title: 'All ${past.length} past visits',
                  showDivider: false,
                  showChevron: true,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => PastAppointmentsScreen(from: from),
                    ),
                  ),
                ),
            ],
          ),
        const SizedBox(height: AppSpacing.md),
        GlassButton(
          label: 'Add appointment',
          icon: AppIcons.plus,
          kind: GlassButtonKind.tonal,
          expand: true,
          onPressed: () => _editAppointment(context, week: widget.week),
        ),
      ],
    );
  }
}

/// Every past visit, newest first. Rows are built as they scroll in.
class PastAppointmentsScreen extends ConsumerWidget {
  const PastAppointmentsScreen({super.key, this.from});

  final DateTime? from;

  @override
  Widget build(BuildContext context, WidgetRef ref) => GlassPageScaffold(
    title: 'Past visits',
    children: [
      for (final a in ref.watch(pastAppointmentsProvider))
        if (from == null || !a.dateTime.isBefore(from!)) AppointmentRow(a),
    ],
  );
}

class AppointmentRow extends ConsumerWidget {
  AppointmentRow(this.appointment, {this.week})
    : super(key: ValueKey(appointment.id));

  final Appointment appointment;
  final int? week;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = appointment;
    return ListRow(
      leading: const AppSymbol('appointment', size: 44),
      title: a.title,
      subtitle: [
        '${DateFormat.MMMEd().add_jm().format(a.dateTime)} '
            '(${relativeDay(a.dateTime, ref.watch(todayProvider))})',
        if (a.doctor != null || a.location != null)
          [a.doctor, a.location].whereType<String>().join(', '),
        if (a.questions.isNotEmpty)
          '${a.questions.length} '
              '${a.questions.length == 1 ? 'question' : 'questions'} to ask',
      ].join('\n'),
      showDivider: false,
      showChevron: true,
      onTap: () => _editAppointment(context, existing: a, week: week),
    );
  }
}

Future<void> _editAppointment(
  BuildContext context, {
  Appointment? existing,
  int? week,
}) => showAppSheet<void>(
  context: context,
  title: existing == null ? 'New appointment' : 'Appointment',
  child: _AppointmentSheet(existing: existing, week: week),
);

String relativeDay(DateTime date, DateTime today) {
  final days = calendarDaysBetween(today, date);
  return switch (days) {
    0 => 'today',
    1 => 'tomorrow',
    -1 => 'yesterday',
    < 0 => '${-days} days ago',
    _ => 'in $days days',
  };
}

class _AppointmentSheet extends ConsumerStatefulWidget {
  const _AppointmentSheet({this.existing, this.week});

  final Appointment? existing;
  final int? week;

  @override
  ConsumerState<_AppointmentSheet> createState() => _AppointmentSheetState();
}

class _AppointmentSheetState extends ConsumerState<_AppointmentSheet> {
  late final _title = TextEditingController(text: widget.existing?.title);
  late final _doctor = TextEditingController(text: widget.existing?.doctor);
  late final _location = TextEditingController(text: widget.existing?.location);
  late final _notes = TextEditingController(text: widget.existing?.notes);
  final _question = TextEditingController();
  late DateTime _when;
  late List<String> _questions;
  int? _reminder;
  bool _saving = false;

  static const _presets = [
    'Midwife visit',
    'Doctor visit',
    'Ultrasound scan',
    'Blood test',
    'Glucose test',
    'Birth class',
  ];

  static const Map<int?, String> _reminders = {
    null: 'None',
    120: '2 hours',
    1440: '1 day',
    2880: '2 days',
  };

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    final target = addCalendarDays(ref.read(todayProvider), 7);
    _when =
        existing?.dateTime ??
        DateTime(target.year, target.month, target.day, 10);
    _questions = [...?existing?.questions];
    _reminder = existing == null ? 1440 : existing.reminderMinutes;
  }

  @override
  void dispose() {
    for (final c in [_title, _doctor, _location, _notes, _question]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDate() async {
    final today = ref.read(todayProvider);
    final first = addCalendarDays(today, -400);
    final last = addCalendarDays(today, 400);
    final day = calendarDay(_when);
    final picked = await showDatePicker(
      context: context,
      initialDate: day.isBefore(first)
          ? first
          : day.isAfter(last)
          ? last
          : day,
      firstDate: first,
      lastDate: last,
      helpText: 'Appointment date',
    );
    if (picked == null || !mounted) return;
    setState(
      () => _when = DateTime(
        picked.year,
        picked.month,
        picked.day,
        _when.hour,
        _when.minute,
      ),
    );
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_when),
      helpText: 'Appointment time',
    );
    if (picked == null || !mounted) return;
    setState(
      () => _when = DateTime(
        _when.year,
        _when.month,
        _when.day,
        picked.hour,
        picked.minute,
      ),
    );
  }

  void _addQuestion(String text) {
    final question = text.trim();
    if (question.isEmpty || _questions.contains(question)) return;
    setState(() {
      _questions = [..._questions, question];
      _question.clear();
    });
  }

  Future<void> _save() async {
    // A question typed but not added is still meant to be kept.
    _addQuestion(_question.text);
    setState(() => _saving = true);
    String? optional(TextEditingController c) =>
        c.text.trim().isEmpty ? null : c.text.trim();
    final draft = Appointment(
      id: widget.existing?.id ?? AppointmentsNotifier.newId(),
      title: _title.text.trim(),
      doctor: optional(_doctor),
      dateTime: _when,
      location: optional(_location),
      notes: _notes.text.trim(),
      questions: _questions,
      reminderMinutes: _reminder,
    );
    final notifier = ref.read(appointmentsProvider.notifier);
    try {
      final reminded = widget.existing == null
          ? await notifier.add(draft)
          : await notifier.update(draft);
      if (!mounted) return;
      final future = draft.dateTime.isAfter(ref.read(clockProvider)());
      showAppToast(
        context,
        message: reminded || !future
            ? 'Appointment saved'
            : 'Saved, without a reminder. Check notifications are allowed.',
        kind: reminded || !future ? ToastKind.success : ToastKind.warning,
      );
      Navigator.of(context).pop();
    } on StateError catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      showAppToast(context, message: error.message, kind: ToastKind.error);
    }
  }

  Future<void> _delete() async {
    final existing = widget.existing!;
    final confirmed = await confirmAction(
      context,
      title: 'Delete appointment?',
      message: '${existing.title} and its questions will be removed.',
    );
    if (!confirmed || !mounted) return;
    final ok = await trySave(
      context,
      () => ref.read(appointmentsProvider.notifier).remove(existing.id),
    );
    if (ok && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final week = widget.week;
    final suggestions = [
      if (week != null)
        for (final q in questionsForWeek(week))
          if (!_questions.contains(q)) q,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _title,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'What is it?'),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final preset in _presets)
              SelectableChip(
                label: preset,
                selected: _title.text.trim() == preset,
                onSelected: (_) => setState(() => _title.text = preset),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            OutlinedButton.icon(
              onPressed: _pickDate,
              icon: const Icon(AppIcons.calendar, size: 18),
              label: Text(DateFormat.yMMMEd().format(_when)),
            ),
            OutlinedButton.icon(
              onPressed: _pickTime,
              icon: const Icon(AppIcons.clock, size: 18),
              label: Text(DateFormat.jm().format(_when)),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        Text('Remind me before', style: careTitle(context, size: 15)),
        const SizedBox(height: AppSpacing.sm),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final entry in _reminders.entries)
              SelectableChip(
                label: entry.value,
                selected: _reminder == entry.key,
                onSelected: (_) => setState(() => _reminder = entry.key),
              ),
          ],
        ),
        if (!canNotifyWhenClosed) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(reminderWords(''), style: careBody(context)),
        ],
        const SizedBox(height: AppSpacing.lg),
        Text('Questions to ask', style: careTitle(context, size: 15)),
        for (final question in _questions)
          Row(
            children: [
              Expanded(child: Text(question, style: careBody(context))),
              IconButton(
                tooltip: 'Remove question: $question',
                onPressed: () => setState(
                  () => _questions = [
                    for (final q in _questions)
                      if (q != question) q,
                  ],
                ),
                icon: Icon(AppIcons.close, size: 18, color: context.mutedColor),
              ),
            ],
          ),
        const SizedBox(height: AppSpacing.sm),
        TextField(
          controller: _question,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.done,
          onSubmitted: _addQuestion,
          decoration: InputDecoration(
            hintText: 'Add a question',
            suffixIcon: IconButton(
              tooltip: 'Add question',
              onPressed: () => _addQuestion(_question.text),
              icon: const Icon(AppIcons.plus, size: 18),
            ),
          ),
        ),
        if (suggestions.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.sm),
          Text('Ideas', style: careBody(context, size: 13)),
          for (final suggestion in suggestions)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                style: careLinkStyle,
                onPressed: () => _addQuestion(suggestion),
                child: Text(suggestion),
              ),
            ),
        ],
        const SizedBox(height: AppSpacing.lg),
        TextField(
          controller: _doctor,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Who you are seeing'),
        ),
        const SizedBox(height: AppSpacing.md),
        TextField(
          controller: _location,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Where'),
        ),
        const SizedBox(height: AppSpacing.md),
        TextField(
          controller: _notes,
          minLines: 2,
          maxLines: 5,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Notes from the visit'),
        ),
        const SizedBox(height: AppSpacing.xl),
        PrimaryButton(
          label: 'Save appointment',
          loading: _saving,
          onPressed: _title.text.trim().isEmpty ? null : _save,
        ),
        if (widget.existing != null) ...[
          const SizedBox(height: AppSpacing.sm),
          PrimaryButton(
            label: 'Delete appointment',
            outlined: true,
            destructive: true,
            onPressed: _delete,
          ),
        ],
      ],
    );
  }
}
