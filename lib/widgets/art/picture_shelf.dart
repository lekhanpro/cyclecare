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
      SectionHeader(
        title: title,
        actionLabel: onSeeAll == null ? null : 'See all',
        onAction: onSeeAll,
      ),
      Rail(
        height: heightOf(context, cardHeight) + below,
        bleed: AppLayout.pageGutterFor(MediaQuery.sizeOf(context).width),
        semanticLabel: title,
        itemCount: itemCount,
        itemBuilder: itemBuilder,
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
