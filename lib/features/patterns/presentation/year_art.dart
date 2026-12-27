import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../stories/domain/story.dart' show StoryArt;
import '../../stories/presentation/story_art.dart' show StoryPicture;
import '../domain/year_story.dart';
import 'pattern_symbols.dart';

/// The tone of each page of the year.
AppTone yearTone(YearPageKind kind) => switch (kind) {
  YearPageKind.cover => AppTone.violet,
  YearPageKind.days => AppTone.teal,
  YearPageKind.cycles => AppTone.rose,
  YearPageKind.length => AppTone.rose,
  YearPageKind.mood => AppTone.peach,
  YearPageKind.symptom => AppTone.violet,
  YearPageKind.garden => AppTone.sage,
  YearPageKind.close => AppTone.honey,
};

/// The picture of one page, drawn from the year. Silent to a screen reader:
/// the words below say the same.
class YearPicture extends StatelessWidget {
  const YearPicture({
    super.key,
    required this.year,
    required this.page,
    this.showRecords = true,
  });

  final YearStory year;
  final YearPage page;

  /// False draws a plain sky in place of a picture that shows which moods or
  /// symptoms were logged.
  final bool showRecords;

  @override
  Widget build(BuildContext context) {
    final tone = yearTone(page.kind);
    if (page.kind == YearPageKind.close) {
      return StoryPicture(art: StoryArt.hills, tone: tone);
    }
    if (page.pictureShowsRecords && showRecords && page.labels.isNotEmpty) {
      return ExcludeSemantics(
        child: _Symbols(page: page, tone: tone),
      );
    }
    final plain = page.pictureShowsRecords;
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: YearArtPainter(
            kind: plain ? YearPageKind.cover : page.kind,
            plain: plain,
            year: year,
            tone: tone.of(context),
            dark: Theme.of(context).brightness == Brightness.dark,
          ),
        ),
      ),
    );
  }
}

/// The most logged moods or symptoms, as their pictures, largest first.
class _Symbols extends StatelessWidget {
  const _Symbols({required this.page, required this.tone});
  final YearPage page;
  final AppTone tone;

  @override
  Widget build(BuildContext context) {
    final roles = tone.of(context);
    final mood = page.kind == YearPageKind.mood;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: roles.wash,
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final unit = math.min(
            constraints.maxWidth / 4.2,
            constraints.maxHeight / 1.9,
          );
          return Center(
            child: Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.end,
              spacing: unit * 0.2,
              children: [
                for (final (i, item) in page.labels.indexed)
                  _Sized(
                    symbol: mood
                        ? moodSymbol(item.label)
                        : symptomSymbol(item.label),
                    size: unit * (i == 0 ? 1.25 : 0.85),
                    roles: roles,
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Sized extends StatelessWidget {
  const _Sized({required this.symbol, required this.size, required this.roles});
  final String? symbol;
  final double size;
  final ToneRoles roles;

  @override
  Widget build(BuildContext context) {
    if (symbol != null && AppSymbol.has(symbol)) {
      return AppSymbol(symbol!, size: size);
    }
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: roles.surface, shape: BoxShape.circle),
      child: Icon(AppIcons.tag, size: size * 0.45, color: roles.ink),
    );
  }
}

class YearArtPainter extends CustomPainter {
  YearArtPainter({
    required this.kind,
    required this.year,
    required this.tone,
    required this.dark,
    this.plain = false,
  });

  final YearPageKind kind;

  /// A sky with nothing from the records in it: no stars by month.
  final bool plain;
  final YearStory year;
  final ToneRoles tone;
  final bool dark;

  // Natural colours of the scene, the same in every tone.
  static const _rose = Color(0xFFE07A93);
  static const _peach = Color(0xFFF0A673);
  static const _violet = Color(0xFFA88BDB);
  static const _sage = Color(0xFF86B07B);
  static const _star = Color(0xFFFFF1C9);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    switch (kind) {
      case YearPageKind.cover:
        _sky(canvas, size, stars: !plain);
      case YearPageKind.days:
        _wash(canvas, size);
        _dots(canvas, size);
      case YearPageKind.cycles:
        _sky(canvas, size, stars: false);
        _moons(canvas, size);
      case YearPageKind.length:
        _wash(canvas, size);
        _lines(canvas, size);
      case YearPageKind.garden:
        _garden(canvas, size);
      case YearPageKind.mood || YearPageKind.symptom || YearPageKind.close:
        _sky(canvas, size, stars: true);
    }
  }

  void _wash(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: tone.wash,
        ).createShader(Offset.zero & size),
    );
  }

