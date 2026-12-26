import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// The largest text scale, up to the person's own, at which every word in
/// [labels] still fits [maxWidth] on one line. Never below 1.
///
/// For a control whose slots cannot grow, such as a tab bar. Text there gets as
/// large as it can without breaking a word in half; the rest of the app scales
/// all the way.
double fittingTextScale(
  BuildContext context, {
  required Iterable<String> labels,
  required TextStyle style,
  required double maxWidth,
}) {
  final size = style.fontSize ?? 14;
  final wanted = MediaQuery.textScalerOf(context).scale(size) / size;
  if (wanted <= 1) return wanted;
  var widest = 1.0;
  for (final label in labels) {
    for (final word in label.split(' ')) {
      final painter = TextPainter(
        text: TextSpan(text: word, style: style),
        textDirection: Directionality.of(context),
        textScaler: TextScaler.noScaling,
      )..layout();
      widest = math.max(widest, painter.width);
      painter.dispose();
    }
  }
  // Letter spacing does not grow with the text, so leave a little room.
  return math.min(wanted, math.max(1, (maxWidth - 2) / widest));
}
