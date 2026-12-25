import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/providers/app_settings_provider.dart';
import '../../core/providers/today_provider.dart';
import '../../core/services/notification_service.dart';
import '../../core/theme/cyclecare_theme.dart';
import '../../core/utils/calendar_day.dart';
import '../../widgets/widgets.dart';
import '../birth_control/domain/birth_control_method.dart';
import '../pet/pet_models.dart';
import '../reminders/application/reminders_controller.dart';
import '../reminders/reminder_editor.dart' show openPhoneSettings;
import '../settings/application/app_lock_controller.dart';
import '../settings/presentation/settings_rows.dart';
import '../settings/security_settings_screen.dart';
import '../tracking/domain/cycle_models.dart';
import 'companion_picker.dart';
import 'onboarding_answers.dart';
import 'onboarding_finish.dart' show OnboardingReminders;

typedef AnswersChanged = ValueChanged<OnboardingAnswers>;

/// Heading, one line of help, then the question. Each page scrolls by itself
/// so a keyboard or large text never hides the answer.
class OnboardingPage extends StatelessWidget {
  const OnboardingPage({
    super.key,
    required this.title,
    required this.children,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: EdgeInsets.symmetric(
        horizontal: AppLayout.pageGutterFor(constraints.maxWidth),
        vertical: AppSpacing.lg,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text(
                  title,
                  style: AppTextStyles.heading(
                    fontSize: 28,
                    height: 1.2,
                  ).copyWith(color: context.inkColor),
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  subtitle!,
                  style: AppTextStyles.body(
                    fontSize: 15,
                    height: 1.45,
                  ).copyWith(color: context.mutedColor),
                ),
              ],
              const SizedBox(height: AppSpacing.xl),
              ...children,
            ],
          ),
        ),
      ),
    ),
  );
}

class GoalPage extends StatelessWidget {
  const GoalPage({super.key, required this.answers, required this.onChanged});

  final OnboardingAnswers answers;
  final AnswersChanged onChanged;

  static const _goals = [
    (
      TrackingGoal.trackPeriods,
      AppIcons.goalTrack,
      'Follow my cycle',
      'Dates, symptoms and what may come next',
    ),
    (
      TrackingGoal.tryingToConceive,
      AppIcons.goalConceive,
      'Try to conceive',
      'Estimated fertile days, tests and temperature',
    ),
    (
      TrackingGoal.pregnancy,
      AppIcons.goalPregnancy,
      'Follow a pregnancy',
      'Weeks, appointments and movements',
    ),
    (
      TrackingGoal.perimenopause,
      AppIcons.goalPerimenopause,
      'Understand perimenopause',
      'Changing cycles, sleep and hot flushes',
    ),
    (
      TrackingGoal.symptomWellness,
      AppIcons.goalWellness,
      'Keep track of symptoms',
      'Mood, pain, sleep and energy',
    ),
  ];

  @override
  Widget build(BuildContext context) => OnboardingPage(
    title: 'What would you like to do?',
    subtitle: 'You can change this whenever you like.',
    children: [
      for (final (goal, icon, title, subtitle) in _goals)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.md),
          child: OnboardingChoice(
            icon: icon,
            title: title,
            subtitle: subtitle,
            selected: answers.goal == goal,
            onTap: () => onChanged(answers.copyWith(goal: goal)),
          ),
        ),
    ],
  );
}

class DueDatePage extends ConsumerStatefulWidget {
  const DueDatePage({
    super.key,
    required this.answers,
    required this.onChanged,
  });

  final OnboardingAnswers answers;
  final AnswersChanged onChanged;

  @override
  ConsumerState<DueDatePage> createState() => _DueDatePageState();
}

class _DueDatePageState extends ConsumerState<DueDatePage> {
  bool _fromPeriod = false;
  DateTime? _lastPeriod;

