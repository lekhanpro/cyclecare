import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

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

  /// Speed of the drag that just ended, in sheet heights per second.
  double _flick = 0;

  /// True while the sheet is anywhere but fully open.
  bool get isPulled => (controller?.value ?? 1) < 1;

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

  /// Moves the sheet down by [fraction] of its height.
  void pull(double fraction) {
    final c = controller;
    if (c == null || !isActive) return;
    c.value = (c.value - fraction).clamp(0.0, 1.0);
  }

  /// Lets go at [speed] heights per second, downward positive: shuts on a flick
  /// or past 40 percent, otherwise springs back.
  void release(double speed) {
    final c = controller;
    final navigator = this.navigator;
    if (c == null || navigator == null || !isCurrent) return;
    final shut = speed > 1.4 || (speed > -0.5 && c.value < 0.6);
    _flick = -speed;
    // A sheet with unsaved work may refuse. It goes back up, and its PopScope
    // hears about the attempt.
    if (shut && popDisposition != RoutePopDisposition.doNotPop) {
      navigator.pop();
      return;
    }
    if (shut) navigator.maybePop();
    final spring = createSimulation(forward: true);
    if (spring == null) {
      c.value = 1;
    } else {
      c.animateWith(spring);
    }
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
  ) => reduced
      ? child
      : SlideTransition(
          position: animation.drive(
            Tween<Offset>(begin: const Offset(0, 1), end: Offset.zero),
          ),
          child: child,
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
  });

  final Widget child;
  final String? title;
  final bool showHandle;

  /// Stays above the keyboard and the gesture bar while the content scrolls.
  final Widget? action;

  /// Tallest the sheet gets, as a share of the screen.
  final double maxHeightFactor;

  /// Around [child]. Defaults to the sheet gutter.
  final EdgeInsets? padding;

  @override
  State<SheetScaffold> createState() => _SheetScaffoldState();
}

class _SheetScaffoldState extends State<SheetScaffold> {
  late final _SheetScrollController _scroll = _SheetScrollController(this);
  final GlobalKey _pane = GlobalKey(debugLabel: 'sheet-pane');
  GlassSheetRoute<Object?>? _route;

  double get _height => _pane.currentContext?.size?.height ?? 1;

  /// True from the first pull of a drag until the finger lifts. The route is
  /// also short of fully open while it opens, which is not ours to touch.
  bool _holding = false;

  bool get _isPulled => _holding && (_route?.isPulled ?? false);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    _route = route is GlassSheetRoute ? route : null;
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _pull(double points) {
    if (_route == null) return;
    _holding = true;
    _route!.pull(points / _height);
  }

  void _release(double pointsPerSecond) {
    if (!_isPulled) return;
    _holding = false;
    _route!.release(pointsPerSecond / _height);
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
                    child: _SheetHeader(
                      title: title,
                      showHandle: widget.showHandle,
                    ),
                  ),
                Flexible(
                  child: SingleChildScrollView(
                    controller: _scroll,
                    padding: widget.action == null
                        ? gutter.copyWith(bottom: gutter.bottom + safeBottom)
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
            width: 38,
            height: 5,
            margin: const EdgeInsets.only(top: 9, bottom: 6),
            decoration: BoxDecoration(
              color: context.inkColor.withValues(alpha: 0.22),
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
    if (sheet._isPulled || (atTop && delta > 0)) {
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
    super.goBallistic(velocity);
  }
}
