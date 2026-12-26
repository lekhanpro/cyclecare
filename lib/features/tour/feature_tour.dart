import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/theme/cyclecare_theme.dart';
import '../../widgets/widgets.dart';
import '../../core/router/app_router.dart';
import 'contextual_tips.dart';

class FeatureTourStep {
  const FeatureTourStep(this.title, this.symbol, this.route, this.overview);
  final String title, symbol, route, overview;
}

const featureTourSteps = [
  FeatureTourStep(
    'Your cycle at a glance',
    'cycle_basics',
    '/home',
    'Where you are in your cycle and what may come next. Estimates are kept '
        'apart from what you recorded.',
  ),
  FeatureTourStep(
    'Your calendar',
    'goal_track_cycle',
    '/calendar',
    'Recorded periods and estimates, month by month. Tap a day to log or edit '
        'it.',
  ),
  FeatureTourStep(
    'Your daily log',
    'log',
    '/log',
    'Tap what fits today. It saves as you go, and anything can stay blank.',
  ),
  FeatureTourStep(
    'Patterns and reports',
    'insights',
    '/insights',
    'Your cycle history and the symptoms you logged. You choose what goes in a '
        'report before you share it.',
  ),
  FeatureTourStep(
    'Care',
    'self_care',
    '/pet',
    'Check in with yourself, breathe for a minute or find comfort ideas.',
  ),
  FeatureTourStep(
    'Reminders',
    'reminders',
    '/reminders',
    'Turn on only what helps. The text stays discreet unless you choose '
        'otherwise.',
  ),
  FeatureTourStep(
    'Your library',
    'library',
    '/education',
    'Articles that work offline, each with its sources.',
  ),
  FeatureTourStep(
    'Health and pain diary',
    'pain_diary',
    '/health',
    'Read about conditions or record pain. Questionnaires start a conversation. '
        'They are not diagnoses.',
  ),
  FeatureTourStep(
    'Sharing on your terms',
    'partner',
    '/partner',
    'You choose what a partner sees, look at it first, and can stop at any '
        'time.',
  ),
  FeatureTourStep(
    'Make it yours',
    'profile',
    '/settings',
    'Your goal, units, privacy and backup. Search finds any setting.',
  ),
];

enum FeatureTourStatus { notStarted, active, paused, completed }

class FeatureTourState {
  const FeatureTourState({
    this.status = FeatureTourStatus.notStarted,
    this.step = 0,
  });
  final FeatureTourStatus status;
  final int step;
  FeatureTourStep get current => featureTourSteps[step];
  Map<String, Object> toJson() => {
    'version': 1,
    'status': status.name,
    'step': step,
  };
  factory FeatureTourState.fromJson(Map<String, dynamic> json) {
    if (json['version'] != 1) return const FeatureTourState();
    final step = json['step'];
    if (step is! int || step < 0 || step >= featureTourSteps.length)
      return const FeatureTourState();
    final status = FeatureTourStatus.values
        .where((s) => s.name == json['status'])
        .firstOrNull;
    if (status == null) return const FeatureTourState();
    // Resuming is an explicit choice after a process restart.
    return FeatureTourState(
      status: status == FeatureTourStatus.active
          ? FeatureTourStatus.paused
          : status,
      step: step,
    );
  }
}

class FeatureTourController extends AsyncNotifier<FeatureTourState> {
  static const storageKey = 'cc.feature-tour.v1';
  Future<void> _queue = Future.value();

