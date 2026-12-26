import 'package:flutter/material.dart';

import '../core/theme/cyclecare_theme.dart';
import 'app_card.dart';
import 'app_display.dart';
import 'list_row.dart';
import 'page_header.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Secondary pages
//
// Every pushed page (journal, breathing, timers, exports, reports) shares one
// frame: the route's ambient Liquid backdrop, a clear top bar that turns into
// chrome glass once content scrolls beneath it, the responsive gutter and the
// 720pt reading width. Content is a plain list of sections, so a page reads
// top to bottom the way the settings and reminders pages do.
//
// [GlassGroup] is the inset-grouped list those sections use: a glass panel of
// rows separated by hairlines inset to the label column, under an optional
// section header announced as a heading.
// ─────────────────────────────────────────────────────────────────────────────

class GlassPageScaffold extends StatelessWidget {
  const GlassPageScaffold({
    super.key,
    required this.title,
    required this.children,
    this.actions,
    this.bottomBar,
    this.controller,
    this.onBack,
  });

  final String title;
  final List<Widget> children;
  final List<Widget>? actions;

  /// A persistent action pinned above the safe area (Save, Start, Share).
  final Widget? bottomBar;
  final ScrollController? controller;

  /// Shows a back button on a page that was not pushed over another one.
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      extendBodyBehindAppBar: true,
      appBar: GlassAppBar(
        title: Text(title),
        actions: actions,
        leading: onBack == null ? null : BackButton(onPressed: onBack),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final gutter = AppLayout.pageGutterFor(constraints.maxWidth);
          return ListView(
            controller: controller,
            padding: EdgeInsets.fromLTRB(
              gutter,
              media.padding.top + kGlassTopBarHeight + AppSpacing.sm,
              gutter,
              AppSpacing.xxxl + (bottomBar == null ? media.padding.bottom : 0),
            ),
            children: [
              for (final child in children)
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: AppLayout.maxContentWidth,
                    ),
                    // Full reading width, so a Wrap or Row starts at the
                    // gutter instead of shrink-wrapping in the middle.
                    child: SizedBox(width: double.infinity, child: child),
                  ),
                ),
            ],
          );
        },
      ),
      bottomNavigationBar: bottomBar == null
          ? null
          : SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.sm,
                  AppSpacing.lg,
                  AppSpacing.md,
                ),
                // heightFactor 1: a Center here would take the whole
                // screen height from the Scaffold and squeeze the body out.
                child: Align(
                  heightFactor: 1,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: AppLayout.maxContentWidth,
                    ),
                    child: bottomBar,
                  ),
                ),
              ),
            ),
    );
  }
}

/// An inset-grouped glass list: optional heading, then rows on one panel.
class GlassGroup extends StatelessWidget {
  const GlassGroup({
    super.key,
    required this.children,
    this.title,
    this.subtitle,
    this.dividerInset = 56,
    this.padding = const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
  });

  final String? title;
  final String? subtitle;
  final List<Widget> children;

  /// Where row hairlines start, measured inside [padding]: the label column of
  /// a ListRow with its 44pt icon tile and 12pt gap.
  final double dividerInset;

  /// Inner gutter between the panel edge and its rows. Rows that pad
  /// themselves (custom row widgets) pass EdgeInsets.zero.
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadii.card);
    // A ListRow puts its picture above large words, so there is no column of
    // labels to line up with.
    final media = MediaQuery.of(context);
    final stacked = media.textScaler.scale(10) > 13 && media.size.width < 392;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title != null)
          MergeSemantics(
            child: Semantics(
              header: true,
              child: SectionHeader(title: title!, subtitle: subtitle),
            ),
          ),
        AppCard(
          emphasis: CardEmphasis.outlined,
          padding: EdgeInsets.zero,
          borderRadius: radius,
          // At the panel's edge and not inside its gutter, or a switch's lens
          // would be cut where the row ends.
          child: ClipRRect(
            borderRadius: radius,
            // The group draws the hairlines, so its rows leave theirs out.
            child: RowDividers(
              visible: false,
              child: Padding(
                padding: padding,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < children.length; i++) ...[
                      if (i > 0)
                        Divider(
                          height: AppStrokes.hairline,
                          thickness: AppStrokes.hairline,
                          indent: !stacked
                              ? dividerInset
                              : padding == EdgeInsets.zero
                              ? AppSpacing.lg
                              : 0,
                          color: context.lineColor,
                        ),
                      // A ListRow carries no side padding of its own, so in a
                      // full-bleed group it gets the usual gutter. Custom rows
                      // keep their own.
                      if (children[i] is ListRow && padding == EdgeInsets.zero)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.lg,
                          ),
                          child: children[i],
                        )
                      else
                        children[i],
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Space between page sections.
class SectionGap extends StatelessWidget {
  const SectionGap({super.key, this.large = false});
  final bool large;

  @override
  Widget build(BuildContext context) =>
      SizedBox(height: large ? AppSpacing.xxl : AppSpacing.xl);
}
