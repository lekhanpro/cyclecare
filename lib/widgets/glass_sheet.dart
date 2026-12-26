import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_icons.dart';
import '../core/theme/app_motion.dart';
import '../core/theme/app_springs.dart';
import '../core/theme/app_text_styles.dart';
import '../core/theme/app_tokens.dart';
import '../core/theme/phase_colors.dart';
import 'glass.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Sheets
//
// A sheet rises on a spring and stays attached to the finger that pulls it: by
// its handle, its title, or its content once that is scrolled to the top. Let
// go and it carries on at the speed it was moving, either shut or back up.
//
// Where the content is long the sheet has two stops: tall, and about half the
// screen, where the page behind it stays bright. Drag between them, or tap the
// handle. Ask for `startsHalf` to open it there. A sheet with a pinned action has
// one stop, or the action would be below the edge.
//
// `showModalBottomSheet` cannot do this: its curve is a private constant, so a
// flick would stop and start again.
//
// `showAppSheet` in app_feedback.dart is the usual way in. Use [SheetScaffold]
// directly with [showGlassSheet] for a sheet with a pinned action.
// ─────────────────────────────────────────────────────────────────────────────

/// Opens [builder] as a glass sheet. It should return a [SheetScaffold].
///
/// It opens in the nearest navigator, so a callback holding the page's own
/// context can still pop it. Inside the main shell that puts it below the tab
/// bar, which is why the shell watches [GlassSheetRoute.openSheets] and slides
/// the bar away.
Future<T?> showGlassSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) {
  final navigator = Navigator.of(context);
  return navigator.push(
    GlassSheetRoute<T>(
      builder: builder,
      themes: InheritedTheme.capture(from: context, to: navigator.context),
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: AppColors.ink.withValues(
        alpha: context.isDark ? 0.56 : 0.28,
      ),
      reduced: Motion.of(context).reduced,
    ),
  );
}

class GlassSheetRoute<T> extends PopupRoute<T> {
  GlassSheetRoute({
    required this.builder,
    required this.barrierLabel,
    required this.barrierColor,
    required this.reduced,
    this.themes,
  });

  final WidgetBuilder builder;
  final CapturedThemes? themes;
  final bool reduced;

  @override
  final String barrierLabel;

  @override
  final Color barrierColor;

  @override
  bool get barrierDismissible => true;

  @override
  Duration get transitionDuration => Duration(milliseconds: reduced ? 1 : 420);

  @override
  Duration get reverseTransitionDuration =>
      Duration(milliseconds: reduced ? 1 : 300);

  static final ValueNotifier<int> _open = ValueNotifier<int>(0);

  /// How many glass sheets are open.
  static ValueListenable<int> get openSheets => _open;
  bool _counted = false;

  void _count(bool open) {
    if (_counted == open) return;
    _counted = open;
    // A route can be disposed while the tree is locked, so listeners hear about
    // it just after.
    scheduleMicrotask(() => _open.value += open ? 1 : -1);
  }

  @override
  void install() {
    super.install();
    _count(true);
  }

  @override
  bool didPop(T? result) {
    _count(false);
    return super.didPop(result);
  }

  @override
  void dispose() {
    _count(false);
    super.dispose();
  }

  /// Speed of the drag that just ended, in ways from shut to open per second.
  double _flick = 0;

  /// True while the sheet is anywhere but fully open.
  bool get isPulled => (controller?.value ?? 1) < 1;

  /// How far it is open, 0 shut to 1 fully open.
  double get openness => controller?.value ?? 1;

  @override
  Simulation? createSimulation({required bool forward}) {
    if (reduced) return null;
    final speed = _flick;
    _flick = 0;
    return AppSprings.route(
      forward: forward,
      controller: controller,
      speed: speed,
    );
  }

  /// Where the lower stop is, on the way from shut (0) to open (1). Null while
  /// the sheet has only one, which its content decides.
  double? get half => _half;
  double? _half;

  /// The stop the sheet lies at or is on its way to.
  double _stop = 1;

  /// True when the sheet lies at its lower stop.
  bool get isHalf => _half != null && _stop == _half;

