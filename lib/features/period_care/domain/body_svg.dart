import 'body_art.dart';
import 'body_places.dart';

/// The colour of "it hurts", as in the symbols.
const int hurtColour = 0xFFE0303F;

/// The soft rings of a place that hurts, outside in: how far each reaches and
/// how solid it is. A place shows one, two or three of them, so its strength can
/// be counted and not only seen as a deeper red.
const List<(double, double)> hurtRings = [(1.12, .34), (.72, .5), (.4, .95)];

/// Both sides of the body with [levels] marked, for paper.
String bodySvg(Map<String, int> levels) {
  final out = StringBuffer(
    '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${bodyWidth * 2} '
    '$bodyHeight">',
  );
  String hex(int colour) =>
      '#${(colour & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
  for (final (side, layers) in [
    (BodySide.front, bodyFront),
    (BodySide.back, bodyBack),
  ]) {
    final dx = side == BodySide.front ? 0 : bodyWidth;
    out.write('<g transform="translate($dx 0)">');
    for (final (paint, d) in layers) {
      final parts = paint.split(' ');
      out.write(
        parts.length == 2
            ? '<path d="$d" fill="none" stroke-linecap="round" stroke-width='
                  '"${parts[1]}" stroke="${hex(bodyColours[parts[0].substring(2)]!)}"/>'
            : '<path d="$d" fill="${hex(bodyColours[paint]!)}"/>',
      );
    }
    for (final place in bodyPlaces) {
      final level = levels[place.id];
      if (level == null || place.side != side) continue;
      for (final (reach, alpha) in hurtRings.take(level)) {
        out.write(
          '<ellipse cx="${place.x}" cy="${place.y}" rx="${place.rx * reach}" '
          'ry="${place.ry * reach}" fill="${hex(hurtColour)}" '
          'fill-opacity="$alpha"/>',
        );
      }
    }
    out.write('</g>');
  }
  out.write('</svg>');
  return out.toString();
}
