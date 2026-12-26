import 'package:flutter/material.dart';

import '../../core/theme/cyclecare_theme.dart';
import '../app_display.dart';
import '../rail.dart';
import 'paper_art.dart';

/// A heading and a row of [PictureCard]s to browse, with "See all" for the page
/// that has the rest.
class PictureShelf extends StatelessWidget {
  const PictureShelf({
    super.key,
    required this.title,
    required this.itemCount,
    required this.itemBuilder,
    this.onSeeAll,
    this.cardHeight = height,
    this.below = 0,
  });

  /// The size of card that holds a title and a picture comfortably.
  static const double width = 148, height = 184;

  /// How tall a card of [height] is drawn at this text size.
  static double heightOf(BuildContext context, [double height = height]) =>
      height *
      (MediaQuery.textScalerOf(context).scale(15) / 15).clamp(1.0, 1.7);

  /// How wide a card of [width] is drawn at this text size.
  static double widthOf(BuildContext context, [double width = width]) =>
      width * (MediaQuery.textScalerOf(context).scale(15) / 15).clamp(1.0, 1.5);

  final String title;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final VoidCallback? onSeeAll;
  final double cardHeight;

  /// Room under the cards for a caption, as drawn.
  final double below;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      // A heading is large already. Any larger and one long word would not fit
      // beside "See all" on a small phone.
      MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.5,
        child: SectionHeader(
          title: title,
          actionLabel: onSeeAll == null ? null : 'See all',
          onAction: onSeeAll,
        ),
      ),
      // Its place in the row is kept while the page is scrolled past it.
      KeyedSubtree(
        key: PageStorageKey('shelf-$title'),
        child: Rail(
          height: heightOf(context, cardHeight) + below,
          bleed: AppLayout.pageGutterFor(MediaQuery.sizeOf(context).width),
          semanticLabel: title,
          itemCount: itemCount,
          itemBuilder: itemBuilder,
        ),
      ),
    ],
  );
}

/// The picture at the top of a page.
class PictureHeader extends StatelessWidget {
  const PictureHeader({
    super.key,
    required this.scene,
    required this.tone,
    this.height = 196,
  });

  final ArtScene scene;
  final AppTone tone;
  final double height;

  @override
  Widget build(BuildContext context) => Container(
    height: height,
    clipBehavior: Clip.antiAlias,
    padding: const EdgeInsets.only(top: AppSpacing.lg),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(AppRadii.hero),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: tone.of(context).wash,
      ),
    ),
    child: PaperArt(scene, tone: tone),
  );
}

/// Cards side by side, as many as the width and the text size allow, for a
/// handful of things that should all be in sight.
class PictureGrid extends StatelessWidget {
  const PictureGrid({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
  });

  final int itemCount;

  /// Give the width to [PictureCard.width].
  final Widget Function(BuildContext context, int index, double width)
  itemBuilder;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      const gap = AppSpacing.md;
      final wanted = PictureShelf.widthOf(context, 140);
      final columns = ((box.maxWidth + gap) / (wanted + gap)).floor().clamp(
        1,
        4,
      );
      final cell = ((box.maxWidth - gap * (columns - 1)) / columns)
          .floorToDouble();
      // The card grows by itself with the text, up to this much.
      final width = cell / (wanted / 140);
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (var i = 0; i < itemCount; i++)
            itemBuilder(
              context,
              i,
              // One left over takes the whole row.
              i == itemCount - 1 && itemCount % columns == 1 && columns > 1
                  ? box.maxWidth / (wanted / 140)
                  : width,
            ),
        ],
      );
    },
  );
}