  /// Sets or removes the lower stop. A sheet lying there moves with it.
  void setHalf(double? value) {
    if (_half == value) return;
    final wasHalf = isHalf;
    _half = value;
    if (wasHalf) moveTo(value ?? 1);
  }

  /// Springs to [stop], keeping its speed.
  void moveTo(double stop, {double speed = 0}) {
    final c = controller;
    if (c == null || !isActive) return;
    _stop = stop;
    if (reduced) {
      c.value = stop;
      return;
    }
    c.animateWith(
      SpringSimulation(
        AppSprings.sheetIn,
        c.value,
        stop,
        speed == 0 && c.isAnimating ? c.velocity : speed,
        tolerance: const Tolerance(distance: 0.0005, velocity: 0.01),
        snapToEnd: true,
      ),
    );
  }

  /// How dark the page behind is: bright at the lower stop, veiled at the upper.
  double _veil(double at) {
    final half = _half;
    if (half == null) return Curves.ease.transform(at.clamp(0.0, 1.0));
    return at <= half
        ? 0.2 * (at / half).clamp(0.0, 1.0)
        : 0.2 + 0.8 * ((at - half) / (1 - half)).clamp(0.0, 1.0);
  }

  @override
  Widget buildModalBarrier() => AnimatedModalBarrier(
    color: animation!.drive(_VeilColor(this)),
    dismissible: barrierDismissible,
    semanticsLabel: barrierLabel,
    barrierSemanticsDismissible: semanticsDismissible,
  );

  /// Moves the sheet down by [fraction] of its way.
  void pull(double fraction) {
    final c = controller;
    if (c == null || !isActive) return;
    c.value = (c.value - fraction).clamp(0.0, 1.0);
  }

  /// Lets go at [speed] ways per second, downward positive. With one stop it
  /// shuts on a flick or past 40 percent; with two it goes to the stop it was
  /// heading for.
  void release(double speed) {
    final c = controller;
    final navigator = this.navigator;
    if (c == null || navigator == null || !isCurrent) return;
    final half = _half;
    final heading = c.value - speed * 0.25;
    final shut = half == null
        ? speed > 1.4 || (speed > -0.5 && c.value < 0.6)
        : heading < half / 2;
    final back = half != null && heading < (half + 1) / 2 ? half : 1.0;
    _flick = -speed;
    // A sheet with unsaved work may refuse. It goes back up, and its PopScope
    // hears about the attempt.
    if (shut && popDisposition != RoutePopDisposition.doNotPop) {
      navigator.pop();
      return;
    }
    if (shut) navigator.maybePop();
    _flick = 0;
    moveTo(back, speed: -speed);
  }

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    Widget sheet = Align(
      alignment: Alignment.bottomCenter,
      child: SafeArea(bottom: false, child: Builder(builder: builder)),
    );
    sheet = themes?.wrap(sheet) ?? sheet;
    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      label: MaterialLocalizations.of(context).dialogLabel,
      child: sheet,
    );
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) =>
      // Under reduced motion it still has a place, so it can lie at its lower
      // stop; it gets there in one frame.
      SlideTransition(
        position: animation.drive(
          Tween<Offset>(begin: const Offset(0, 1), end: Offset.zero),
        ),
        child: child,
      );
}

class _VeilColor extends Animatable<Color?> {
  const _VeilColor(this.route);
  final GlassSheetRoute<Object?> route;

  @override
  Color? transform(double t) => route.barrierColor.withValues(
    alpha: route.barrierColor.a * route._veil(t),
  );
}

/// The inside of a glass sheet: a handle, an optional title, content that
/// scrolls, and an optional action pinned under it.
class SheetScaffold extends StatefulWidget {
  const SheetScaffold({
    super.key,
    required this.child,
    this.title,
    this.showHandle = true,
    this.action,
    this.maxHeightFactor = 0.88,
    this.padding,
    this.startsHalf = false,
  });

  final Widget child;
  final String? title;
  final bool showHandle;

  /// Stays above the keyboard and the gesture bar while the content scrolls.
  final Widget? action;

  /// Tallest the sheet gets, as a share of the screen.
  final double maxHeightFactor;

