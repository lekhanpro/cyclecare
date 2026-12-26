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
import '../tracking/presentation/period_import_screen.dart';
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
    this.symbol,
  });

  final String title;
  final String? subtitle;

  /// The picture over the question. Left out where the answers need the room or
  /// are pictures themselves.
  final String? symbol;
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
              if (symbol != null) ...[
                Center(child: AppSymbol(symbol!, size: 112)),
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
    title: 'What is your goal?',
    subtitle: 'You can change this whenever you like.',
    children: [
      GoalCards(
        selected: answers.goal,
        onSelected: (goal) =>
            onChanged(answers.copyWith(goal: goal, firstPeriods: false)),
        firstPeriods: answers.firstPeriods,
        onFirstPeriods: () => onChanged(answers.withFirstPeriods()),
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

  Future<void> _bringHistory() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const PeriodImportScreen()),
    );
    // Its toast would lie over "Continue". The import can still be undone on
    // its own page.
    if (mounted) ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
  }

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(todayProvider);
    final weekStart = ref.watch(
      appSettingsSyncProvider.select((s) => s.weekStart),
    );
    final oldest = oldestStart(today);
    final month = _month ?? DateTime(today.year, today.month);
    final starts = widget.answers.startsNewestFirst;
    final recorded = widget.answers.recorded;
    final first = widget.answers.firstPeriods;

    return OnboardingPage(
      title: first
          ? 'Has your first period come?'
          : 'When did your last period start?',
      subtitle: first
          ? 'If it has, tap the day it started, and any since. If not, just '
                'continue.'
          : 'Tap the first day. With earlier ones too, the first estimate is '
                'your own.',
      children: [
        CycleCalendar(
          month: month,
          // No day is "open" here, so nothing is ringed as selected.
          selectedDate: DateTime(1900),
          weekStart: weekStart,
          statusFor: (day) =>
              starts.contains(calendarDay(day)) ||
                  recorded.contains(calendarDay(day))
              ? DayStatus.period
              : DayStatus.normal,
          onSelected: (day) {
            if (day.isAfter(today) || day.isBefore(oldest)) return;
            if (widget.answers.isRecorded(day)) {
              showAppToast(
                context,
                message: 'That period is already in your history.',
                kind: ToastKind.info,
              );
              return;
            }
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
        if (recorded.isNotEmpty) ...[
          _Note(
            '${recorded.length} '
            '${recorded.length == 1 ? 'period is' : 'periods are'} in your '
            'history. Tap a day to add another.',
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        if (starts.isEmpty && recorded.isEmpty)
          _Note(
            first
                ? 'Not yet is fine. CycleCare helps you get ready.'
                : 'Not sure? Skip this. Your next period is a fine start.',
          )
        else if (starts.isNotEmpty)
          Wrap(
            alignment: WrapAlignment.center,
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final start in starts)
                ItemPill(
                  label: onboardingDay(start, today),
                  symbol: 'period',
                  tone: AppTone.rose,
                  selected: true,
                  semanticHint: 'Removes this date',
                  onTap: () =>
                      widget.onChanged(widget.answers.toggleStart(start)),
                ),
            ],
          ),
        const SizedBox(height: AppSpacing.lg),
        GlassGroup(
          dividerInset: 72,
          padding: EdgeInsets.zero,
          children: [
            ListRow(
              key: const ValueKey('onboarding-import'),
              symbol: 'bring_history',
              title: 'Bring your history',
              subtitle:
                  'From Clue, Flo, Apple Health, Samsung Health or a CSV file',
              showDivider: false,
              showChevron: true,
              onTap: _bringHistory,
            ),
          ],
        ),
      ],
    );
  }
}

/// The three numbers an estimate starts from. "Not sure" is the state each opens
/// in: a pre-filled 28 would be accepted without being read.
class NumbersPage extends ConsumerWidget {
  const NumbersPage({
    super.key,
    required this.answers,
    required this.onChanged,
  });

