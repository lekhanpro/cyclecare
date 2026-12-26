import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../core/theme/cyclecare_theme.dart';
import 'glass.dart';
import 'liquid_pane.dart';
import 'motion.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Page header and the collapsing glass top bar
//
// Liquid Glass pages open the way iOS pages do: a large bold title sits in the
// content and scrolls with it, and once it has scrolled under the status bar a
// slim, blurred glass bar fades in at the top carrying the same title in the
// headline size, with a circular glass back button.
//
// The two halves are separate on purpose:
//
//  * [PageHeader] is an ordinary widget in the page body — the large title,
//    eyebrow, subtitle and the back row. It is not an AppBar, so it lives in
//    whatever scroll view the screen already has.
//  * [GlassTopBarHost] wraps every routed page (`LiquidPage` puts it there).
//    The nearest [PageHeader] registers with it; the host watches its page's
//    vertical scrolling and shows the bar once the header's title has passed
//    under the top edge.
//
// The collapsed bar's title is only built while the bar is visible, so a page
// at rest has exactly one copy of its title in the tree. The bar remembers the
// last header that registered, because a [PageHeader] inside a lazy list is
// disposed once it scrolls far enough away — which is exactly when the bar is
// needed.
//
// The whole back row is the tap target, not just the glyph: the row plus its
// bottom margin is at least 48pt tall and the full content width.
// ─────────────────────────────────────────────────────────────────────────────

/// Height of the collapsed glass top bar, below the status-bar inset.
const double kGlassTopBarHeight = 52;

/// What a [PageHeader] tells its [GlassTopBarHost] about itself.
@immutable
class _HeaderEntry {
  const _HeaderEntry({
    required this.title,
    required this.backLabel,
    required this.onBack,
    required this.titleKey,
  });

  final String title;
  final String? backLabel;
  final VoidCallback? onBack;
  final GlobalKey titleKey;
}

/// Hosts the collapsing glass top bar for one page.
///
/// Applied by the routing layer through `LiquidPage`; wrap a page in it by
/// hand only when it is shown outside a route.
class GlassTopBarHost extends StatefulWidget {
  const GlassTopBarHost({super.key, required this.child});

  final Widget child;

  static _GlassTopBarHostState? _of(BuildContext context) =>
      context.findAncestorStateOfType<_GlassTopBarHostState>();

  @override
  State<GlassTopBarHost> createState() => _GlassTopBarHostState();
}

class _GlassTopBarHostState extends State<GlassTopBarHost> {
  _HeaderEntry? _entry;
  Object? _owner;
  bool _collapsed = false;

  void _register(Object owner, _HeaderEntry entry) {
    _owner = owner;
    _entry = entry;
  }

  void _detach(Object owner) {
    // Keep the entry: a header in a lazy list is disposed precisely when it
    // has scrolled far away and the bar is showing.
    if (_owner == owner) _owner = null;
  }

  bool _onScroll(ScrollNotification notification) {
    if (notification.metrics.axis != Axis.vertical) return false;
    if (notification is! ScrollUpdateNotification &&
        notification is! ScrollEndNotification) {
      return false;
    }
    final entry = _entry;
    if (entry == null) return false;

    bool collapsed;
    final titleContext = entry.titleKey.currentContext;
    final hostBox = context.findRenderObject();
    final titleBox = titleContext?.findRenderObject();
    if (_owner != null &&
        titleBox is RenderBox &&
        titleBox.attached &&
        hostBox is RenderBox) {
      final bottom = titleBox
          .localToGlobal(Offset(0, titleBox.size.height), ancestor: hostBox)
          .dy;
      final barBottom =
          MediaQuery.paddingOf(context).top + kGlassTopBarHeight * 0.75;
      collapsed = bottom < barBottom;
    } else {
      // The header has been disposed by a lazy list: it is far off-screen.
      collapsed = notification.metrics.pixels > kGlassTopBarHeight;
    }
    if (collapsed != _collapsed) setState(() => _collapsed = collapsed);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final motion = Motion.of(context);
    final entry = _entry;
    final showBar = _collapsed && entry != null;
    return NotificationListener<ScrollNotification>(
      onNotification: _onScroll,
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          widget.child,
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: AnimatedSwitcher(
              duration: motion(AppDurations.fast),
              switchInCurve: AppCurves.out,
              switchOutCurve: AppCurves.out,
              child: showBar
                  ? _CollapsedTopBar(
                      key: const ValueKey('glass-top-bar'),
                      title: entry.title,
                      backLabel: entry.backLabel,
                      onBack: entry.onBack,
                    )
                  : const SizedBox.shrink(),
            ),
          ),
        ],
      ),
    );
  }
}

class _CollapsedTopBar extends StatelessWidget {
  const _CollapsedTopBar({
    super.key,
    required this.title,
    required this.backLabel,
    required this.onBack,
  });