  /// Opens at the lower stop if the content is long enough to have one. For
  /// something to glance at over the page. Never while a screen reader is on or
  /// the text is large, when half a screen holds too little.
  final bool startsHalf;

  /// Around [child]. Defaults to the sheet gutter.
  final EdgeInsets? padding;

  @override
  State<SheetScaffold> createState() => _SheetScaffoldState();
}

class _SheetScaffoldState extends State<SheetScaffold> {
  late final _SheetScrollController _scroll = _SheetScrollController(this);
  final GlobalKey _pane = GlobalKey(debugLabel: 'sheet-pane');
  GlassSheetRoute<Object?>? _route;

  /// How far the route slides between shut and open: its whole box, which is
  /// taller than the pane.
  double get _reach => _route?.subtreeContext?.size?.height ?? 1;

  /// True from the first pull of a drag until the finger lifts. The route is
  /// also short of fully open while it opens, which is not ours to touch.
  bool _holding = false;

  bool get _isPulled => _holding && (_route?.isPulled ?? false);

  /// At the lower stop the first drag up opens the sheet, not the list in it.
  bool get _opensFirst => _route?.isHalf ?? false;

  bool _placed = false;

  /// Content shorter than this share of the screen has one stop.
  static const double _long = 0.62;
  static const double _halfScreen = 0.5;

  void _measureSoon() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) _measure();
  });

  void _measure() {
    final route = _route;
    final height = _pane.currentContext?.size?.height;
    if (route == null || height == null || !route.isActive) return;
    final media = MediaQuery.of(context);
    final roomy =
        widget.action == null &&
        media.viewInsets.bottom == 0 &&
        height > media.size.height * _long;
    final hidden = height - media.size.height * _halfScreen;
    route.setHalf(roomy ? 1 - hidden / _reach : null);
    if (_placed) return;
    _placed = true;
    final half = route.half;
    if (widget.startsHalf &&
        half != null &&
        !media.accessibleNavigation &&
        media.textScaler.scale(14) <= 14 * 1.3 &&
        media.size.height >= 600) {
      route.moveTo(half);
    }
  }

  void _toggleStop() {
    final route = _route;
    final half = route?.half;
    if (route == null || half == null) return;
    route.moveTo(route.isHalf ? 1 : half);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    _route = route is GlassSheetRoute ? route : null;
    _measureSoon();
  }

  @override
  void didUpdateWidget(SheetScaffold old) {
    super.didUpdateWidget(old);
    _measureSoon();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _pull(double points) {
    if (_route == null) return;
    _holding = true;
    _route!.pull(points / _reach);
  }

  /// The drag ended with the sheet fully open.
  void _letGo() {
    if (!_holding) return;
    _holding = false;
    _route?._stop = 1;
  }

  void _release(double pointsPerSecond) {
    if (!_isPulled) return _letGo();
    _holding = false;
    _route!.release(pointsPerSecond / _reach);
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final title = widget.title;
    final gutter =
        widget.padding ??
        EdgeInsets.fromLTRB(
          AppSpacing.xl,
          title == null ? AppSpacing.lg : AppSpacing.sm,
          AppSpacing.xl,
          AppSpacing.xl,
        );
    final keyboard = media.viewInsets.bottom;
    // The gesture bar only. Inside the shell the page's own padding also counts
    // the tab bar, which has moved out of the way.
    final safeBottom = keyboard > 0
        ? 0.0
        : MediaQuery.paddingOf(
            Navigator.of(context, rootNavigator: true).context,
          ).bottom;

    return AnimatedPadding(
      padding: EdgeInsets.only(bottom: keyboard),
      duration: Motion.of(context)(AppDurations.fast),
      curve: AppCurves.out,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: media.size.height * widget.maxHeightFactor,
          maxWidth: AppLayout.maxContentWidth,
        ),
        child: NotificationListener<SizeChangedLayoutNotification>(
          onNotification: (_) {
            _measureSoon();
            return true;
          },
          child: SizeChangedLayoutNotifier(
            child: GlassSurface(
              key: _pane,
              tone: GlassTone.sheet,
              padding: EdgeInsets.zero,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(AppRadii.sheet),
              ),
              child: Material(
                type: MaterialType.transparency,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (widget.showHandle || title != null)
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        excludeFromSemantics: true,
                        onVerticalDragUpdate: (d) => _pull(d.delta.dy),
                        onVerticalDragEnd: (d) =>
                            _release(d.velocity.pixelsPerSecond.dy),
                        onVerticalDragCancel: () => _release(0),
                        onTap: _toggleStop,
                        child: _SheetHeader(
                          title: title,
                          showHandle: widget.showHandle,
                        ),
                      ),
                    Flexible(
                      child: SingleChildScrollView(
                        controller: _scroll,
                        padding: widget.action == null
                            ? gutter.copyWith(
                                bottom: gutter.bottom + safeBottom,
                              )
                            : gutter,
                        // The sheet has already cleared the edge; a list inside it
                        // must not add the same space again.
                        child: MediaQuery.removePadding(
                          context: context,
                          removeBottom: true,
                          child: widget.child,
                        ),
                      ),
                    ),
                    if (widget.action != null)
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          gutter.left,
                          AppSpacing.sm,
                          gutter.right,
                          AppSpacing.lg + safeBottom,
                        ),
                        child: widget.action,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SheetHeader extends StatelessWidget {
  const _SheetHeader({required this.title, required this.showHandle});

  final String? title;
  final bool showHandle;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (showHandle)
        Center(
          heightFactor: 1,
          child: Container(
            key: const ValueKey('sheet-handle'),
            width: 40,
            height: 5,
            margin: const EdgeInsets.only(top: 9, bottom: 6),
            decoration: BoxDecoration(
              color: context.inkColor.withValues(alpha: 0.34),
              borderRadius: BorderRadius.circular(AppRadii.pill),
            ),
          ),
        ),
      if (title != null)
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            AppSpacing.xl,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.xs,
          ),
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    title!,
                    style: AppTextStyles.title2.copyWith(
                      color: context.inkColor,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Tooltip(
                message: 'Close ${title!.toLowerCase()}',
                child: GlassIconButton(
                  icon: AppIcons.close,
                  size: 36,
                  iconSize: 17,
                  semanticLabel: 'Close ${title!.toLowerCase()}',
                  onTap: () => Navigator.of(context).maybePop(),
                ),
              ),
            ],
          ),
        ),
    ],
  );
}

