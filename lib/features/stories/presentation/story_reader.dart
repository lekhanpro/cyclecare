import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/services/haptics.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../education/domain/article_library.dart';
import '../../education/education_screen.dart' show ArticleReaderScreen;
import '../application/stories_provider.dart';
import '../domain/story.dart';
import 'story_art.dart';

/// Opens [story] over the whole screen and marks it read for today.
Future<void> openStory(BuildContext context, WidgetRef ref, Story story) {
  ref.read(storiesReadProvider.notifier).markRead(story.id);
  return Navigator.of(
    context,
    rootNavigator: true,
  ).push(_StoryRoute(StoryReader(story: story)));
}

/// Rises over the page, which stays in sight behind it while it is pulled down.
///
/// Once fully up and not pulled, the reader covers everything: the page behind
/// is not drawn at all (its glass would cost a backdrop read every frame for
/// pixels nobody sees). The first pull uncovers it again.
class _StoryRoute extends PageRoute<void> {
  _StoryRoute(this.child);

  final Widget child;

  bool _pulled = false;

  /// The reader is pulled away from the top, or back to it.
  void setPulled(bool pulled) {
    if (_pulled == pulled) return;
    _pulled = pulled;
    void apply() {
      if (overlayEntries.isEmpty || !isActive) return;
      final cover = opaque && (animation?.isCompleted ?? false);
      if (overlayEntries.first.opaque != cover) {
        overlayEntries.first.opaque = cover;
      }
    }

    // The overlay is rebuilt by this: never in the middle of a build.
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) => apply());
    } else {
      apply();
    }
  }

  bool get _reduced {
    final context = navigator?.context;
    return context != null && Motion.of(context).reduced;
  }

  /// Read when the rise has finished: covering unless already pulled.
  @override
  bool get opaque => !_pulled;
  @override
  Color? get barrierColor => null;
  @override
  String? get barrierLabel => null;
  @override
  bool get maintainState => true;
  @override
  Duration get transitionDuration => const Duration(milliseconds: 380);
  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 260);

  @override
  Simulation? createSimulation({required bool forward}) => _reduced
      ? null
      : AppSprings.route(forward: forward, controller: controller);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => Semantics(scopesRoute: true, explicitChildNodes: true, child: child);

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => Motion.of(context).reduced
      ? FadeTransition(opacity: animation, child: child)
      : SlideTransition(
          position: animation.drive(
            Tween(begin: const Offset(0, 1), end: Offset.zero),
          ),
          child: child,
        );
}

/// Short pages, one at a time. A tap on the right goes on, on the left goes
/// back, and a pull down closes. Nothing moves on by itself.
class StoryReader extends ConsumerStatefulWidget {
  const StoryReader({super.key, required this.story});

  final Story story;

  @override
  ConsumerState<StoryReader> createState() => _StoryReaderState();
}