  final OnboardingAnswers answers;
  final AnswersChanged onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final observed = answers.observedLengths;
    final thisYear = ref.watch(todayProvider).year;
    return OnboardingPage(
      title: 'What is usual for you?',
      subtitle: 'A rough idea is enough. What you log takes over.',
      children: [
        _NumberCard(
          symbol: 'goal_track_cycle',
          title: 'How long is your cycle?',
          help: observed.isEmpty
              ? 'First day to first day'
              : observed.length > 6
              ? 'Your latest dates are ${observed.take(6).join(', ')} days '
                    'apart.'
              : 'Your dates are ${observed.join(', ')} days apart.',
          wheel: ValueWheel(
            key: const ValueKey('wheel-cycle'),
            semanticLabel: 'Cycle length',
            rows: 3,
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
          pills: [
            ItemPill(
              key: const ValueKey('unsure-cycle'),
              label: 'Not sure',
              symbol: 'not_sure',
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
              symbol: 'cycle_varies',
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
          more: answers.varies
              ? SwitchRow(
                  title: 'Estimate my next period anyway',
                  description:
                      'You get a range of dates, and it may be wide. '
                      'Switch it off to keep records without estimates.',
                  value: answers.predict,
                  showDivider: false,
                  onChanged: (on) => onChanged(answers.copyWith(predict: on)),
                )
              : null,
        ),
        const SizedBox(height: AppSpacing.md),
        _NumberCard(
          symbol: 'period',
          title: 'How long is your period?',
          help: 'Days of bleeding',
          wheel: ValueWheel(
            key: const ValueKey('wheel-period'),
            semanticLabel: 'Period length',
            rows: 3,
            value: answers.periodLength,
            initial: 5,
            min: 1,
            max: 14,
            format: (v) => v == 1 ? '1 day' : '$v days',
            onChanged: (v) =>
                onChanged(answers.copyWith(periodLength: () => v)),
          ),
          pills: [
            ItemPill(
              key: const ValueKey('unsure-period'),
              label: 'Not sure',
              symbol: 'not_sure',
              exclusive: true,
              selected: answers.periodLength == null,
              onTap: () =>
                  onChanged(answers.copyWith(periodLength: () => null)),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        _NumberCard(
          symbol: 'profile',
          title: 'Which year were you born?',
          help: 'Age changes cycles',
          wheel: ValueWheel(
            key: const ValueKey('wheel-year'),
            semanticLabel: 'Birth year',
            rows: 3,
            value: answers.birthYear,
            initial: thisYear - 28,
            min: 1920,
            max: thisYear,
            onChanged: (v) => onChanged(answers.copyWith(birthYear: () => v)),
          ),
          pills: [
            ItemPill(
              label: 'Rather not say',
              symbol: 'prefer_not_to_say',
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

/// A question on the left, its wheel on the right. Under one another once the
/// words are large.
class _NumberCard extends StatelessWidget {
  const _NumberCard({
    required this.symbol,
    required this.title,
    required this.help,
    required this.wheel,
    required this.pills,
    this.more,
  });

  final String symbol;
  final String title;
  final String help;
  final Widget wheel;
  final List<Widget> pills;

  /// What a choice in this card asks next.
  final Widget? more;

  @override
  Widget build(BuildContext context) {
    final question = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          style: AppTextStyles.body(
            fontSize: 16,
            height: 1.25,
            letterSpacing: -0.2,
            fontWeight: FontWeight.w600,
          ).copyWith(color: context.inkColor),
        ),
        const SizedBox(height: AppSpacing.xxs),
        Text(
          help,
          style: AppTextStyles.body(
            fontSize: 13,
            height: 1.35,
          ).copyWith(color: context.mutedColor),
        ),
      ],
    );
    final answers = Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.xs,
      children: pills,
    );
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: LayoutBuilder(
        builder: (context, box) {
          final large = MediaQuery.textScalerOf(context).scale(10) > 13;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (large || box.maxWidth < 280) ...[
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: AppSymbol(symbol, size: 40),
                ),
                const SizedBox(height: AppSpacing.sm),
                question,
                const SizedBox(height: AppSpacing.md),
                wheel,
                const SizedBox(height: AppSpacing.md),
                answers,
              ] else
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              AppSymbol(symbol, size: 40),
                              const SizedBox(width: AppSpacing.md),
                              Expanded(child: question),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.md),
                          answers,
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.md),
                    SizedBox(width: 112, child: wheel),
                  ],
                ),
              if (more != null) ...[
                const SizedBox(height: AppSpacing.sm),
                more!,
              ],
            ],
          );
        },
      ),
    );
  }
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
        : 'Hormonal methods change what can be estimated.',
    children: [
      Center(
        child: ItemPill(
          label: 'None, or rather not say',
          symbol: 'none',
          exclusive: true,
          selected: answers.method == BirthControlMethod.none,
          onTap: () =>
              onChanged(answers.copyWith(method: BirthControlMethod.none)),
        ),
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
                            symbol: _methodSymbol(method),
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
                              symbol: _methodSymbol(method),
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

String _methodSymbol(BirthControlMethod method) => switch (method) {
  BirthControlMethod.pill || BirthControlMethod.progestinPill => 'pill_pack',
  BirthControlMethod.patch => 'patch',
  BirthControlMethod.ring => 'vaginal_ring',
  BirthControlMethod.iud => 'hormonal_iud',
  BirthControlMethod.copperIud => 'copper_iud',
  BirthControlMethod.implant => 'implant',
  BirthControlMethod.injection => 'injection',
  BirthControlMethod.condom => 'condom',
  BirthControlMethod.naturalFam => 'fertility_awareness',
  BirthControlMethod.other => 'other',
  BirthControlMethod.none => 'none',
};

/// What makes a usual estimate wrong or too narrow: a condition, or a recent
/// pregnancy and about when it was.
class SituationPage extends ConsumerStatefulWidget {
  const SituationPage({
    super.key,
    required this.answers,
    required this.onChanged,
  });

  final OnboardingAnswers answers;
  final AnswersChanged onChanged;

  @override
  ConsumerState<SituationPage> createState() => _SituationPageState();
}

class _SituationPageState extends ConsumerState<SituationPage> {
  final _when = GlobalKey();

  /// One recent pregnancy at a time; the chosen one can be taken back.
  void _recent(RecentPregnancy kind) {
    final answers = widget.answers;
    final chosen = kind != answers.recent;
    widget.onChanged(
      answers.copyWith(
        recent: chosen ? kind : RecentPregnancy.none,
        recentDate: () => null,
        periodsReturned: false,
      ),
    );
    if (!chosen) return;
    // The date is asked further down: bring it into sight.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final at = _when.currentContext;
      if (at == null || !mounted) return;
      Scrollable.ensureVisible(
        at,
        duration: Motion.of(context)(AppDurations.modal),
        curve: AppCurves.inOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final SituationPage(:answers, :onChanged) = widget;
    final today = ref.watch(todayProvider);
    return OnboardingPage(
      title: 'Does any of this apply?',
      subtitle: 'It changes what an estimate can say.',
      children: [
        ChoiceGrid(
          children: [
            PictureChoice(
              title: 'PMOS (also called PCOS)',
              subtitle: 'Cycles can be long or skip',
              symbol: 'condition_pcos',
              exclusive: false,
              selected: answers.pcos,
              onTap: () => onChanged(answers.copyWith(pcos: !answers.pcos)),
            ),
            // Already the goal otherwise.
            if (answers.goal != TrackingGoal.perimenopause)
              PictureChoice(
                title: 'Perimenopause',
                subtitle: 'A missed period is not called late',
                symbol: 'goal_perimenopause',
                exclusive: false,
                selected: answers.perimenopause,
                onTap: () => onChanged(
                  answers.copyWith(perimenopause: !answers.perimenopause),
                ),
              ),
            PictureChoice(
              title: 'I gave birth',
              subtitle: 'Or I am breastfeeding',
              symbol: 'goal_postpartum',
              exclusive: false,
              selected: answers.recent == RecentPregnancy.birth,
              onTap: () => _recent(RecentPregnancy.birth),
            ),
            PictureChoice(
              title: 'A pregnancy ended',
              subtitle: 'Estimates wait for your periods',
              symbol: 'self_care',
              exclusive: false,
              selected: answers.recent == RecentPregnancy.ended,
              onTap: () => _recent(RecentPregnancy.ended),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        PictureChoice(
          title: 'None of these',
          symbol: 'none',
          wide: true,
          selected: !answers.hasSituation,
          onTap: () => onChanged(answers.withoutSituation()),
        ),
        if (answers.recent != RecentPregnancy.none) ...[
          const SizedBox(height: AppSpacing.xl),
          _Question(
            key: _when,
            'About when was that?',
            help:
                'A rough day is enough. Estimates wait until your periods '
                'return.',
          ),
          const SizedBox(height: AppSpacing.md),
          _DayPicker(
            selected: answers.recentDate,
            first: DateTime(today.year - 3, today.month, today.day),
            last: today,
            opensOn: today,
            onSelected: (day) => onChanged(
              answers.copyWith(recentDate: () => day, periodsReturned: false),
            ),
          ),
          if (answers.bleedsToAskAbout case final bleeds
              when bleeds.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xl),
            PeriodsReturnedQuestion(
              starts: bleeds,
              birth: answers.recent == RecentPregnancy.birth,
              returned: answers.periodsReturned,
              onChanged: (returned) =>
                  onChanged(answers.copyWith(periodsReturned: returned)),
            ),
          ],
        ],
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
    return OnboardingPage(
      title: 'Shall we remind you?',
      subtitle: 'Choose any. Times can be changed later.',
      children: [
        ChoiceGrid(
          children: [
            if (answers.policy.phases)
              PictureChoice(
                title: 'Before my period',
                subtitle: 'Two days ahead of the estimate',
                symbol: 'period_coming',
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
                symbol: 'pill_pack',
                exclusive: false,
                selected: pill,
                onTap: () => _set(context, ref, !pill, (
                  period: period,
                  pill: !pill,
                  checkIn: checkIn,
                )),
              ),
            PictureChoice(
              title: 'A daily check-in',
              subtitle: 'One quiet nudge in the evening',
              symbol: 'log',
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
        const SizedBox(height: AppSpacing.xxl),
        const _PrivacyChoices(),
      ],
    );
  }
}

/// Who else can see it. Set on the phone as it is chosen.
class _PrivacyChoices extends ConsumerWidget {
  const _PrivacyChoices();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reminders =
        ref.watch(reminderSettingsProvider).valueOrNull ??
        const ReminderSettings();
    final discreet = reminders.privacy != ReminderPrivacy.full;
    final locked = ref.watch(lockStatusProvider).valueOrNull?.enabled ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _Question(
          'Who else sees your phone?',
          help: 'What you log stays on it unless you share it.',
        ),
        const SizedBox(height: AppSpacing.lg),
        ChoiceGrid(
          children: [
            PictureChoice(
              title: 'Discreet notifications',
              subtitle: 'They say “You have a reminder.” and nothing more.',
              symbol: 'prefer_not_to_say',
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
              symbol: 'privacy_lock',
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

/// A second question on a page, smaller than the page's own.
class _Question extends StatelessWidget {
  const _Question(this.text, {super.key, required this.help});
  final String text;
  final String help;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Semantics(
        header: true,
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: AppTextStyles.body(
            fontSize: 20,
            height: 1.25,
            letterSpacing: -0.4,
            fontWeight: FontWeight.w700,
          ).copyWith(color: context.inkColor),
        ),
      ),
      const SizedBox(height: AppSpacing.xs),
      _Note(help),
    ],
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