/// Hands a downward drag to the sheet once the content is at its top, and takes
/// it back when the finger returns.
class _SheetScrollController extends ScrollController {
  _SheetScrollController(this._sheet);

  final _SheetScaffoldState _sheet;

  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) => _SheetScrollPosition(
    sheet: _sheet,
    // Short content still has to be able to pull the sheet.
    physics: const AlwaysScrollableScrollPhysics().applyTo(physics),
    context: context,
    oldPosition: oldPosition,
  );
}

class _SheetScrollPosition extends ScrollPositionWithSingleContext {
  _SheetScrollPosition({
    required this.sheet,
    required super.physics,
    required super.context,
    super.oldPosition,
  });

  final _SheetScaffoldState sheet;

  @override
  void applyUserOffset(double delta) {
    final atTop = pixels <= minScrollExtent;
    final route = sheet._route;
    if (delta < 0 &&
        route != null &&
        (sheet._isPulled || (atTop && sheet._opensFirst))) {
      // Upward: the sheet opens the rest of the way, then lets go of the
      // finger, and what is left scrolls the list.
      final room = (1 - route.openness) * sheet._reach;
      if (-delta < room) {
        sheet._pull(delta);
        return;
      }
      if (room > 0) sheet._pull(-room);
      sheet._holding = true;
      sheet._letGo();
      final rest = delta + room;
      if (rest < 0) super.applyUserOffset(rest);
      return;
    }
    if (sheet._isPulled || (atTop && (delta > 0 || sheet._opensFirst))) {
      sheet._pull(delta);
      return;
    }
    super.applyUserOffset(delta);
  }

  @override
  void goBallistic(double velocity) {
    // Scroll velocity points the other way from the finger's.
    if (sheet._isPulled) {
      sheet._release(-velocity);
      super.goBallistic(0);
      return;
    }
    sheet._letGo();
    super.goBallistic(velocity);
  }
}