  /// Dusk over two hills. With [stars], one star for each month, bigger for
  /// more days logged in it, along an arc from left to right.
  void _sky(Canvas canvas, Size size, {required bool stars}) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: dark
              ? const [Color(0xFF1C1838), Color(0xFF3B2C55), Color(0xFF5B3D5E)]
              : const [Color(0xFF3D3770), Color(0xFF8C6FA8), Color(0xFFF2B8A0)],
        ).createShader(rect),
    );
    final w = size.width, h = size.height;
    // The moon, upper left, as light comes from there.
    final moon = Offset(w * 0.16, h * 0.2);
    final r = math.min(w, h) * 0.07;
    canvas.drawCircle(
      moon,
      r * 1.9,
      Paint()..color = _star.withValues(alpha: 0.10),
    );
    canvas.drawCircle(moon, r, Paint()..color = _star);
    if (stars) {
      final most = year.monthDays.fold<int>(1, math.max);
      for (final (i, n) in year.monthDays.indexed) {
        final t = year.monthDays.length == 1
            ? 0.5
            : i / (year.monthDays.length - 1);
        final x = w * (0.28 + 0.66 * t);
        final y = h * (0.42 - 0.26 * math.sin(math.pi * t));
        final s = r * (0.14 + 0.3 * (n / most));
        final paint = Paint()
          ..color = _star.withValues(alpha: n == 0 ? 0.35 : 1);
        canvas.drawCircle(
          Offset(x, y),
          s * 1.9,
          Paint()..color = _star.withValues(alpha: n == 0 ? 0.04 : 0.16),
        );
        _sparkle(canvas, Offset(x, y), s, paint);
      }
    }
    _hills(canvas, size);
  }

  void _sparkle(Canvas canvas, Offset c, double s, Paint paint) {
    final path = Path()
      ..moveTo(c.dx, c.dy - s * 1.6)
      ..quadraticBezierTo(c.dx, c.dy, c.dx + s * 1.6, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + s * 1.6)
      ..quadraticBezierTo(c.dx, c.dy, c.dx - s * 1.6, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - s * 1.6)
      ..close();
    canvas.drawPath(path, paint);
  }

  void _hills(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final back = Path()
      ..moveTo(0, h * 0.78)
      ..quadraticBezierTo(w * 0.3, h * 0.6, w * 0.62, h * 0.74)
      ..quadraticBezierTo(w * 0.85, h * 0.84, w, h * 0.7)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    final front = Path()
      ..moveTo(0, h * 0.9)
      ..quadraticBezierTo(w * 0.45, h * 0.74, w, h * 0.88)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      back,
      Paint()..color = dark ? const Color(0xFF34474A) : const Color(0xFF8DB69A),
    );
    canvas.drawPath(
      front,
      Paint()..color = dark ? const Color(0xFF2A3A3A) : const Color(0xFF6F9E7E),
    );
  }

  /// The year as dots, a column for each week, Monday at the top.
  void _dots(Canvas canvas, Size size) {
    final days = year.days;
    if (days.isEmpty) return;
    final lead = days.first.date.weekday - 1;
    final weeks = ((days.length + lead) / 7).ceil();
    final cell = math.min(size.width * 0.9 / weeks, size.height * 0.62 / 7);
    final left = (size.width - cell * weeks) / 2;
    final top = (size.height - cell * 7) / 2 - size.height * 0.04;
    final on = Paint()..color = tone.solid;
    final off = Paint()..color = tone.solid.withValues(alpha: 0.14);
    final period = Paint()..color = _rose;
    for (final (i, day) in days.indexed) {
      final at = i + lead;
      final c = Offset(
        left + (at ~/ 7 + 0.5) * cell,
        top + (at % 7 + 0.5) * cell,
      );
      canvas.drawCircle(
        c,
        cell * (day.logged ? 0.36 : 0.22),
        day.period ? period : (day.logged ? on : off),
      );
    }
  }

  /// A moon for every cycle, waxing along the arc.
  void _moons(Canvas canvas, Size size) {
    final n = math.max(1, math.min(year.story.cyclesRecorded, 14));
    final w = size.width, h = size.height;
    final r = math.min(w / (n * 2.6 + 2), h * 0.07);
    for (var i = 0; i < n; i++) {
      final t = n == 1 ? 0.5 : i / (n - 1);
      final c = Offset(
        w * (0.12 + 0.76 * t),
        h * (0.5 - 0.22 * math.sin(math.pi * t)),
      );
      canvas.drawCircle(
        c,
        r * 1.8,
        Paint()..color = _star.withValues(alpha: 0.12),
      );
      canvas.drawCircle(c, r, Paint()..color = _star);
      // The shadow side shrinks along the arc: the moon fills as it goes.
      final shade = Paint()
        ..color = (dark ? const Color(0xFF2C2446) : const Color(0xFF5E4C8A))
            .withValues(alpha: 0.85);
      canvas.save();
      canvas.clipPath(Path()..addOval(Rect.fromCircle(center: c, radius: r)));
      canvas.drawCircle(c.translate(-r * 2 * t - r * 0.35, 0), r, shade);
      canvas.restore();
    }
  }

  /// One line per finished cycle, its length to scale. A faint line marks
  /// the usual length. No range is drawn and nothing is marked as unusual.
  void _lines(Canvas canvas, Size size) {
    final lengths = year.cycleLengths;
    if (lengths.isEmpty) return;
    final longest = lengths.fold<int>(1, math.max).toDouble();
    final w = size.width, h = size.height;
    final rows = lengths.length;
    final gap = math.min(h * 0.7 / rows, 22.0);
    final top = (h - gap * rows) / 2;
    final paint = Paint()
      ..color = tone.solid
      ..strokeWidth = math.max(3, gap * 0.45)
      ..strokeCap = StrokeCap.round;
    final left = w * 0.1, span = w * 0.8;
    for (final (i, length) in lengths.indexed) {
      final y = top + (i + 0.5) * gap;
      canvas.drawLine(
        Offset(left, y),
        Offset(left + span * length / longest, y),
        paint,
      );
    }
    if (year.story.averageCycleLength case final average?) {
      final x = left + span * average / longest;
      canvas.drawLine(
        Offset(x, top - 6),
        Offset(x, top + gap * rows + 6),
        Paint()
          ..color = tone.ink.withValues(alpha: 0.5)
          ..strokeWidth = 2,
      );
    }
  }

  /// A garden: a flower for each logged day, months from left to right.
  void _garden(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: dark
              ? const [Color(0xFF223047), Color(0xFF3C4F5A)]
              : const [Color(0xFFBFE0F2), Color(0xFFF6E9D2)],
        ).createShader(rect),
    );
    final w = size.width, h = size.height;
    canvas.drawCircle(
      Offset(w * 0.15, h * 0.18),
      math.min(w, h) * 0.07,
      Paint()..color = dark ? _star : const Color(0xFFFFD98A),
    );
    final ground = Path()
      ..moveTo(0, h * 0.5)
      ..quadraticBezierTo(w * 0.5, h * 0.36, w, h * 0.5)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
      ground,
      Paint()..color = dark ? const Color(0xFF34503F) : const Color(0xFF9CC48A),
    );
    final days = year.days;
    if (days.isEmpty) return;
    final r = math.max(2.2, math.min(w, h) * 0.012);
    final stem = Paint()
      ..color = dark ? const Color(0xFF6E9A6A) : const Color(0xFF5E8A55)
      ..strokeWidth = math.max(1, r * 0.35);
    for (final (i, d) in days.indexed) {
      if (!d.logged) continue;
      // Placed by its day in the year; the jitter comes from the date, so
      // the same year always grows the same garden.
      final seed = d.date.year * 400 + d.date.month * 32 + d.date.day;
      final rand = math.Random(seed);
      final x =
          w * (0.04 + 0.92 * i / math.max(1, days.length - 1)) +
          (rand.nextDouble() - 0.5) * r * 3;
      final groundY = h * 0.5 - math.sin(math.pi * x / w) * h * 0.14 + r * 2;
      final y = groundY + rand.nextDouble() * (h - groundY - r * 4);
      final height = r * (2.5 + rand.nextDouble() * 2);
      canvas.drawLine(Offset(x, y), Offset(x, y - height), stem);
      final colour = d.period
          ? _rose
          : d.symptom
          ? _violet
          : d.mood
          ? _peach
          : _sage.withValues(alpha: 1);
      final head = Offset(x, y - height);
      final petal = Paint()..color = colour;
      for (var k = 0; k < 5; k++) {
        final a = k * 2 * math.pi / 5 + rand.nextDouble();
        canvas.drawCircle(
          head + Offset(math.cos(a), math.sin(a)) * r * 0.7,
          r * 0.62,
          petal,
        );
      }
      canvas.drawCircle(
        head,
        r * 0.42,
        Paint()..color = const Color(0xFFFFE7A3),
      );
    }
  }

  @override
  bool shouldRepaint(YearArtPainter old) =>
      old.kind != kind ||
      old.year != year ||
      old.dark != dark ||
      old.plain != plain;
}
