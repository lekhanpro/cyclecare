import 'package:flutter/material.dart';

import '../core/theme/cyclecare_theme.dart';
import 'app_symbol.dart';
import 'motion.dart';

/// A row that scrolls sideways past the page's own margins, so a card cut by the
/// edge of the screen says there is more. Use it for things to browse, never to
/// hide a choice somebody has to make.
class Rail extends StatelessWidget {
  const Rail({
    super.key,
    required this.height,
    required this.itemCount,
    required this.itemBuilder,
    this.gap = AppSpacing.md,
    this.bleed = AppSpacing.xl,
    this.controller,
    this.semanticLabel,
  });

  /// At normal text size. Cards with words in them grow with the text.
  final double height;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final double gap;

  /// The page margin the row runs through on both sides. Matches the parent's
  /// horizontal padding.
  final double bleed;
  final ScrollController? controller;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    label: semanticLabel,
    child: SizedBox(
      height: height,
      child: LayoutBuilder(
        builder: (context, constraints) => OverflowBox(
          maxWidth: constraints.maxWidth + bleed * 2,
          child: ListView.separated(
            controller: controller,
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            padding: EdgeInsets.symmetric(horizontal: bleed),
            itemCount: itemCount,
            separatorBuilder: (_, __) => SizedBox(width: gap),
            itemBuilder: itemBuilder,
          ),
        ),
      ),
    ),
  );
}

/// A card with a picture: a story, an article, a tool worth a look.
///
/// The words sit at the top, the picture at the bottom, on a soft wash of its
/// [tone].
class PictureCard extends StatelessWidget {
  const PictureCard({
    super.key,
    required this.title,
    required this.onTap,
    this.eyebrow,
    this.picture,
    this.symbol,
    this.icon,
    this.tone = AppTone.neutral,
    this.width = 132,
    this.height = 168,
    this.semanticLabel,
    this.done = false,
  });

  final String title;
  final String? eyebrow;

  /// Drawn along the bottom edge. Decorative: [title] says everything.
  final Widget? picture;

  /// Shown large and whole where there is no [picture].
  final String? symbol;
  final IconData? icon;
  final AppTone tone;
  final double width;
  final double height;
  final VoidCallback? onTap;
  final String? semanticLabel;

  /// Already read or done today: a quieter edge and a tick.
  final bool done;

  @override
  Widget build(BuildContext context) {
    final roles = tone.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(15) / 15;
    final radius = BorderRadius.circular(22);
    return SpringPressable(
      onTap: onTap,
      growth: -4,
      semanticLabel:
          semanticLabel ?? [if (eyebrow != null) eyebrow!, title].join('. '),
      semanticValue: done ? 'Read' : null,
      excludeChildSemantics: true,
      borderRadius: radius,
      child: Container(
        width: width * scale.clamp(1.0, 1.5),
        height: height * scale.clamp(1.0, 1.7),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: radius,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: roles.wash,
          ),
        ),
        child: Stack(
          children: [
            if (picture != null)
              Positioned.fill(
                // Larger words get more of the card and the picture less.
                top:
                    height *
                    scale.clamp(1.0, 1.7) *
                    (0.42 + 0.2 * (scale.clamp(1.0, 1.7) - 1)),
                child: ExcludeSemantics(child: picture!),
              )
            else if (symbol != null || icon != null)
              PositionedDirectional(
                end: AppSpacing.md,
                bottom: AppSpacing.md,
                child: symbol != null
                    // Grows with the card, as the words do.
                    ? AppSymbol(
                        symbol!,
                        size: height * 0.5 * scale.clamp(1.0, 1.4),
                      )
                    : Icon(icon, size: height * 0.30, color: roles.ink),
              ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (eyebrow != null)
                    Text(
                      eyebrow!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.body(
                        fontSize: 12,
                        height: 1.3,
                        fontWeight: FontWeight.w600,
                      ).copyWith(color: roles.ink),
                    ),
                  Text(
                    title,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    // As far as the card itself grows, or long words break.
                    textScaler: MediaQuery.textScalerOf(
                      context,
                    ).clamp(maxScaleFactor: 1.7),
                    style: AppTextStyles.body(
                      fontSize: 15,
                      height: 1.25,
                      letterSpacing: -0.2,
                      fontWeight: FontWeight.w600,
                    ).copyWith(color: context.inkColor),
                  ),
                ],
              ),
            ),
            if (done)
              PositionedDirectional(
                start: AppSpacing.md,
                bottom: AppSpacing.md,
                // On a disc of its own: a picture may be any strength.
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: context.cardColor,
                    shape: BoxShape.circle,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Icon(AppIcons.check, size: 15, color: roles.ink),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
