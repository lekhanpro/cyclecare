import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/router/app_router.dart';
import '../../core/services/haptics.dart';
import '../../core/theme/cyclecare_theme.dart';
import '../../widgets/widgets.dart';
import '../pet/pet_models.dart';
import 'onboarding_answers.dart';
import 'onboarding_finish.dart';
import 'onboarding_pages.dart';
import 'onboarding_result.dart';

// ─────────────────────────────────────────────────────────────────────────────
// First run
//
// One question a page, every one of them skippable, ending on the first
// estimate. A pregnancy asks for a due date instead of cycle dates. Nothing is
// saved until the last button, and an unanswered question stays unanswered:
// it is never filled in with a guess the person did not see.
// ─────────────────────────────────────────────────────────────────────────────

enum _Step {
  goal,
  dueDate,
  periods,
  cycleLength,
  periodLength,
  method,
  recent,
  recentDate,
  conditions,
  birthYear,
  reminders,
  privacy,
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

  List<_Step> get _steps => [
    _Step.goal,
    if (_answers.isPregnant)
      _Step.dueDate
    else ...[
      _Step.periods,
      _Step.cycleLength,
      _Step.periodLength,
      _Step.method,
      _Step.recent,
      if (_answers.recent != RecentPregnancy.none) _Step.recentDate,
      _Step.conditions,
      _Step.birthYear,
    ],
    _Step.reminders,
    _Step.privacy,
    _Step.companion,
    _Step.result,
  ];

  _Step get _step => _steps[_index];

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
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
      case _Step.cycleLength:
        _set(
          _answers.copyWith(
            cycleLength: () => null,
            varies: blank.varies,
            predict: blank.predict,
          ),
        );
      case _Step.periodLength:
        _set(_answers.copyWith(periodLength: () => null));
      case _Step.method:
        _set(_answers.copyWith(method: blank.method));
      case _Step.recent:
        _set(_answers.copyWith(recent: blank.recent, recentDate: () => null));
      case _Step.recentDate:
        _set(_answers.copyWith(recentDate: () => null));
      case _Step.conditions:
        _set(
          _answers.copyWith(
            pcos: blank.pcos,
            perimenopause: blank.perimenopause,
          ),
        );
      case _Step.birthYear:
        _set(_answers.copyWith(birthYear: () => null));
      case _Step.reminders:
        _reminders = (period: false, pill: false, checkIn: false);
      case _Step.companion:
        _companion = null;
      // Privacy is set on the phone as it is chosen, not on finishing.
      case _Step.goal || _Step.privacy || _Step.result:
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
    _Step.cycleLength => CycleLengthPage(answers: _answers, onChanged: _set),
    _Step.periodLength => PeriodLengthPage(answers: _answers, onChanged: _set),
    _Step.method => MethodPage(answers: _answers, onChanged: _set),
    _Step.recent => RecentPregnancyPage(answers: _answers, onChanged: _set),
    _Step.recentDate => RecentDatePage(answers: _answers, onChanged: _set),
    _Step.conditions => ConditionsPage(answers: _answers, onChanged: _set),
    _Step.birthYear => BirthYearPage(answers: _answers, onChanged: _set),
    _Step.reminders => RemindersPage(
      answers: _answers,
      reminders: _reminders,
      onReminders: (next) => setState(() => _reminders = next),
    ),
    _Step.privacy => const PrivacyPage(),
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
    final answered = _step != _Step.goal || _answers.goal != null;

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