  @override
  Future<FeatureTourState> build() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(storageKey);
    if (raw == null) return const FeatureTourState();
    try {
      return FeatureTourState.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return const FeatureTourState();
    }
  }

  Future<void> _change(FeatureTourState Function(FeatureTourState) change) {
    final next = _queue.then((_) async {
      final previous = await future;
      final target = change(previous);
      final prefs = await SharedPreferences.getInstance();
      final saved = await prefs.setString(
        storageKey,
        jsonEncode(target.toJson()),
      );
      if (!saved) throw StateError('Tour progress could not be saved');
      state = AsyncData(target);
    });
    _queue = next.catchError((Object _) {});
    return next;
  }

  Future<void> start({bool replay = false}) => _change(
    (old) => FeatureTourState(
      status: FeatureTourStatus.active,
      step: replay || old.status == FeatureTourStatus.completed ? 0 : old.step,
    ),
  );
  Future<void> pause() => _change(
    (old) => FeatureTourState(status: FeatureTourStatus.paused, step: old.step),
  );
  Future<void> back() => _change(
    (old) => FeatureTourState(
      status: FeatureTourStatus.active,
      step: (old.step - 1).clamp(0, featureTourSteps.length - 1),
    ),
  );
  Future<void> next() => _change(
    (old) => old.step == featureTourSteps.length - 1
        ? FeatureTourState(status: FeatureTourStatus.completed, step: old.step)
        : FeatureTourState(
            status: FeatureTourStatus.active,
            step: old.step + 1,
          ),
  );
}

final featureTourProvider =
    AsyncNotifierProvider<FeatureTourController, FeatureTourState>(
      FeatureTourController.new,
    );

class FeatureTourScreen extends ConsumerStatefulWidget {
  const FeatureTourScreen({super.key});
  @override
  ConsumerState<FeatureTourScreen> createState() => _FeatureTourScreenState();
}