  final String title;
  final String? backLabel;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final title = Text(
      this.title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
      style: AppTextStyles.headline.copyWith(color: context.inkColor),
    );
    return GlassBar(
      child: Padding(
        padding: EdgeInsets.only(top: top),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: kGlassTopBarHeight),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            child: Row(
              children: [
                SizedBox(
                  width: 48,
                  child: onBack == null
                      ? null
                      : GlassIconButton(
                          icon: AppIcons.back,
                          size: 40,
                          iconSize: 18,
                          onTap: onBack,
                          semanticLabel: backLabel == null
                              ? 'Back'
                              : 'Back to $backLabel',
                        ),
                ),
                // The large title is the page's heading for assistive
                // technology; this copy is visual only.
                Expanded(child: ExcludeSemantics(child: title)),
                const SizedBox(width: 48),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A full-width bar of frosted chrome glass with a bottom hairline: the
/// collapsed top bar, and the background of [GlassAppBar].
///
/// Frosted on every phone. It runs edge to edge, so it has no rim to refract.
class GlassBar extends StatelessWidget {
  const GlassBar({super.key, required this.child, this.showSeparator = true});

  final Widget child;
  final bool showSeparator;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final tier = GlassPreferences.tierOf(context);
    final spec = GlassTokens.spec(GlassMaterial.chrome, brightness);
    final fill = switch (tier) {
      GlassTier.solid => spec.opaqueFill,
      GlassTier.painted => GlassTokens.paintedFill(spec.fill),
      GlassTier.frosted || GlassTier.refractive => spec.fill,
    };
    return ClipRect(
      child: GlassBlur(
        material: GlassMaterial.chrome,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: fill,
            border: showSeparator
                ? Border(
                    bottom: BorderSide(
                      color: GlassTokens.separator(brightness),
                      width: 0.5,
                    ),
                  )
                : null,
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Keeps the clock and battery readable on a page with no app bar.
///
/// Clear at the top of the page. As content scrolls up, the page's own colour
/// gathers behind the status bar, following the finger. It is a painted
/// gradient: nothing is blurred and nothing rebuilds.
class StatusBarScrim extends StatefulWidget {
  const StatusBarScrim({super.key, required this.child, this.clearUntil = 0});

  /// The scrolling page.
  final Widget child;

  /// How far the page scrolls before the scrim starts, for a page that opens
  /// with a picture of its own.
  final double clearUntil;

  @override
  State<StatusBarScrim> createState() => _StatusBarScrimState();
}

class _StatusBarScrimState extends State<StatusBarScrim> {
  final ValueNotifier<double> _amount = ValueNotifier(0);

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  bool _follow(ScrollMetrics metrics, int depth) {
    if (depth == 0 && metrics.axis == Axis.vertical) {
      _amount.value = ((metrics.pixels - widget.clearUntil) / 24).clamp(
        0.0,
        1.0,
      );
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (n) => _follow(n.metrics, n.depth),
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) => _follow(n.metrics, n.depth),
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            widget.child,
            if (top > 0)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: top + AppSpacing.lg,
                child: IgnorePointer(
                  child: RepaintBoundary(
                    child: CustomPaint(
                      key: const ValueKey('status-bar-scrim'),
                      painter: StatusBarScrimPainter(
                        amount: _amount,
                        color: GlassTokens.skyline(
                          Theme.of(context).brightness,
                          Theme.of(context).colorScheme.primary,
                        ),
                        solid: top,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class StatusBarScrimPainter extends CustomPainter {
  StatusBarScrimPainter({
    required this.amount,
    required this.color,
    required this.solid,
  }) : super(repaint: amount);

  final ValueNotifier<double> amount;
  final Color color;

  /// Height of the status bar, which stays fully covered.
  final double solid;

  @override
  void paint(Canvas canvas, Size size) {
    if (amount.value == 0) return;
    final full = color.withValues(alpha: 0.94 * amount.value);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [full, full, color.withValues(alpha: 0)],
          stops: [0, solid / size.height * 0.86, 1],
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(StatusBarScrimPainter old) =>
      old.color != color || old.solid != solid;
}

/// An [AppBar] that is clear at rest and turns into blurred chrome glass once
/// content scrolls beneath it, the way an iOS navigation bar does.
///
/// Pair it with `Scaffold(extendBodyBehindAppBar: true)` and top padding of
/// `MediaQuery.paddingOf(context).top` in the body for content to actually
/// pass under the glass. Without that, it is still a correct glass bar.
class GlassAppBar extends StatelessWidget implements PreferredSizeWidget {
  const GlassAppBar({
    super.key,
    this.title,
    this.actions,
    this.leading,
    this.automaticallyImplyLeading = true,
    this.bottom,
    this.centerTitle = true,
  });

  final Widget? title;
  final List<Widget>? actions;
  final Widget? leading;
  final bool automaticallyImplyLeading;
  final PreferredSizeWidget? bottom;
  final bool centerTitle;

  @override
  Size get preferredSize =>
      Size.fromHeight(kGlassTopBarHeight + (bottom?.preferredSize.height ?? 0));

  @override
  Widget build(BuildContext context) {
    return AppBar(
      title: title,
      actions: actions,
      leading: leading,
      automaticallyImplyLeading: automaticallyImplyLeading,
      bottom: bottom,
      centerTitle: centerTitle,
      toolbarHeight: kGlassTopBarHeight,
      // Circular glass actions sit inside the gutter, not on the screen edge.
      actionsPadding: const EdgeInsetsDirectional.only(end: AppSpacing.md),
      backgroundColor: Colors.transparent,
      flexibleSpace: const _ScrolledUnderGlass(),
    );
  }
}

/// Fades the chrome glass in behind an AppBar while content is scrolled under
/// it.
///
/// It listens to the page itself: only a SliverAppBar tells its flexible space
/// that something has scrolled beneath, an AppBar does not.
class _ScrolledUnderGlass extends StatefulWidget {
  const _ScrolledUnderGlass();

  @override
  State<_ScrolledUnderGlass> createState() => _ScrolledUnderGlassState();
}

class _ScrolledUnderGlassState extends State<_ScrolledUnderGlass> {
  ScrollNotificationObserverState? _observer;
  bool _scrolled = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _observer?.removeListener(_onScroll);
    _observer = ScrollNotificationObserver.maybeOf(context)
      ?..addListener(_onScroll);
  }

  @override
  void dispose() {
    _observer?.removeListener(_onScroll);
    super.dispose();
  }

  void _onScroll(ScrollNotification notification) {
    if (notification.depth != 0 ||
        notification.metrics.axis != Axis.vertical ||
        notification is! ScrollUpdateNotification) {
      return;
    }
    final scrolled = notification.metrics.extentBefore > 0;
    if (scrolled != _scrolled) setState(() => _scrolled = scrolled);
  }

  @override
  Widget build(BuildContext context) => AnimatedOpacity(
    key: const ValueKey('app-bar-glass'),
    opacity: _scrolled ? 1 : 0,
    duration: Motion.of(context)(AppDurations.fast),
    curve: AppCurves.fade,
    child: const GlassBar(child: SizedBox.expand()),
  );
}

// ── Page header ──────────────────────────────────────────────────────────────

class PageHeader extends StatefulWidget {
  const PageHeader({
    super.key,
    required this.title,
    this.sectionLabel,
    this.eyebrow,
    this.subtitle,
    this.onBack,
    this.trailing,
    this.titleFontSize = 34,
    this.backRowSpacing = 14,
    this.bottomSpacing = 20,
    this.collapses = true,
  });

  /// The large page title. Sentence case, set by the caller.
  final String title;

  /// The muted word beside the back button: where this screen sits, not where
  /// the user came from, so it reads the same however the screen was reached.
  /// The back row is hidden when this and [onBack] are both null.
  final String? sectionLabel;

  /// Optional uppercase eyebrow above the title, in [AppTextStyles.overline].
  final String? eyebrow;

  /// Muted supporting line under the title.
  final String? subtitle;

  /// Defaults to popping the route. Pass an explicit handler where leaving
  /// needs a confirmation (see `showUnsavedChangesDialog`).
  final VoidCallback? onBack;

  /// Trailing icon button or avatar, laid out opposite the title.
  final Widget? trailing;

  /// 34, the large-title size. Callers that passed the old 30/31 still work.
  final double titleFontSize;

  /// Space between the back row and the title.
  final double backRowSpacing;

  /// Space under the heading block.
  final double bottomSpacing;

  /// False keeps the title out of the collapsing glass top bar — for a page
  /// with its own docked chrome.
  final bool collapses;

  @override
  State<PageHeader> createState() => _PageHeaderState();
}

class _PageHeaderState extends State<PageHeader> {
  final GlobalKey _titleKey = GlobalKey(debugLabel: 'page-header-title');
  _GlassTopBarHostState? _host;

  bool get _hasBackRow => widget.sectionLabel != null || widget.onBack != null;

  VoidCallback _backHandler(BuildContext context) =>
      widget.onBack ?? () => Navigator.of(context).maybePop();

  void _register() {
    if (!widget.collapses) return;
    _host?._register(
      this,
      _HeaderEntry(
        title: widget.title,
        backLabel: widget.sectionLabel,
        onBack: _hasBackRow ? _backHandler(context) : null,
        titleKey: _titleKey,
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final host = GlassTopBarHost._of(context);
    if (host != _host) {
      _host?._detach(this);
      _host = host;
    }
    _register();
  }

  @override
  void didUpdateWidget(PageHeader oldWidget) {
    super.didUpdateWidget(oldWidget);
    _register();
  }

  @override
  void dispose() {
    _host?._detach(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // A large title wraps rather than shrinking, but one long word at 200%
    // would still not fit a 320pt phone, so its scale is capped a little.
    final scaler = MediaQuery.textScalerOf(
      context,
    ).clamp(maxScaleFactor: widget.titleFontSize >= 28 ? 1.6 : 2.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_hasBackRow)
          _BackRow(
            label: widget.sectionLabel,
            spacing: widget.backRowSpacing,
            onBack: _backHandler(context),
          ),
        Padding(
          padding: EdgeInsets.only(bottom: widget.bottomSpacing),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (widget.eyebrow != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                        child: Text(
                          widget.eyebrow!.toUpperCase(),
                          style: AppTextStyles.overline.copyWith(
                            color: context.mutedColor,
                          ),
                        ),
                      ),
                    Semantics(
                      header: true,
                      child: Text(
                        widget.title,
                        key: _titleKey,
                        textScaler: scaler,
                        style: AppTextStyles.largeTitle
                            .copyWith(
                              fontSize: widget.titleFontSize < 34
                                  ? 34
                                  : widget.titleFontSize,
                            )
                            .copyWith(color: context.inkColor),
                      ),
                    ),
                    if (widget.subtitle != null)
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.xs),
                        child: Text(
                          widget.subtitle!,
                          style: AppTextStyles.subheadline.copyWith(
                            color: context.mutedColor,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (widget.trailing != null) ...[
                const SizedBox(width: AppSpacing.md),
                widget.trailing!,
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _BackRow extends StatelessWidget {
  const _BackRow({
    required this.label,
    required this.spacing,
    required this.onBack,
  });

  final String? label;
  final double spacing;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      label: label == null ? 'Back' : 'Back to $label',
      excludeSemantics: true,
      child: Pressable(
        onTap: onBack,
        haptic: false,
        scale: 0.98,
        excludeChildSemantics: true,
        borderRadius: BorderRadius.circular(AppRadii.pill),
        child: Padding(
          padding: EdgeInsets.only(bottom: spacing),
          child: Row(
            children: [
              // A circular glass back button, as on iOS; the label beside it
              // says which section this page belongs to.
              LiquidPane(
                decoration: GlassDecoration.of(
                  context,
                  material: GlassMaterial.regular,
                  elevation: GlassElevation.resting,
                  shape: BoxShape.circle,
                ),
                child: SizedBox.square(
                  dimension: 40,
                  child: Center(
                    child: Icon(
                      AppIcons.back,
                      size: 18,
                      color: context.inkColor,
                    ),
                  ),
                ),
              ),
              if (label != null) ...[
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    label!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.subheadline.copyWith(
                      color: context.mutedColor,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A 44pt circular glass icon button for a page header's trailing control.
class HeaderIconButton extends StatelessWidget {
  const HeaderIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    required this.semanticLabel,
    this.iconSize = 20,
  });

  static const double diameter = 44;

  final IconData icon;
  final VoidCallback? onTap;
  final String semanticLabel;
  final double iconSize;

  @override
  Widget build(BuildContext context) => GlassIconButton(
    icon: icon,
    onTap: onTap,
    semanticLabel: semanticLabel,
    size: diameter,
    iconSize: iconSize,
  );
}

/// The circular monogram avatar: 49pt, an accent-tinted glass disc behind an
/// accent initial.
class HeaderAvatar extends StatelessWidget {
  const HeaderAvatar({
    super.key,
    required this.initial,
    this.onTap,
    this.semanticLabel,
    this.diameter = 49,
  });

  final String initial;
  final VoidCallback? onTap;
  final String? semanticLabel;
  final double diameter;

  @override
  Widget build(BuildContext context) {
    final accent = context.accent;
    final avatar = LiquidBox(
      width: diameter,
      height: diameter,
      decoration: GlassDecoration.of(
        context,
        material: GlassMaterial.thick,
        elevation: GlassElevation.resting,
        shape: BoxShape.circle,
        tint: accent.surface,
      ),
      child: Center(
        child: Text(
          initial.isEmpty ? '?' : initial.characters.first.toUpperCase(),
          style: AppTextStyles.headline.copyWith(color: accent.onSurface),
        ),
      ),
    );

    if (onTap == null) {
      return Semantics(
        label: semanticLabel,
        image: semanticLabel != null,
        excludeSemantics: semanticLabel != null,
        child: avatar,
      );
    }
    return Pressable(
      onTap: onTap,
      semanticLabel: semanticLabel,
      excludeChildSemantics: true,
      borderRadius: BorderRadius.circular(AppRadii.pill),
      child: avatar,
    );
  }
}
