import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_contrast.dart';

/// One soft colour per kind of thing, so a long page of choices can be read by
/// colour as well as by heading.
///
/// A tone groups; it never states a fact by itself and never replaces the
/// accent, which stays the colour of actions. Rose is bleeding everywhere it
/// appears.
enum AppTone {
  rose(Color(0xFFD9627F)),
  peach(Color(0xFFE79A5F)),
  violet(Color(0xFF9A7BD0)),
  clay(Color(0xFFCB6A54)),
  teal(Color(0xFF3F9C93)),
  blue(Color(0xFF5B8FD0)),
  magenta(Color(0xFFC060A8)),
  sage(Color(0xFF77A06E)),
  honey(Color(0xFFCFA03A)),
  neutral(Color(0xFF8A7F88));

  const AppTone(this.seed);

  final Color seed;

  static final Map<(AppTone, Brightness), ToneRoles> _roles = {};

  ToneRoles of(BuildContext context) => resolve(Theme.of(context).brightness);

  ToneRoles resolve(Brightness brightness) =>
      _roles[(this, brightness)] ??= ToneRoles._(seed, brightness);
}

/// The paint values of one [AppTone] in one appearance. Every pair that carries
/// ink is measured in `test/unit/app_tones_test.dart`.
@immutable
class ToneRoles {
  const ToneRoles._raw({
    required this.surface,
    required this.solid,
    required this.ink,
    required this.onSolid,
    required this.border,
    required this.wash,
    required this.symbolLine,
    required this.symbolSoft,
    required this.symbolPaper,
  });

  factory ToneRoles._(Color seed, Brightness brightness) {
    final dark = brightness == Brightness.dark;
    final card = dark ? AppColors.darkPaper : AppColors.paper;
    final surface = Color.alphaBlend(
      seed.withValues(alpha: dark ? 0.26 : 0.17),
      card,
    );
    final solid = dark ? Color.lerp(seed, Colors.white, 0.12)! : seed;
    final edge = dark ? Colors.white : AppColors.ink;
    return ToneRoles._raw(
      surface: surface,
      solid: solid,
      ink: AppContrast.adjust(seed, toward: edge, against: surface),
      // White wherever an icon is clear in it; it sits better on a strong hue.
      onSolid: AppContrast.ratio(Colors.white, solid) >= AppContrast.largeFloor
          ? Colors.white
          : AppContrast.onColor(solid),
      border: AppContrast.adjust(
        seed,
        toward: edge,
        against: card,
        floor: AppContrast.largeFloor,
      ),
      wash: [
        Color.alphaBlend(seed.withValues(alpha: dark ? 0.34 : 0.30), card),
        Color.alphaBlend(seed.withValues(alpha: dark ? 0.16 : 0.10), card),
      ],
      symbolLine: dark
          ? Color.lerp(seed, Colors.white, 0.72)!
          : Color.lerp(seed, const Color(0xFF2A1722), 0.62)!,
      symbolSoft: Color.alphaBlend(
        seed.withValues(alpha: dark ? 0.46 : 0.34),
        card,
      ),
      symbolPaper: dark ? AppColors.darkPaper : Colors.white,
    );
  }

  /// A soft fill: an icon's disc, a chosen pill.
  final Color surface;

  /// The tone at full strength, for a dot or a filled disc.
  final Color solid;

  /// Text or an icon on [surface] and on a card.
  final Color ink;

  /// Text or an icon on [solid].
  final Color onSolid;

  /// The edge of something chosen.
  final Color border;

  /// Top left to bottom right, for a picture card.
  final List<Color> wash;

  /// The outline, the body and the cut-outs of an `AppSymbol`.
  final Color symbolLine;
  final Color symbolSoft;
  final Color symbolPaper;
}