class _FeatureTourScreenState extends ConsumerState<FeatureTourScreen> {
  bool _busy = false;
  String? _error;
  Future<void> _begin({bool replay = false}) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(featureTourProvider.notifier).start(replay: replay);
      final state = ref.read(featureTourProvider).requireValue;
      if (mounted) context.go(state.current.route);
    } catch (_) {
      if (mounted)
        setState(
          () => _error = 'Could not save tour progress. Please try again.',
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tour = ref.watch(featureTourProvider);
    final state = tour.valueOrNull;
    final done = state?.status == FeatureTourStatus.completed;
    final started = state != null && state.step > 0 && !done;
    return GlassPageScaffold(
      title: 'Look around',
      onBack: Navigator.of(context).canPop() ? null : () => context.go('/home'),
      bottomBar: state == null
          ? null
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PrimaryButton(
                  label: done
                      ? 'Go again'
                      : started
                      ? 'Carry on at ${state.current.title}'
                      : 'Start',
                  loading: _busy,
                  onPressed: _busy ? null : () => _begin(),
                ),
                if (started)
                  TextButton(
                    onPressed: _busy ? null : () => _begin(replay: true),
                    child: const Text('Start from the beginning'),
                  ),
              ],
            ),
      children: [
        tour.when(
          loading: () => const SkeletonListRows(),
          error: (_, __) => ErrorRetryView(
            noteTitle: 'Could not open the tour',
            noteMessage: 'Nothing was changed. Try again.',
            retryLabel: 'Try again',
            onRetry: () => ref.invalidate(featureTourProvider),
          ),
          data: (tour) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Ten short stops. Leave and come back whenever you like.',
                style: AppTextStyles.body(
                  fontSize: 15,
                  height: 1.45,
                ).copyWith(color: context.mutedColor),
              ),
              const SizedBox(height: AppSpacing.lg),
              if (_error != null) ...[
                InfoBanner(
                  icon: AppIcons.error,
                  tone: AppColors.error,
                  message: _error!,
                ),
                const SizedBox(height: AppSpacing.md),
              ],
              GlassGroup(
                padding: EdgeInsets.zero,
                dividerInset: AppSpacing.lg + 40 + AppSpacing.md,
                children: [
                  for (final (i, step) in featureTourSteps.indexed)
                    ListRow(
                      symbol: step.symbol,
                      iconTileSize: 40,
                      verticalPadding: AppSpacing.sm,
                      title: step.title,
                      semanticValue: i < tour.step || done
                          ? 'Visited'
                          : 'Not visited yet',
                      trailing: i < tour.step || done
                          ? Icon(
                              AppIcons.checkCircle,
                              size: 20,
                              color: context.accent.text,
                            )
                          : null,
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Mount inside the app-lock boundary. It never writes health records or asks
/// for permissions; a tour progresses only after an explicit user action.
class FeatureTourHost extends ConsumerStatefulWidget {
  const FeatureTourHost({super.key, required this.router, required this.child});
  final GoRouter router;
  final Widget child;
  @override
  ConsumerState<FeatureTourHost> createState() => _FeatureTourHostState();
}

class _FeatureTourHostState extends ConsumerState<FeatureTourHost> {
  bool _busy = false;
  String? _error;
  @override
  void initState() {
    super.initState();
    widget.router.routerDelegate.addListener(_routeChanged);
  }

  @override
  void didUpdateWidget(FeatureTourHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.router != widget.router) {
      oldWidget.router.routerDelegate.removeListener(_routeChanged);
      widget.router.routerDelegate.addListener(_routeChanged);
    }
  }

  @override
  void dispose() {
    widget.router.routerDelegate.removeListener(_routeChanged);
    super.dispose();
  }

  /// The router can say so in the middle of a build, so this waits for its end.
  void _routeChanged() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  Future<void> _move({bool back = false, bool pause = false}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final control = ref.read(featureTourProvider.notifier);
      if (pause) {
        await control.pause();
      } else if (back) {
        await control.back();
      } else {
        await control.next();
      }
      if (!mounted) return;
      final next = ref.read(featureTourProvider).requireValue;
      if (!pause) {
        widget.router.go(
          next.status == FeatureTourStatus.completed
              ? '/home'
              : next.current.route,
        );
      }
    } catch (_) {
      if (mounted)
        setState(() => _error = 'Tour progress was not saved. Try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tour = ref.watch(featureTourProvider).valueOrNull;
    // The page on top, which the address leaves out when it was pushed.
    final path = topPathOf(widget.router);
    final active = tour?.status == FeatureTourStatus.active;
    final allowed = ![
      '/',
      '/landing',
      '/onboarding',
      '/mode-introduction',
      '/tour',
    ].contains(path);
    return Column(
      children: [
        Expanded(
          child: ContextualTipLayer(
            path: path,
            enabled: !active,
            child: widget.child,
          ),
        ),
        if (active && allowed && MediaQuery.viewInsetsOf(context).bottom == 0)
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * .4,
            ),
            child: SafeArea(
              top: false,
              child: Material(
                type: MaterialType.transparency,
                child: Semantics(
                  container: true,
                  explicitChildNodes: true,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      AppSpacing.sm,
                      AppSpacing.lg,
                      AppSpacing.md,
                    ),
                    child: _stop(context, tour!),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  /// What this page is for, and the way on. Under the page, never over it.
  Widget _stop(BuildContext context, FeatureTourState tour) {
    final last = tour.step == featureTourSteps.length - 1;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Large words scroll. The way on stays in sight.
        Flexible(
          child: SingleChildScrollView(
            child: Semantics(
              container: true,
              liveRegion: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    tour.current.title,
                    style: AppTextStyles.body(
                      fontSize: 16,
                      height: 1.3,
                      fontWeight: FontWeight.w600,
                    ).copyWith(color: context.inkColor),
                  ),
                  Text(
                    tour.current.overview,
                    style: AppTextStyles.body(
                      fontSize: 14,
                      height: 1.4,
                    ).copyWith(color: context.mutedColor),
                  ),
                  if (_error != null)
                    Text(
                      _error!,
                      style: AppTextStyles.body(fontSize: 14, height: 1.4)
                          .copyWith(
                            color: AccentRoles.dangerText(
                              Theme.of(context).brightness,
                            ),
                          ),
                    ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            TextButton(
              onPressed: _busy ? null : () => _move(pause: true),
              child: const Text('Pause tour'),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (tour.step > 0)
                  TextButton(
                    onPressed: _busy ? null : () => _move(back: true),
                    child: const Text('Back'),
                  ),
                const SizedBox(width: AppSpacing.sm),
                GlassButton(
                  label: last ? 'Finish' : 'Next',
                  onPressed: _busy ? null : () => _move(),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}