  Future<void> _pick() async {
    final today = ref.read(todayProvider);
    final picked = await showDatePicker(
      context: context,
      initialDate: _fromPeriod
          ? _lastPeriod ?? addCalendarDays(today, -56)
          : widget.answers.dueDate ?? addCalendarDays(today, 180),
      // 42 weeks back, or two weeks past the due date.
      firstDate: _fromPeriod
          ? addCalendarDays(today, -294)
          : addCalendarDays(today, -14),
      lastDate: _fromPeriod ? today : addCalendarDays(today, 280),
    );
    if (picked == null || !mounted) return;
    setState(() => _lastPeriod = _fromPeriod ? picked : null);
    widget.onChanged(
      widget.answers.copyWith(
        dueDate: () => _fromPeriod ? dueDateFromLastPeriod(picked) : picked,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final due = widget.answers.dueDate;
    final shown = _fromPeriod ? _lastPeriod : due;
    final date = DateFormat('d MMMM yyyy');
    return OnboardingPage(
      title: 'When is your due date?',
      subtitle: 'Not sure yet? Skip this and add it later.',
      children: [
        SegmentedSelector<bool>(
          segments: const {false: 'Due date', true: 'Last period'},
          value: _fromPeriod,
          onChanged: (v) => setState(() => _fromPeriod = v),
        ),
        const SizedBox(height: AppSpacing.lg),
        GlassGroup(
          children: [
            ListRow(
              icon: AppIcons.calendar,
              title: _fromPeriod ? 'First day of your last period' : 'Due date',
              value: shown == null ? 'Choose' : date.format(shown),
              showDivider: false,
              onTap: _pick,
            ),
          ],
        ),
        if (due != null && _fromPeriod) ...[
          const SizedBox(height: AppSpacing.lg),
          _Note(
            'That makes your due date about ${date.format(due)}. A date from a '
            'scan is more reliable, so use that once you have one.',
          ),
        ],
      ],
    );
  }
}

class PeriodsPage extends ConsumerStatefulWidget {
  const PeriodsPage({
    super.key,
    required this.answers,
    required this.onChanged,
  });

  final OnboardingAnswers answers;
  final AnswersChanged onChanged;

  @override
  ConsumerState<PeriodsPage> createState() => _PeriodsPageState();
}

class _PeriodsPageState extends ConsumerState<PeriodsPage> {
  DateTime? _month;

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(todayProvider);
    final weekStart = ref.watch(
      appSettingsSyncProvider.select((s) => s.weekStart),
    );
    final oldest = oldestStart(today);
    final month = _month ?? DateTime(today.year, today.month);
    final starts = widget.answers.startsNewestFirst;

    return OnboardingPage(
      title: 'When did your last period start?',
      subtitle: 'Tap the first day. Add earlier ones too if you remember them: '
          'two or more make your first estimate your own.',
      children: [
        CycleCalendar(
          month: month,
          // No day is "open" here, so nothing is ringed as selected.
          selectedDate: DateTime(1900),
          weekStart: weekStart,
          showLegend: false,
          statusFor: (day) =>
              widget.answers.periodStarts.contains(calendarDay(day))
              ? DayStatus.period
              : DayStatus.normal,
          onSelected: (day) {
            if (day.isAfter(today) || day.isBefore(oldest)) return;
            widget.onChanged(widget.answers.toggleStart(day));
          },
          onMonthChanged: (next) {
            if (next.isAfter(today) ||
                next.isBefore(DateTime(oldest.year, oldest.month))) {
              return;
            }
            setState(() => _month = next);
          },
        ),
        const SizedBox(height: AppSpacing.lg),
        if (starts.isEmpty)
          const _Note('Not sure? Skip this. Your next period is a fine start.')
        else
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final start in starts)
                InputChip(
                  label: Text(onboardingDay(start, today)),
                  deleteIcon: const Icon(AppIcons.close, size: 16),
                  deleteButtonTooltipMessage:
                      'Remove ${onboardingDay(start, today)}',
                  onDeleted: () =>
                      widget.onChanged(widget.answers.toggleStart(start)),
                ),
            ],
          ),
      ],
    );
  }
}

class LengthsPage extends StatelessWidget {
  const LengthsPage({
    super.key,
    required this.answers,
    required this.onChanged,
  });

  final OnboardingAnswers answers;
  final AnswersChanged onChanged;