class _StoryReaderState extends ConsumerState<StoryReader>
    with SingleTickerProviderStateMixin {
  /// How far the page has been pulled down, in points.
  late final SpringValue _pull = SpringValue(vsync: this, tolerance: 0.5)
    ..addListener(_pulled);
  late final _scroll = _PullScrollController(
    pull: _pullBy,
    isPulled: () => _pull.value > 0,
    release: _release,
  );
  int _page = 0;

  /// The finger's last movement on the words was upward.
  bool _goingUp = false;

  List<StoryPage> get _pages => widget.story.pages;
  bool get _last => _page == _pages.length - 1;

  @override
  void dispose() {
    _pull.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _pulled() {
    final route = ModalRoute.of(context);
    if (route is _StoryRoute) route.setPulled(_pull.value > 0);
  }

  /// A finger movement on the words, downward positive. A pull at the top
  /// moves the page down; moving back up takes the pull back before the
  /// words scroll. Returns what is left for the words.
  double _pullBy(double delta, {required bool atTop}) {
    if (delta != 0) _goingUp = delta < 0;
    final pull = _pull.value;
    if (delta > 0 && (pull > 0 || atTop)) {
      _pull.jumpTo((pull + delta).clamp(0, 600));
      return 0;
    }
    if (delta < 0 && pull > 0) {
      final spent = -delta < pull ? -delta : pull;
      _pull.jumpTo(pull - spent);
      return delta + spent;
    }
    return delta;
  }

  /// The finger lifted while pulled, at [speed] points per second, downward
  /// positive. Closes on a long pull or a flick down, never while moving up.
  void _release(double speed) {
    if (!mounted || _pull.value <= 0) return;
    final up = _goingUp || speed < -100;
    if (!up && (_pull.value > 120 || speed > 700)) {
      _close();
    } else if (Motion.of(context).reduced) {
      _pull.jumpTo(0);
    } else {
      _pull.animateTo(0, AppSprings.snap);
    }
  }

  void _close() => Navigator.of(context).maybePop();

  void _go(int by) {
    final next = _page + by;
    if (next < 0) return;
    if (next >= _pages.length) {
      _close();
      return;
    }
    Haptics.selection();
    setState(() => _page = next);
    // Each page starts at its own top, with its heading in sight.
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _tap(TapUpDetails details, double width) {
    final ltr = Directionality.of(context) == TextDirection.ltr;
    final start = details.localPosition.dx < width * 0.32;
    _go(start == ltr ? -1 : 1);
  }

  void _openMore() {
    final story = widget.story;
    final navigator = Navigator.of(context);
    final router = GoRouter.maybeOf(context);
    navigator.pop();
    if (story.articleId case final id?) {
      navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => ArticleReaderScreen(article: articleById(id)!),
        ),
      );
    } else if (story.route case final route?) {
      router?.push<void>(route);
    }
  }

  @override
  Widget build(BuildContext context) {
    final roles = widget.story.tone.of(context);
    final paper = Theme.of(
      context,
    ).scaffoldBackgroundColor.withValues(alpha: 1);
    final top = Color.alphaBlend(roles.wash.first, paper);
    final sheet = context.cardColor;
    final page = CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowRight): () => _go(1),
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () => _go(-1),
        const SingleActivator(LogicalKeyboardKey.escape): _close,
      },
      child: Focus(
        autofocus: true,
        child: Material(
          type: MaterialType.transparency,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                // The words' sheet runs on under a page pulled past its end.
                colors: [top, top, sheet, sheet],
                stops: const [0, 0.7, 0.7, 1],
              ),
            ),
            child: SafeArea(
              bottom: false,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      AppSpacing.sm,
                      AppSpacing.lg,
                      0,
                    ),
                    child: _Bars(
                      count: _pages.length,
                      page: _page,
                      color: roles.ink,
                    ),
                  ),
                  _head(roles),
                  Expanded(child: _content(roles)),
                  if (MediaQuery.accessibleNavigationOf(context)) _steps(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    return AnimatedBuilder(
      animation: _pull,
      child: page,
      builder: (context, child) {
        final pull = _pull.value;
        final radius = (pull * 0.35).clamp(0.0, AppRadii.sheet);
        return Transform.translate(
          offset: Offset(0, pull),
          child: Transform.scale(
            scale: 1 - (pull / 4000).clamp(0.0, 0.06),
            alignment: Alignment.topCenter,
            child: ClipRRect(
              clipBehavior: radius == 0 ? Clip.none : Clip.antiAlias,
              borderRadius: BorderRadius.circular(radius),
              child: child,
            ),
          ),
        );
      },
    );
  }

  Widget _head(ToneRoles roles) => Padding(
    padding: const EdgeInsets.fromLTRB(
      AppSpacing.xl,
      AppSpacing.xs,
      AppSpacing.md,
      0,
    ),
    child: Row(
      children: [
        Expanded(
          child: Text(
            widget.story.context ?? widget.story.eyebrow,
            style: AppTextStyles.body(
              fontSize: 14,
              height: 1.3,
              fontWeight: FontWeight.w600,
            ).copyWith(color: roles.ink),
          ),
        ),
        Pressable(
          key: const ValueKey('story-close'),
          onTap: _close,
          semanticLabel: 'Close',
          excludeChildSemantics: true,
          borderRadius: BorderRadius.circular(AppRadii.pill),
          child: SizedBox.square(
            dimension: AppLayout.minTouchTarget,
            child: Icon(AppIcons.close, size: 22, color: context.inkColor),
          ),
        ),
      ],
    ),
  );

  Widget _content(ToneRoles roles) => LayoutBuilder(
    builder: (context, constraints) {
      final height = constraints.maxHeight;
      final picture = (height * 0.46).clamp(150.0, 380.0);
      return GestureDetector(
        key: const ValueKey('story-page'),
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTapUp: (details) => _tap(details, constraints.maxWidth),
        child: SingleChildScrollView(
          controller: _scroll,
          physics: const AlwaysScrollableScrollPhysics(
            parent: ClampingScrollPhysics(),
          ),
          child: Stack(
            children: [
              SizedBox(
                height: picture,
                width: double.infinity,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: _overlap * 0.6),
                  child: StoryPicture(
                    art: widget.story.art,
                    tone: widget.story.tone,
                  ),
                ),
              ),
              // The words stand on a sheet laid over the foot of the picture.
              Container(
                margin: EdgeInsets.only(top: picture - _overlap),
                constraints: BoxConstraints(
                  minHeight: height - picture + _overlap,
                ),
                width: double.infinity,
                decoration: BoxDecoration(
                  color: context.cardColor,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(AppRadii.sheet),
                  ),
                ),
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.xxl,
                  AppSpacing.xxl + AppSpacing.xs,
                  AppSpacing.xxl,
                  AppSpacing.xxl + MediaQuery.viewPaddingOf(context).bottom,
                ),
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: AnimatedSwitcher(
                    duration: Motion.of(context)(AppDurations.normal),
                    switchInCurve: AppCurves.out,
                    layoutBuilder: (current, previous) => Stack(
                      alignment: Alignment.topCenter,
                      children: [...previous, ?current],
                    ),
                    child: _Words(
                      key: ValueKey(_page),
                      page: _pages[_page],
                      tone: widget.story.tone,
                      more: _last ? _moreLabel : null,
                      onMore: _openMore,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );

  static const double _overlap = 30;

  String? get _moreLabel {
    final story = widget.story;
    if (story.articleId != null) return 'Read the article';
    return switch (story.route) {
      null => null,
      '/pregnancy-help' => 'When to get help',
      _ => 'Open',
    };
  }

  /// Plain buttons for anyone who cannot use the sides of the screen.
  Widget _steps() => Padding(
    padding: EdgeInsets.fromLTRB(
      AppSpacing.md,
      AppSpacing.xs,
      AppSpacing.md,
      AppSpacing.xs + MediaQuery.viewPaddingOf(context).bottom,
    ),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        TextButton(
          onPressed: _page == 0 ? null : () => _go(-1),
          child: const Text('Back'),
        ),
        TextButton(
          onPressed: () => _go(1),
          child: Text(_last ? 'Done' : 'Next'),
        ),
      ],
    ),
  );
}

class _Bars extends StatelessWidget {
  const _Bars({required this.count, required this.page, required this.color});

  final int count;
  final int page;
  final Color color;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: 'Page ${page + 1} of $count',
    child: Row(
      children: [
        for (var i = 0; i < count; i++)
          Expanded(
            child: Padding(
              padding: EdgeInsetsDirectional.only(end: i == count - 1 ? 0 : 5),
              child: AnimatedContainer(
                duration: Motion.of(context)(AppDurations.normal),
                curve: AppCurves.out,
                height: 4,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: i <= page ? 0.85 : 0.2),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

class _Words extends StatelessWidget {
  const _Words({
    super.key,
    required this.page,
    required this.tone,
    required this.more,
    required this.onMore,
  });

  final StoryPage page;
  final AppTone tone;
  final String? more;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final roles = tone.of(context);
    final body = AppTextStyles.body(
      fontSize: 18,
      height: 1.45,
    ).copyWith(color: context.inkColor);
    final lines = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, text) in page.body.indexed)
          Padding(
            padding: EdgeInsets.only(top: i == 0 ? 0 : AppSpacing.md),
            child: Text(text, style: body),
          ),
        for (final (i, text) in page.points.indexed)
          Padding(
            padding: EdgeInsets.only(
              top: i == 0 && page.body.isEmpty ? 0 : AppSpacing.md,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: EdgeInsets.only(
                    top: MediaQuery.textScalerOf(context).scale(18) * 0.72 - 4,
                  ),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: roles.solid,
                      shape: BoxShape.circle,
                    ),
                    child: const SizedBox.square(dimension: 8),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(child: Text(text, style: body)),
              ],
            ),
          ),
      ],
    );
    return Semantics(
      container: true,
      liveRegion: true,
      explicitChildNodes: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              page.title,
              style: AppTextStyles.heading(
                fontSize: 28,
                height: 1.18,
                letterSpacing: -0.6,
              ).copyWith(color: context.inkColor),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          if (page.care)
            Container(
              padding: const EdgeInsets.all(AppSpacing.lg),
              decoration: BoxDecoration(
                color: roles.surface,
                borderRadius: BorderRadius.circular(AppRadii.control),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const AppSymbol('help_now', size: 40),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(child: lines),
                ],
              ),
            )
          else
            lines,
          if (more != null) ...[
            const SizedBox(height: AppSpacing.xxl),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: GlassButton(
                key: const ValueKey('story-more'),
                label: more!,
                kind: GlassButtonKind.tonal,
                onPressed: onMore,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Scrolls the words, and lets a pull on them move the page: down from the
/// top, and back up before the words scroll.
class _PullScrollController extends ScrollController {
  _PullScrollController({
    required this.pull,
    required this.isPulled,
    required this.release,
  });

  final double Function(double delta, {required bool atTop}) pull;
  final bool Function() isPulled;
  final ValueChanged<double> release;

  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) => _PullScrollPosition(
    owner: this,
    physics: physics,
    context: context,
    oldPosition: oldPosition,
  );
}

class _PullScrollPosition extends ScrollPositionWithSingleContext {
  _PullScrollPosition({
    required this.owner,
    required super.physics,
    required super.context,
    super.oldPosition,
  });

  final _PullScrollController owner;

  @override
  void applyUserOffset(double delta) {
    final rest = owner.pull(delta, atTop: pixels <= minScrollExtent);
    if (rest != 0) super.applyUserOffset(rest);
  }

  @override
  void goBallistic(double velocity) {
    if (owner.isPulled()) {
      // Scroll velocity points the other way from the finger's.
      owner.release(-velocity);
      super.goBallistic(0);
      return;
    }
    super.goBallistic(velocity);
  }
}
