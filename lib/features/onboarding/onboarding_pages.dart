import 'package:flutter/material.dart';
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
import '../settings/presentation/goal_cards.dart';
import '../settings/presentation/settings_rows.dart' show saveSetting;
import '../settings/security_settings_screen.dart';
import '../tracking/domain/cycle_models.dart';
import 'companion_picker.dart';
import 'onboarding_answers.dart';
import 'onboarding_finish.dart' show OnboardingReminders;

typedef AnswersChanged = ValueChanged<OnboardingAnswers>;

/// A picture, the question, one line of help, then the answers, all of them in
/// sight. Each page scrolls by itself so large text never hides an answer.
class OnboardingPage extends StatelessWidget {
  const OnboardingPage({
    super.key,
    required this.title,
    required this.children,
    this.subtitle,
    this.icon,
    this.tone = AppTone.rose,
  });

  final String title;
  final String? subtitle;

  /// The picture over the question. Left out where the answers need the room or
  /// are pictures themselves.
  final IconData? icon;
  final AppTone tone;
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
              if (icon != null) ...[
                Center(
                  child: PictureDisc(icon: icon!, tone: tone, size: 112),
                ),
                const SizedBox(height: AppSpacing.lg),
              ],
              Semantics(
                header: true,
                child: WholeWords(
                  title,
                  textAlign: TextAlign.center,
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
                  textAlign: TextAlign.center,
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

  @override
  Widget build(BuildContext context) => OnboardingPage(
    title: 'What would you like to do?',
    subtitle: 'You can change this whenever you like.',
    children: [
      GoalCards(
        selected: answers.goal,
        onSelected: (goal) => onChanged(answers.copyWith(goal: goal)),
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

  void _pick(DateTime day) {
    setState(() => _lastPeriod = _fromPeriod ? day : null);
    widget.onChanged(
      widget.answers.copyWith(
        dueDate: () => _fromPeriod ? dueDateFromLastPeriod(day) : day,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(todayProvider);
    final due = widget.answers.dueDate;
    return OnboardingPage(
      title: 'When is your due date?',
      subtitle: 'Not sure yet? Skip this and add it later.',
      children: [
        SegmentedSelector<bool>(
          segments: const {false: 'Due date', true: 'Last period'},
          value: _fromPeriod,
          onChanged: (v) => setState(() => _fromPeriod = v),
        ),
        const SizedBox(height: AppSpacing.md),
        // 42 weeks back, or two weeks past the due date.
        _DayPicker(
          key: ValueKey(_fromPeriod),
          selected: _fromPeriod ? _lastPeriod : due,
          first: addCalendarDays(today, _fromPeriod ? -294 : -14),
          last: _fromPeriod ? today : addCalendarDays(today, 280),
          opensOn: addCalendarDays(today, _fromPeriod ? -56 : 180),
          onSelected: _pick,
        ),
        if (due != null) ...[
          const SizedBox(height: AppSpacing.lg),
          _Note(
            _fromPeriod
                ? 'That makes your due date about '
                      '${DateFormat('d MMMM yyyy').format(due)}. A date from a '
                      'scan is more reliable, so use that once you have one.'
                : DateFormat('EEEE d MMMM yyyy').format(due),
          ),
        ],
      ],
    );
  }
}

/// One day chosen on a calendar that is already open.
class _DayPicker extends ConsumerStatefulWidget {
  const _DayPicker({
    super.key,
    required this.selected,
    required this.first,
    required this.last,
    required this.opensOn,
    required this.onSelected,
  });

  final DateTime? selected;
  final DateTime first;
  final DateTime last;
  final DateTime opensOn;
  final ValueChanged<DateTime> onSelected;

  @override
  ConsumerState<_DayPicker> createState() => _DayPickerState();
}

class _DayPickerState extends ConsumerState<_DayPicker> {
  late DateTime _month = _monthOf(widget.selected ?? widget.opensOn);

  static DateTime _monthOf(DateTime day) => DateTime(day.year, day.month);

  @override
  Widget build(BuildContext context) => CycleCalendar(
    month: _month,
    selectedDate: widget.selected,
    today: ref.watch(todayProvider),
    weekStart: ref.watch(appSettingsSyncProvider.select((s) => s.weekStart)),
    statusFor: (_) => DayStatus.normal,
    onSelected: (day) {
      if (day.isBefore(widget.first) || day.isAfter(widget.last)) return;
      widget.onSelected(calendarDay(day));
    },
    onMonthChanged: (next) {
      if (next.isBefore(_monthOf(widget.first)) ||
          next.isAfter(_monthOf(widget.last))) {
        return;
      }
      setState(() => _month = next);
    },
  );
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
      subtitle:
          'Tap the first day. Add earlier ones too if you remember them: '
          'two or more make your first estimate your own.',
      children: [
        CycleCalendar(
          month: month,
          // No day is "open" here, so nothing is ringed as selected.
          selectedDate: DateTime(1900),
          weekStart: weekStart,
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
            alignment: WrapAlignment.center,
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final start in starts)
                ItemPill(
                  label: onboardingDay(start, today),
                  icon: AppIcons.flow,
                  tone: AppTone.rose,
                  selected: true,
                  semanticHint: 'Removes this date',
                  onTap: () =>
                      widget.onChanged(widget.answers.toggleStart(start)),
                ),
            ],
          ),
      ],
    );
  }
}

/// "Not sure" is the state both length pages open in: a pre-filled 28 would be
/// accepted without being read.
class CycleLengthPage extends StatelessWidget {
  const CycleLengthPage({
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
      icon: AppIcons.cycle,
      title: 'How long is your cycle?',
      subtitle: observed.isEmpty
          ? 'From the first day of one period to the next. A rough idea is '
                'enough.'
          : 'Your dates are ${observed.join(', ')} days apart.',
      children: [
        ValueWheel(
          key: const ValueKey('wheel-cycle'),
          semanticLabel: 'Cycle length',
          value: answers.cycleLength,
          initial: 28,
          min: 18,
          max: 90,
          format: (v) => '$v days',
          onChanged: (v) => onChanged(
            answers.copyWith(
              cycleLength: () => v,
              varies: false,
              predict: true,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        _Pills(
          children: [
            ItemPill(
              label: 'Not sure',
              icon: AppIcons.help,
              exclusive: true,
              selected: !answers.varies && answers.cycleLength == null,
              onTap: () => onChanged(
                answers.copyWith(
                  cycleLength: () => null,
                  varies: false,
                  predict: true,
                ),
              ),
            ),
            ItemPill(
              label: 'It varies a lot',
              icon: AppIcons.waves,
              tone: AppTone.violet,
              exclusive: true,
              selected: answers.varies,
              onTap: () => onChanged(
                answers.copyWith(
                  cycleLength: () => null,
                  varies: !answers.varies,
                  predict: true,
                ),
              ),
            ),
          ],
        ),
        if (answers.varies) ...[
          const SizedBox(height: AppSpacing.lg),
          GlassGroup(
            children: [
              SwitchRow(
                title: 'Estimate my next period anyway',
                description:
                    'You get a range of dates, and it may be wide. '
                    'Switch it off to keep records without estimates.',
                value: answers.predict,
                showDivider: false,
                onChanged: (on) => onChanged(answers.copyWith(predict: on)),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class PeriodLengthPage extends StatelessWidget {
  const PeriodLengthPage({
    super.key,
    required this.answers,
    required this.onChanged,
  });

  final OnboardingAnswers answers;
  final AnswersChanged onChanged;

  @override
  Widget build(BuildContext context) => OnboardingPage(
    icon: AppIcons.flow,
    title: 'How long is your period?',
    subtitle: 'Days of bleeding. What you log takes over.',
    children: [
      ValueWheel(
        key: const ValueKey('wheel-period'),
        semanticLabel: 'Period length',
        value: answers.periodLength,
        initial: 5,
        min: 1,
        max: 14,
        format: (v) => v == 1 ? '1 day' : '$v days',
        onChanged: (v) => onChanged(answers.copyWith(periodLength: () => v)),
      ),
      const SizedBox(height: AppSpacing.lg),
      _Pills(
        children: [
          ItemPill(
            label: 'Not sure',
            icon: AppIcons.help,
            exclusive: true,
            selected: answers.periodLength == null,
            onTap: () => onChanged(answers.copyWith(periodLength: () => null)),
          ),
        ],
      ),
    ],
  );
}

class MethodPage extends StatelessWidget {
  const MethodPage({super.key, required this.answers, required this.onChanged});

  final OnboardingAnswers answers;
  final AnswersChanged onChanged;

  void _choose(BirthControlMethod method) => onChanged(
    answers.copyWith(
      method: method == answers.method ? BirthControlMethod.none : method,
    ),
  );

  @override
  Widget build(BuildContext context) => OnboardingPage(
    title: 'Do you use contraception?',
    subtitle: answers.method.hormoneTag == 'Hormonal'
        ? 'Hormonal methods change or stop ovulation, so fertile days are not '
              'estimated while you use one.'
        : 'Hormonal methods change what an estimate can tell you.',
    children: [
      _Pills(
        children: [
          ItemPill(
            label: 'None, or rather not say',
            icon: AppIcons.methodNone,
            exclusive: true,
            selected: answers.method == BirthControlMethod.none,
            onTap: () =>
                onChanged(answers.copyWith(method: BirthControlMethod.none)),
          ),
        ],
      ),
      for (final group in MethodGroup.values)
        if (group != MethodGroup.unset) ...[
          const SizedBox(height: AppSpacing.md),
          AppCard(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.lg,
              AppSpacing.md,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  group.label,
                  style: AppTextStyles.body(
                    fontSize: 15,
                    height: 1.3,
                    fontWeight: FontWeight.w600,
                  ).copyWith(color: context.inkColor),
                ),
                const SizedBox(height: AppSpacing.md),
                // Three across, so "Combination pill" keeps its words whole.
                // Under a disc large words would break; in a pill they wrap.
                if (MediaQuery.textScalerOf(context).scale(10) > 13)
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      for (final method in BirthControlMethod.values)
                        if (method.group == group)
                          ItemPill(
                            icon: method.icon,
                            label: method.label,
                            tone: AppTone.sage,
                            exclusive: true,
                            selected: answers.method == method,
                            onTap: () => _choose(method),
                          ),
                    ],
                  )
                else
                  LayoutBuilder(
                    builder: (context, box) => Wrap(
                      runSpacing: AppSpacing.md,
                      children: [
                        for (final method in BirthControlMethod.values)
                          if (method.group == group)
                            ItemDisc(
                              icon: method.icon,
                              label: method.label,
                              tone: AppTone.sage,
                              selected: answers.method == method,
                              // The disc widens with the text by itself.
                              width:
                                  (box.maxWidth / 3).floorToDouble() /
                                  MediaQuery.textScalerOf(context).scale(1),
                              onTap: () => _choose(method),
                            ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
    ],
  );
}

class RecentPregnancyPage extends StatelessWidget {
  const RecentPregnancyPage({
    super.key,
    required this.answers,
    required this.onChanged,
  });

  final OnboardingAnswers answers;
  final AnswersChanged onChanged;

  void _choose(RecentPregnancy kind) => onChanged(
    kind == answers.recent
        ? answers
        : answers.copyWith(recent: kind, recentDate: () => null),
  );

  @override
  Widget build(BuildContext context) => OnboardingPage(
    title: 'Were you pregnant recently?',
    subtitle: 'Estimates then wait until your periods return.',
    children: [
      PictureGrid(
        children: [
          PictureChoice(
            title: 'I gave birth',
            subtitle: 'Or I am breastfeeding',
            icon: AppIcons.baby,
            tone: AppTone.peach,
            selected: answers.recent == RecentPregnancy.birth,
            onTap: () => _choose(RecentPregnancy.birth),
          ),
          PictureChoice(
            title: 'A pregnancy ended',
            icon: AppIcons.selfCare,
            tone: AppTone.violet,
            selected: answers.recent == RecentPregnancy.ended,
            onTap: () => _choose(RecentPregnancy.ended),
          ),
        ],
      ),
      const SizedBox(height: AppSpacing.md),
      PictureChoice(
        title: 'Neither',
        icon: AppIcons.minus,
        wide: true,
        selected: answers.recent == RecentPregnancy.none,
        onTap: () => _choose(RecentPregnancy.none),
      ),
    ],
  );
}

class RecentDatePage extends ConsumerWidget {
  const RecentDatePage({
    super.key,
    required this.answers,
    required this.onChanged,
  });

  final OnboardingAnswers answers;
  final AnswersChanged onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    return OnboardingPage(
      title: 'About when was that?',
      subtitle: 'A rough day is enough.',
      children: [
        _DayPicker(
          selected: answers.recentDate,
          first: DateTime(today.year - 3, today.month, today.day),
          last: today,
          opensOn: today,
          onSelected: (day) =>
              onChanged(answers.copyWith(recentDate: () => day)),
        ),
      ],
    );
  }
}

class ConditionsPage extends StatelessWidget {
  const ConditionsPage({
    super.key,
    required this.answers,
    required this.onChanged,
  });

  final OnboardingAnswers answers;
  final AnswersChanged onChanged;

  @override
  Widget build(BuildContext context) {
    final both = answers.goal != TrackingGoal.perimenopause;
    return OnboardingPage(
      title: both ? 'Does either apply?' : 'Does this apply?',
      subtitle: 'It changes how wide an estimate has to be.',
      children: [
        PictureGrid(
          children: [
            PictureChoice(
              wide: !both,
              title: 'PMOS (also called PCOS)',
              subtitle: 'Cycles can be long or skip',
              icon: AppIcons.conditions,
              tone: AppTone.clay,
              exclusive: false,
              selected: answers.pcos,
              onTap: () => onChanged(answers.copyWith(pcos: !answers.pcos)),
            ),
            if (both)
              PictureChoice(
                title: 'Perimenopause',
                subtitle: 'A missed period is not called late',
                icon: AppIcons.goalPerimenopause,
                tone: AppTone.violet,
                exclusive: false,
                selected: answers.perimenopause,
                onTap: () => onChanged(
                  answers.copyWith(perimenopause: !answers.perimenopause),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class BirthYearPage extends ConsumerWidget {
  const BirthYearPage({
    super.key,
    required this.answers,
    required this.onChanged,
  });

  final OnboardingAnswers answers;
  final AnswersChanged onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final thisYear = ref.watch(todayProvider).year;
    return OnboardingPage(
      icon: AppIcons.calendarEvent,
      tone: AppTone.violet,
      title: 'Which year were you born?',
      subtitle: 'What is usual for a cycle changes with age.',
      children: [
        ValueWheel(
          key: const ValueKey('wheel-year'),
          semanticLabel: 'Birth year',
          value: answers.birthYear,
          initial: thisYear - 28,
          min: 1920,
          max: thisYear,
          onChanged: (v) => onChanged(answers.copyWith(birthYear: () => v)),
        ),
        const SizedBox(height: AppSpacing.lg),
        _Pills(
          children: [
            ItemPill(
              label: 'Rather not say',
              icon: AppIcons.eyeClosed,
              exclusive: true,
              selected: answers.birthYear == null,
              onTap: () => onChanged(answers.copyWith(birthYear: () => null)),
            ),
          ],
        ),
      ],
    );
  }
}

class RemindersPage extends ConsumerWidget {
  const RemindersPage({
    super.key,
    required this.answers,
    required this.reminders,
    required this.onReminders,
  });

  final OnboardingAnswers answers;
  final OnboardingReminders reminders;
  final ValueChanged<OnboardingReminders> onReminders;

  /// Asks the phone at the moment a reminder is wanted. A refusal leaves the
  /// card unchosen rather than promising something that cannot arrive.
  Future<void> _set(
    BuildContext context,
    WidgetRef ref,
    bool on,
    OnboardingReminders next,
  ) async {
    if (!on) {
      onReminders(next);
      return;
    }
    var allowed = false;
    try {
      allowed = await ref
          .read(remindersControllerProvider.notifier)
          .ensurePermission();
    } catch (_) {
      // Treated as a refusal.
    }
    if (allowed) {
      onReminders(next);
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
    final (:period, :pill, :checkIn) = reminders;
    final alone = !answers.policy.phases && !answers.method.isDailyPill;
    return OnboardingPage(
      title: 'Shall we remind you?',
      subtitle: 'Choose any. Times can be changed later.',
      children: [
        PictureGrid(
          children: [
            if (answers.policy.phases)
              PictureChoice(
                title: 'Before my period',
                subtitle: 'Two days ahead of the estimate',
                icon: AppIcons.period,
                tone: AppTone.rose,
                exclusive: false,
                selected: period,
                onTap: () => _set(context, ref, !period, (
                  period: !period,
                  pill: pill,
                  checkIn: checkIn,
                )),
              ),
            if (answers.method.isDailyPill)
              PictureChoice(
                title: 'My pill',
                subtitle: 'Every day at 21:00',
                icon: AppIcons.pill,
                tone: AppTone.sage,
                exclusive: false,
                selected: pill,
                onTap: () => _set(context, ref, !pill, (
                  period: period,
                  pill: !pill,
                  checkIn: checkIn,
                )),
              ),
            PictureChoice(
              wide: alone,
              title: 'A daily check-in',
              subtitle: 'One quiet nudge in the evening',
              icon: AppIcons.reminders,
              tone: AppTone.honey,
              exclusive: false,
              selected: checkIn,
              onTap: () => _set(context, ref, !checkIn, (
                period: period,
                pill: pill,
                checkIn: !checkIn,
              )),
            ),
          ],
        ),
      ],
    );
  }
}

class PrivacyPage extends ConsumerWidget {
  const PrivacyPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reminders =
        ref.watch(reminderSettingsProvider).valueOrNull ??
        const ReminderSettings();
    final discreet = reminders.privacy != ReminderPrivacy.full;
    final locked = ref.watch(lockStatusProvider).valueOrNull?.enabled ?? false;
    return OnboardingPage(
      title: 'Who else sees your phone?',
      subtitle: 'What you log stays on it unless you share it.',
      children: [
        PictureGrid(
          children: [
            PictureChoice(
              title: 'Discreet notifications',
              subtitle: 'They say “You have a reminder.” and nothing more.',
              icon: AppIcons.eyeOff,
              tone: AppTone.blue,
              exclusive: false,
              selected: discreet,
              onTap: () => saveSetting(
                context,
                () => ref
                    .read(reminderSettingsProvider.notifier)
                    .save(
                      reminders.copyWith(
                        privacy: discreet
                            ? ReminderPrivacy.full
                            : ReminderPrivacy.discreet,
                      ),
                    ),
              ),
            ),
            PictureChoice(
              title: 'App lock',
              subtitle: 'A PIN or fingerprint to open CycleCare',
              icon: AppIcons.locked,
              tone: AppTone.teal,
              exclusive: false,
              selected: locked,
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
    subtitle:
        'A quiet companion who never nags. You can change your mind in '
        'Settings.',
    children: [
      CompanionPicker(selected: selected, none: none, onChanged: onChanged),
    ],
  );
}

/// A few pills in the middle of the page, under a wheel.
class _Pills extends StatelessWidget {
  const _Pills({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    spacing: AppSpacing.sm,
    runSpacing: AppSpacing.sm,
    children: children,
  );
}

class _Note extends StatelessWidget {
  const _Note(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: TextAlign.center,
    style: AppTextStyles.body(
      fontSize: 14,
      height: 1.45,
    ).copyWith(color: context.mutedColor),
  );
}