  @override
  Widget build(BuildContext context) {
    final observed = answers.observedLengths;
    return OnboardingPage(
      title: 'How long are they usually?',
      subtitle: 'A rough idea is enough. What you log takes over.',
      children: [
        _Question(
          title: 'From one period to the next',
          note: observed.isEmpty
              ? null
              : 'Your dates are ${observed.join(', ')} days apart.',
        ),
        _LengthAnswer(
          value: answers.cycleLength,
          start: 28,
          min: 18,
          max: 90,
          what: 'cycle length',
          onChanged: (v) => onChanged(
            answers.copyWith(cycleLength: () => v, varies: false, predict: true),
          ),
          extra: SelectableChip(
            label: 'It varies a lot',
            selected: answers.varies,
            onSelected: (_) => onChanged(
              answers.copyWith(
                cycleLength: () => null,
                varies: !answers.varies,
                predict: true,
              ),
            ),
          ),
          notSure: !answers.varies && answers.cycleLength == null,
        ),
        if (answers.varies) ...[
          const SizedBox(height: AppSpacing.md),
          GlassGroup(
            children: [
              SwitchRow(
                title: 'Estimate my next period anyway',
                description: 'You get a range of dates, and it may be wide. '
                    'Switch it off to keep records without estimates.',
                value: answers.predict,
                showDivider: false,
                onChanged: (on) => onChanged(answers.copyWith(predict: on)),
              ),
            ],
          ),
        ],
        const SizedBox(height: AppSpacing.xxl),
        const _Question(title: 'Days of bleeding'),
        _LengthAnswer(
          value: answers.periodLength,
          start: 5,
          min: 1,
          max: 14,
          what: 'period length',
          onChanged: (v) =>
              onChanged(answers.copyWith(periodLength: () => v)),
          notSure: answers.periodLength == null,
        ),
      ],
    );
  }
}

/// "Not sure", or a number set with two buttons. "Not sure" is the state it
/// opens in: a pre-filled 28 would be accepted without being read.
class _LengthAnswer extends StatelessWidget {
  const _LengthAnswer({
    required this.value,
    required this.start,
    required this.min,
    required this.max,
    required this.what,
    required this.notSure,
    required this.onChanged,
    this.extra,
  });

  final int? value;
  final int start;
  final int min;
  final int max;
  final String what;
  final bool notSure;
  final ValueChanged<int?> onChanged;
  final Widget? extra;

  @override
  Widget build(BuildContext context) {
    final days = value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            SelectableChip(
              label: 'About $start days',
              selected: days != null,
              onSelected: (_) {
                if (days == null) onChanged(start);
              },
            ),
            SelectableChip(
              label: 'Not sure',
              selected: notSure,
              onSelected: (_) => onChanged(null),
            ),
            if (extra != null) extra!,
          ],
        ),
        if (days != null) ...[
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              _Step(
                icon: AppIcons.minus,
                label: 'Decrease $what',
                onTap: days > min ? () => onChanged(days - 1) : null,
              ),
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    '$days ${days == 1 ? 'day' : 'days'}',
                    textAlign: TextAlign.center,
                    style: AppTextStyles.heading(
                      fontSize: 24,
                    ).copyWith(color: context.inkColor),
                  ),
                ),
              ),
              _Step(
                icon: AppIcons.plus,
                label: 'Increase $what',
                onTap: days < max ? () => onChanged(days + 1) : null,
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    enabled: onTap != null,
    semanticLabel: label,
    excludeChildSemantics: true,
    scale: 0.9,
    child: Container(
      width: 56,
      height: 56,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: onTap == null
            ? context.lineColor.withValues(alpha: 0.3)
            : context.accent.surface,
        shape: BoxShape.circle,
      ),
      child: Icon(
        icon,
        color: onTap == null ? context.subtleColor : context.accent.onSurface,
      ),
    ),
  );
}

class ChangesPage extends ConsumerStatefulWidget {
  const ChangesPage({
    super.key,
    required this.answers,
    required this.onChanged,
  });

  final OnboardingAnswers answers;
  final AnswersChanged onChanged;

  @override
  ConsumerState<ChangesPage> createState() => _ChangesPageState();
}

class _ChangesPageState extends ConsumerState<ChangesPage> {
  late final _year = TextEditingController(
    text: widget.answers.birthYear?.toString() ?? '',
  );

  OnboardingAnswers get _answers => widget.answers;

  @override
  void dispose() {
    _year.dispose();
    super.dispose();
  }

