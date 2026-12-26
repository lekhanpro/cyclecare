import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../core/services/haptics.dart';
import '../../core/theme/cyclecare_theme.dart';
import '../../core/utils/calendar_day.dart';
import '../../widgets/widgets.dart';
import '../pet/pet_models.dart';
import '../tracking/application/cycle_tracker_controller.dart';
import 'onboarding_answers.dart';
import 'onboarding_finish.dart';
import 'onboarding_pages.dart';
import 'onboarding_result.dart';

// ─────────────────────────────────────────────────────────────────────────────
// First run
//
// Eight pages at most, every one of them skippable, ending on the first
// estimate. A pregnancy asks for a due date instead of cycle dates, and first
// period mode only for dates. No answer is saved until the last button (a file
// brought in on the way is, by its own button), and an unanswered question stays unanswered:
// it is never filled in with a guess the person did not see.
// ─────────────────────────────────────────────────────────────────────────────

enum _Step {
  goal,
  dueDate,
  periods,
  numbers,
  method,
  situation,
  reminders,
  companion,
  result,
}

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _pages = PageController();
  var _answers = const OnboardingAnswers();
  var _reminders = (period: false, pill: false, checkIn: false);

  /// Someone is there to begin with; null is "No companion, thanks".
  PetType? _companion = PetType.bunny;
  int _index = 0;
  bool _saving = false;
  bool _built = false;

  List<_Step> get _steps => [
    _Step.goal,
    if (_answers.isPregnant)
      _Step.dueDate
    else if (_answers.firstPeriods)
      _Step.periods
    else ...[
      _Step.periods,
      _Step.numbers,
      _Step.method,
      _Step.situation,
    ],
    _Step.reminders,
    _Step.companion,
    _Step.result,
  ];

  _Step get _step => _steps[_index];

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    // Periods can already be there: brought in from a file on the periods page,
    // or saved by a finish that stopped half way.
    ref.listenManual(cycleTrackerControllerProvider, (_, next) {
      final periods = next.valueOrNull?.periods;
      if (periods == null) return;
      final recorded = {for (final p in periods) calendarDay(p.startDate)};
      if (recorded.isEmpty && _answers.recorded.isEmpty) return;
      // Whether bleeds after a pregnancy were periods was answered for the
      // ones that were there.
      final same =
          recorded.length == _answers.recorded.length &&
          recorded.containsAll(_answers.recorded);
      void take() => _answers = _answers.copyWith(
        recorded: recorded,
        periodsReturned: same ? null : false,
      );
      _built ? setState(take) : take();
    }, fireImmediately: true);
    _built = true;
  }

  void _set(OnboardingAnswers next) => setState(() => _answers = next);

  void _goTo(int index) {
    FocusScope.of(context).unfocus();
    Haptics.selection();
    setState(() => _index = index);
    final motion = Motion.of(context);
    if (motion.reduced) {
      _pages.jumpToPage(index);
    } else {
      _pages.animateToPage(
        index,
        duration: AppDurations.modal,
        curve: AppCurves.inOut,
      );
    }
  }

  void _next() {
    if (_saving) return;
    if (_step == _Step.result) {
      _finish();
    } else {
      _goTo(_index + 1);
    }
  }

  void _back() {
    if (_saving) return;
    if (_index == 0) {
      context.go(AppRoutes.landing);
    } else {
      _goTo(_index - 1);
    }
  }

  /// Leaves the question open. An answer already given on this page is dropped,
  /// so "Skip" never saves something the person decided against.
  void _skip() {
    const blank = OnboardingAnswers();
    switch (_step) {
      case _Step.dueDate:
        _set(_answers.copyWith(dueDate: () => null));
      case _Step.periods:
        _set(_answers.copyWith(periodStarts: const {}));
      case _Step.numbers:
        _set(
          _answers.copyWith(
            cycleLength: () => null,
            periodLength: () => null,
            birthYear: () => null,
            varies: blank.varies,
            predict: blank.predict,
          ),
        );
      case _Step.method:
        _set(_answers.copyWith(method: blank.method));
      case _Step.situation:
        _set(_answers.withoutSituation());
      // The privacy choices on the same page are kept: they are set on the phone
      // as they are made, not on finishing.
      case _Step.reminders:
        _reminders = (period: false, pill: false, checkIn: false);
      case _Step.companion:
        _companion = null;
      case _Step.goal || _Step.result:
        break;
    }
    _next();
  }

  Future<void> _finish() async {
    setState(() => _saving = true);
    // Saving the last answer moves the router on, which disposes this screen
    // while the final writes are still running.
    final container = ProviderScope.containerOf(context, listen: false);
    final policy = _answers.policy;
    try {
      await finishOnboarding(
        container,
        _answers,
        // An answer given before a later page paused estimates must not leave
        // a reminder behind that can never arrive.
        reminders: (
          period: _reminders.period && policy.phases,
          pill: _reminders.pill && _answers.method.isDailyPill,
          checkIn: _reminders.checkIn,
        ),
        companion: _companion,
      );
      if (!mounted) return;
      Haptics.celebrate();
      context.go(AppRoutes.home);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      showAppToast(
        context,
        message: 'Could not save your answers. Please try again.',
        kind: ToastKind.error,
      );
    }
  }

  Widget _page(_Step step) => switch (step) {
    _Step.goal => GoalPage(answers: _answers, onChanged: _set),
    _Step.dueDate => DueDatePage(answers: _answers, onChanged: _set),
    _Step.periods => PeriodsPage(answers: _answers, onChanged: _set),
    _Step.numbers => NumbersPage(answers: _answers, onChanged: _set),
    _Step.method => MethodPage(answers: _answers, onChanged: _set),
    _Step.situation => SituationPage(answers: _answers, onChanged: _set),
    _Step.reminders => RemindersPage(
      answers: _answers,
      reminders: _reminders,
      onReminders: (next) => setState(() => _reminders = next),
    ),
    _Step.companion => CompanionPage(
      selected: _companion,
      none: _companion == null,
      onChanged: (type) => setState(() {
        _companion = type;
      }),
    ),
    _Step.result => ResultPage(answers: _answers),
  };

  @override
  Widget build(BuildContext context) {
    final steps = _steps;
    final last = _step == _Step.result;
    // The goal shapes every later page, so it is answered or skipped, never
    // passed over by accident.
    // A birth needs a rough day: the year of after-birth tools and warning
    // signs is counted from it, and it is never filled in with a guess.
    final answered = switch (_step) {
      _Step.goal => _answers.goal != null,
      _Step.situation =>
        _answers.recent != RecentPregnancy.birth || _answers.recentDate != null,
      _ => true,
    };

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        body: PhaseBackdrop(
          colors: AppColors.menstrualGradient,
          child: SafeArea(
            child: Column(
              children: [
                _Header(
                  step: _index + 1,
                  total: steps.length,
                  onBack: _saving ? null : _back,
                  onSkip: last || _saving ? null : _skip,
                ),
                Expanded(
                  child: PageView(
                    controller: _pages,
                    physics: const NeverScrollableScrollPhysics(),
                    children: [
                      for (final (i, step) in steps.indexed)
                        // Pages kept beside the current one stay out of the
                        // way of screen readers and the keyboard.
                        ExcludeFocus(
                          key: ValueKey(step),
                          excluding: i != _index,
                          child: ExcludeSemantics(
                            excluding: i != _index,
                            child: _page(step),
                          ),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.xxl,
                    AppSpacing.sm,
                    AppSpacing.xxl,
                    AppSpacing.lg,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: PrimaryButton(
                      label: last ? 'Open CycleCare' : 'Continue',
                      loading: _saving,
                      onPressed: answered ? _next : null,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.step,
    required this.total,
    required this.onBack,
    required this.onSkip,
  });

  final int step;
  final int total;
  final VoidCallback? onBack;
  final VoidCallback? onSkip;

  @override
  Widget build(BuildContext context) {
    final motion = Motion.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs,
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Back',
            onPressed: onBack,
            icon: const Icon(AppIcons.back),
          ),
          Expanded(
            child: Semantics(
              container: true,
              liveRegion: true,
              label: 'Step $step of $total',
              child: ExcludeSemantics(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadii.pill),
                    child: SizedBox(
                      height: 6,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          ColoredBox(
                            color: context.accentColor.withValues(
                              alpha: context.isDark ? 0.24 : 0.16,
                            ),
                          ),
                          TweenAnimationBuilder<double>(
                            tween: Tween(end: step / total),
                            duration: motion(AppDurations.modal),
                            curve: AppCurves.out,
                            builder: (context, value, bar) => Transform.scale(
                              scaleX: value,
                              alignment: AlignmentDirectional.centerStart
                                  .resolve(Directionality.of(context)),
                              child: bar,
                            ),
                            child: ColoredBox(color: context.accentColor),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          // Keeps its space on the last page so the bar does not jump.
          Visibility(
            visible: onSkip != null,
            maintainSize: true,
            maintainAnimation: true,
            maintainState: true,
            child: TextButton(onPressed: onSkip, child: const Text('Skip')),
          ),
        ],
      ),
    );
  }
}
