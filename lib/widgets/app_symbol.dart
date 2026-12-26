import 'package:flutter/material.dart';

import '../core/theme/app_symbols.g.dart';
import '../core/theme/app_tones.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Symbols
//
// The pictures beside things a person records. Unlike the one-line icons of the
// interface (`AppIcons`), a symbol shows the thing itself: where on the body it
// hurts, what the face is doing, the object in question. No two meanings share
// one, and each is always shown whole.
//
// Drawn in two tones from `tool/symbols/svg`; see DESIGN.md, "Symbols".
// ─────────────────────────────────────────────────────────────────────────────

class AppSymbol extends StatelessWidget {
  const AppSymbol(
    this.name, {
    super.key,
    this.size = 30,
    this.tone = AppTone.neutral,
    this.muted = false,
  });

  /// A key of [appSymbols].
  final String name;
  final double size;
  final AppTone tone;

  /// Line only, for something that cannot be chosen.
  final bool muted;

  static bool has(String? name) => appSymbols.containsKey(name);

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    assert(has(name), 'No symbol called $name');
    return ExcludeSemantics(
      child: CustomPaint(
        size: Size.square(size),
        painter: _SymbolPainter(name, tone, brightness, muted),
      ),
    );
  }
}

class _SymbolPainter extends CustomPainter {
  const _SymbolPainter(this.name, this.tone, this.brightness, this.muted);

  final String name;
  final AppTone tone;
  final Brightness brightness;
  final bool muted;

  @override
  void paint(Canvas canvas, Size size) {
    final layers = _Drawing.of(name);
    if (layers.isEmpty) return;
    final roles = tone.resolve(brightness);
    canvas
      ..save()
      ..scale(size.width / 48, size.height / 48);
    for (final (kind, path) in layers) {
      if (muted && kind != 'l') continue;
      canvas.drawPath(path, switch (kind) {
        'l' =>
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round
            ..color = roles.symbolLine,
        's' => Paint()..color = roles.solid,
        'p' => Paint()..color = roles.symbolPaper,
        'i' => Paint()..color = roles.symbolLine,
        _ => Paint()..color = roles.symbolSoft,
      });
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SymbolPainter old) =>
      old.name != name ||
      old.tone != tone ||
      old.brightness != brightness ||
      old.muted != muted;
}

/// The paths of each symbol, read from text the first time it is shown.
abstract final class _Drawing {
  static final Map<String, List<(String, Path)>> _read = {};

  static List<(String, Path)> of(String name) =>
      _read[name] ??= _parse(appSymbols[name] ?? '');

  static List<(String, Path)> _parse(String source) => [
    if (source.isNotEmpty)
      for (final layer in source.split('|'))
        (layer[0], _path(layer.substring(2))),
  ];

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