  Future<void> _pickMethod() async {
    final method = await showAppSheet<BirthControlMethod>(
      context: context,
      title: 'Contraception',
      child: Builder(
        builder: (sheet) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final method in BirthControlMethod.values)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: OnboardingChoice(
                  icon: method.icon,
                  title: method == BirthControlMethod.none
                      ? 'None, or rather not say'
                      : method.label,
                  subtitle: method.hormoneTag == 'Varies'
                      ? null
                      : method.hormoneTag,
                  selected: _answers.method == method,
                  onTap: () => Navigator.of(sheet).pop(method),
                ),
              ),
          ],
        ),
      ),
    );
    if (method != null) widget.onChanged(_answers.copyWith(method: method));
  }

  void _recent(RecentPregnancy kind) => widget.onChanged(
    _answers.copyWith(
      recent: _answers.recent == kind ? RecentPregnancy.none : kind,
      recentDate: () => null,
    ),
  );

  Future<void> _pickRecentDate() async {
    final today = ref.read(todayProvider);
    final date = await showDatePicker(
      context: context,
      initialDate: _answers.recentDate ?? today,
      firstDate: DateTime(today.year - 3, today.month, today.day),
      lastDate: today,
    );
    if (date != null) {
      widget.onChanged(_answers.copyWith(recentDate: () => calendarDay(date)));
    }
  }

  void _setYear(String raw) {
    final thisYear = ref.read(todayProvider).year;
    final year = int.tryParse(raw);
    widget.onChanged(
      _answers.copyWith(
        birthYear: () =>
            year != null && year >= 1920 && year <= thisYear ? year : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(todayProvider);
    Widget option(
      String title,
      String subtitle,
      bool selected,
      VoidCallback onTap,
    ) => Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: OnboardingChoice(
        title: title,
        subtitle: subtitle,
        selected: selected,
        exclusive: false,
        onTap: onTap,
      ),
    );

    return OnboardingPage(
      title: 'Does any of this apply?',
      subtitle: 'Each of these changes what an estimate can tell you. '
          'Leave out anything you like.',
      children: [
        GlassGroup(
          children: [
            ListRow(
              icon: AppIcons.pill,
              title: 'Contraception',
              value: _answers.method == BirthControlMethod.none
                  ? 'Choose'
                  : _answers.method.shortLabel,
              showDivider: false,
              onTap: _pickMethod,
            ),
          ],
        ),
        if (_answers.method.hormoneTag == 'Hormonal') ...[
          const SizedBox(height: AppSpacing.sm),
          const _Note(
            'Hormonal methods change or stop ovulation, so fertile days are '
            'not estimated while you use one.',
          ),
        ],
        option(
          'I gave birth recently',
          'Or I am breastfeeding and periods are not back',
          _answers.recent == RecentPregnancy.birth,
          () => _recent(RecentPregnancy.birth),
        ),
        option(
          'A pregnancy ended recently',
          'Estimates wait until your periods return',
          _answers.recent == RecentPregnancy.ended,
          () => _recent(RecentPregnancy.ended),
        ),
        if (_answers.recent != RecentPregnancy.none) ...[
          const SizedBox(height: AppSpacing.md),
          GlassGroup(
            children: [
              ListRow(
                icon: AppIcons.calendar,
                title: 'About when?',
                value: _answers.recentDate == null
                    ? 'Choose'
                    : onboardingDay(_answers.recentDate!, today),
                showDivider: false,
                onTap: _pickRecentDate,
              ),
            ],
          ),
        ],
        option(
          'PMOS (also called PCOS)',
          'Cycles can be long or skip, so ranges are wider',
          _answers.pcos,
          () => widget.onChanged(_answers.copyWith(pcos: !_answers.pcos)),
        ),
        if (_answers.goal != TrackingGoal.perimenopause)
          option(
            'Perimenopause',
            'A missed period is not called late',
            _answers.perimenopause,
            () => widget.onChanged(
              _answers.copyWith(perimenopause: !_answers.perimenopause),
            ),
          ),
        const SizedBox(height: AppSpacing.xl),
        TextField(
          controller: _year,
          keyboardType: TextInputType.number,
          maxLength: 4,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          onChanged: _setYear,
          decoration: const InputDecoration(
            labelText: 'Birth year (optional)',
            helperText: 'What is usual for a cycle changes with age.',
            helperMaxLines: 3,
            counterText: '',
          ),
        ),
      ],
    );
  }
}

class ComfortPage extends ConsumerWidget {
  const ComfortPage({
    super.key,
    required this.answers,
    required this.reminders,
    required this.onReminders,
  });

  final OnboardingAnswers answers;
  final OnboardingReminders reminders;
  final ValueChanged<OnboardingReminders> onReminders;

