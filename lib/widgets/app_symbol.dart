import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../core/theme/app_symbols.g.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Symbols
//
// The pictures beside things a person records. Unlike the one-line icons of the
// interface (`AppIcons`), a symbol shows the thing itself in its own colours:
// where on the body it hurts, what the face is doing, the object in question. No
// two meanings share one.
//
// Flat shapes on a pale disc, from `tool/symbols/svg`; see DESIGN.md, "Symbols".
// ─────────────────────────────────────────────────────────────────────────────

class AppSymbol extends StatelessWidget {
  const AppSymbol(this.name, {super.key, this.size = 32, this.muted = false});

  /// A key of [appSymbols].
  final String name;

  /// The diameter of the disc.
  final double size;

  /// Paler, for something that cannot be chosen.
  final bool muted;

  static bool has(String? name) => appSymbols.containsKey(name);

  @override
  Widget build(BuildContext context) {
    assert(has(name), 'No symbol called $name');
    return ExcludeSemantics(
      child: CustomPaint(
        size: Size.square(size),
        painter: _SymbolPainter(
          name,
          dark: Theme.of(context).brightness == Brightness.dark,
          muted: muted,
        ),
      ),
    );
  }
}

class _SymbolPainter extends CustomPainter {
  const _SymbolPainter(this.name, {required this.dark, required this.muted});

  final String name;
  final bool dark;
  final bool muted;

  @override
  void paint(Canvas canvas, Size size) {
    final picture = _Drawing.of(name, dark: dark, muted: muted);
    if (picture == null) return;
    canvas
      ..save()
      ..scale(size.width / 48, size.height / 48)
      ..drawPicture(picture)
      ..restore();
  }

  @override
  bool shouldRepaint(_SymbolPainter old) =>
      old.name != name || old.dark != dark || old.muted != muted;
}

/// Each symbol recorded once, the first time it is shown.
abstract final class _Drawing {
  static final Map<(String, bool, bool), ui.Picture?> _pictures = {};

  static ui.Picture? of(
    String name, {
    required bool dark,
    required bool muted,
  }) => _pictures[(name, dark, muted)] ??= _record(name, dark, muted);

  static ui.Picture? _record(String name, bool dark, bool muted) {
    final source = appSymbols[name];
    if (source == null) return null;
    final parts = source.split('|');
    final (light, night) = symbolDiscs[parts.first]!;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    const disc = Rect.fromLTWH(0, 0, 48, 48);
    Color shade(int value) {
      final colour = Color(value);
      return muted ? colour.withValues(alpha: colour.a * 0.45) : colour;
    }

    canvas
      ..clipRRect(RRect.fromRectAndRadius(disc, const Radius.circular(24)))
      ..drawRect(disc, Paint()..color = Color(dark ? night : light));
    for (final layer in parts.skip(1)) {
      final split = layer.indexOf(':');
      final paint = layer.substring(0, split).split(' ');
      final stroke = paint.first.startsWith('l-');
      final colour = shade(
        symbolColours[stroke ? paint.first.substring(2) : paint.first]!,
      );
      canvas.drawPath(
        _path(layer.substring(split + 1)),
        stroke
            ? (Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = double.parse(paint[1])
                ..strokeCap = StrokeCap.round
                ..strokeJoin = StrokeJoin.round
                ..color = colour)
            : (Paint()..color = colour),
      );
    }
    return recorder.endRecording();
  }

  static final RegExp _step = RegExp('([MLCZ])([^MLCZ]*)');

  static Path _path(String source) {
    final path = Path();
    for (final match in _step.allMatches(source)) {
      final text = match[2]!.trim();
      final n = text.isEmpty
          ? const <double>[]
          : [for (final part in text.split(' ')) double.parse(part)];
      switch (match[1]) {
        case 'M':
          path.moveTo(n[0], n[1]);
        case 'L':
          path.lineTo(n[0], n[1]);
        case 'C':
          path.cubicTo(n[0], n[1], n[2], n[3], n[4], n[5]);
        default:
          path.close();
      }
    }
    return path;
  }
}