  /// Asks the phone at the moment a reminder is wanted. A refusal leaves the
  /// switch off rather than promising something that cannot arrive.
  Future<void> _switch(
    BuildContext context,
    WidgetRef ref,
    bool on,
    OnboardingReminders Function(bool on) apply,
  ) async {
    if (!on) {
      onReminders(apply(false));
      return;
    }
    var allowed = false;
    try {
      allowed = await ref
          .read(remindersControllerProvider.notifier)
          .ensurePermission();
    } catch (_) {
      // Treated as a refusal: the switch stays off.
    }
    if (allowed) {
      onReminders(apply(true));
    } else if (context.mounted) {
      final open = await confirmAction(
        context,
        title: 'Notifications are blocked',
        message: 'You can allow them now, or turn reminders on later.',
        confirmLabel: 'Open phone settings',
        cancelLabel: 'Later',
        destructive: false,
      );
      if (open && context.mounted) await openPhoneSettings(context, ref);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final policy = answers.policy;
    final discreet =
        ref.watch(reminderSettingsProvider).valueOrNull ??
        const ReminderSettings();
    final lock = ref.watch(lockStatusProvider).valueOrNull;

    return OnboardingPage(
      title: 'Reminders and privacy',
      children: [
        GlassGroup(
          children: [
            if (policy.phases)
              SwitchRow(
                title: 'Before my period',
                description: 'Two days ahead of the estimate',
                value: reminders.period,
                showDivider: false,
                onChanged: (on) => _switch(
                  context,
                  ref,
                  on,
                  (v) => (
                    period: v,
                    pill: reminders.pill,
                    checkIn: reminders.checkIn,
                  ),
                ),
              ),
            if (answers.method.isDailyPill)
              SwitchRow(
                title: 'My pill',
                description: 'Every day at 21:00. Change the time in Reminders.',
                value: reminders.pill,
                showDivider: false,
                onChanged: (on) => _switch(
                  context,
                  ref,
                  on,
                  (v) => (
                    period: reminders.period,
                    pill: v,
                    checkIn: reminders.checkIn,
                  ),
                ),
              ),
            SwitchRow(
              title: 'A daily check-in',
              description: 'One quiet nudge in the evening',
              value: reminders.checkIn,
              showDivider: false,
              onChanged: (on) => _switch(
                context,
                ref,
                on,
                (v) => (
                  period: reminders.period,
                  pill: reminders.pill,
                  checkIn: v,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xl),
        GlassGroup(
          children: [
            SwitchRow(
              title: 'Discreet notifications',
              description: 'They say “You have a reminder.” and nothing more.',
              value: discreet.privacy != ReminderPrivacy.full,
              showDivider: false,
              onChanged: (on) => saveSetting(
                context,
                () => ref
                    .read(reminderSettingsProvider.notifier)
                    .save(
                      discreet.copyWith(
                        privacy: on
                            ? ReminderPrivacy.discreet
                            : ReminderPrivacy.full,
                      ),
                    ),
              ),
            ),
            ListRow(
              icon: AppIcons.locked,
              title: 'App lock',
              subtitle: 'Ask for a PIN or fingerprint to open CycleCare',
              value: lock?.badge ?? 'Off',
              showDivider: false,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const SecuritySettingsScreen(),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class CompanionPage extends StatelessWidget {
  const CompanionPage({
    super.key,
    required this.selected,
    required this.none,
    required this.onChanged,
  });

  final PetType? selected;
  final bool none;
  final ValueChanged<PetType?> onChanged;

  @override
  Widget build(BuildContext context) => OnboardingPage(
    title: 'Would you like company?',
    subtitle: 'A quiet companion who never nags. You can change your mind in '
        'Settings.',
    children: [
      CompanionPicker(selected: selected, none: none, onChanged: onChanged),
    ],
  );
}

class _Question extends StatelessWidget {
  const _Question({required this.title, this.note});

  final String title;
  final String? note;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpacing.md),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: AppTextStyles.body(
            fontSize: 17,
            fontWeight: FontWeight.w600,
          ).copyWith(color: context.inkColor),
        ),
        if (note != null) _Note(note!),
      ],
    ),
  );
}

class _Note extends StatelessWidget {
  const _Note(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: AppTextStyles.body(
      fontSize: 14,
      height: 1.45,
    ).copyWith(color: context.mutedColor),
  );
}
