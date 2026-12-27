import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/calendar_day.dart';
import '../../../widgets/widgets.dart';
import '../../widgets/domain/home_widget_snapshot.dart';
import '../data/system_bridge.dart';
import '../domain/app_look.dart';
import 'look_picture.dart';

// ─────────────────────────────────────────────────────────────────────────────
// The home screen widgets, drawn in the app
//
// A launcher draws the real ones from Android layouts (widget/WidgetFaces.kt).
// These show the same snapshot with the same shapes and colours, for the page
// where one is chosen. `widget_palette_test.dart` holds the colours together.
// ─────────────────────────────────────────────────────────────────────────────

/// The colours of res/values/colors.xml and res/values-night/colors.xml.
class WidgetPalette {
  const WidgetPalette._(this._dark);

  factory WidgetPalette.of(BuildContext context) =>
      WidgetPalette._(Theme.of(context).brightness == Brightness.dark);

  final bool _dark;

  /// Name in the resources, without `widget_`, to light and dark.
  static const Map<String, (int, int)> colours = {
    'glass_top': (0xD9FFFFFF, 0xCC322B3A),
    'glass_center': (0xCCFFF7FA, 0xCC241F2B),
    'glass_bottom': (0xC7FBE6EE, 0xCC1B1622),
    'glass_glow': (0x8CFFFFFF, 0x24FFFFFF),
    'glass_blush': (0x40F2A7BF, 0x33C77BA0),
    'glass_rim': (0xF2FFFFFF, 0x4DFFFFFF),
    'glass_edge': (0x1F5A3A49, 0x40000000),
    'text_primary': (0xFF2A1F27, 0xFFF8EEF3),
    'text_secondary': (0xFF4A3944, 0xFFDDD1D9),
    'button_fill': (0xFFA9536E, 0xFFE2A7BF),
    'button_text': (0xFFFFFFFF, 0xFF32212A),
    'phase_menstrual': (0xFFCC758D, 0xFFD88DA6),
    'phase_follicular': (0xFF4B7868, 0xFFACD1B9),
    'phase_ovulation': (0xFF8371B0, 0xFFBAACDF),
    'phase_luteal': (0xFF793F58, 0xFFE2A7BF),
    'phase_neutral': (0xFF8E7F89, 0xFFA89AA3),
    'mark_period': (0xFFA9536E, 0xFFD88DA6),
    'on_period': (0xFFFFFFFF, 0xFF32212A),
    'mark_fertile': (0xFF6F9C8A, 0xFF86B79C),
    'mark_fertile_soft': (0x8CB9D6C6, 0x73466A58),
    'mark_ovulation': (0xFF8371B0, 0xFFBAACDF),
    'ring_track': (0x335A4752, 0x33FFFFFF),
    'ring_marker': (0xFFFFFFFF, 0xFFFFF6FA),
    'ring_marker_edge': (0xFF793F58, 0xFF2A2230),
    'choice_fill': (0x66FFFFFF, 0x1FFFFFFF),
    'choice_on': (0xE6F9DDE6, 0x80613C4C),
  };

  Color operator [](String name) {
    final (light, dark) = colours[name]!;
    return Color(_dark ? dark : light);
  }
}

/// One widget at the size it has on a phone, with today's [entry]. Null draws
/// the plain face, which says nothing.
class HomeWidgetPreview extends StatelessWidget {
  const HomeWidgetPreview({
    super.key,
    required this.kind,
    required this.look,
    required this.snapshot,
    required this.today,
  });

  final HomeWidgetKind kind;
  final AppLook look;
  final HomeWidgetSnapshot? snapshot;
  final DateTime today;

  static Size sizeOf(HomeWidgetKind kind) => switch (kind) {
    HomeWidgetKind.ring || HomeWidgetKind.countdown => const Size(156, 156),
    HomeWidgetKind.week => const Size(302, 104),
    HomeWidgetKind.quickLog => const Size(302, 172),
    HomeWidgetKind.overview => const Size(302, 136),
    HomeWidgetKind.companion => const Size(252, 136),
  };

  @override
  Widget build(BuildContext context) {
    final size = sizeOf(kind);
    final data = snapshot;
    final entry = data == null || data.discreet ? null : data.entryFor(today);
    final palette = WidgetPalette.of(context);
    final face = entry == null
        ? _Plain(look: look)
        : switch (kind) {
            HomeWidgetKind.ring when entry.ring != null => _Ring(
              ring: entry.ring!,
              size: size.shortestSide - 20,
            ),
            HomeWidgetKind.ring || HomeWidgetKind.countdown => _Countdown(
              entry: entry,
            ),
            HomeWidgetKind.week => _Week(
              entry: entry,
              today: today,
              weekStart: data!.weekStart,
            ),
            HomeWidgetKind.quickLog => _QuickLog(items: data!.quick),
            HomeWidgetKind.overview => _Overview(entry: entry),
            HomeWidgetKind.companion when data!.companion != null => _Companion(
              companion: data.companion!,
              line: entry.line,
            ),
            HomeWidgetKind.companion => _Plain(look: look),
          };
    // A picture of a thing with a size of its own, so its words do not grow
    // with the page. On the home screen they follow the phone's text size.
    return ExcludeSemantics(
      child: MediaQuery.withNoTextScaling(
        child: SizedBox.fromSize(
          size: size,
          child: _Pane(palette: palette, child: face),
        ),
      ),
    );
  }
}

/// res/drawable/cyclecare_widget_glass.xml.
class _Pane extends StatelessWidget {
  const _Pane({required this.palette, required this.child});

  final WidgetPalette palette;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(26);
    final glow = palette['glass_glow'];
    final blush = palette['glass_blush'];
    Widget layer(Gradient gradient, Widget child) => DecoratedBox(
      decoration: BoxDecoration(borderRadius: radius, gradient: gradient),
      child: child,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        border: Border.all(color: palette['glass_edge'], width: 0.75),
      ),
      child: layer(
        LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            palette['glass_top'],
            palette['glass_center'],
            palette['glass_bottom'],
          ],
        ),
        layer(
          RadialGradient(
            center: const Alignment(0.9, 1.1),
            radius: 1,
            colors: [blush, blush.withValues(alpha: 0)],
          ),
          layer(
            RadialGradient(
              center: const Alignment(-0.8, -1),
              radius: 0.95,
              colors: [glow, glow.withValues(alpha: 0)],
            ),
            DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: radius,
                border: Border.all(color: palette['glass_rim'], width: 1.25),
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

TextStyle _style(
  double size,
  Color color, {
  FontWeight weight = FontWeight.w400,
  double height = 1.2,
}) => AppTextStyles.body(
  fontSize: size,
  height: height,
  fontWeight: weight,
).copyWith(color: color);

class _Plain extends StatelessWidget {
  const _Plain({required this.look});

  final AppLook look;

  @override
  Widget build(BuildContext context) {
    final palette = WidgetPalette.of(context);
    return Padding(
      padding: const EdgeInsets.all(14),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            LookPicture(look, size: 40),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  look.appName,
                  style: _style(
                    15,
                    palette['text_primary'],
                    weight: FontWeight.w600,
                  ),
                ),
                Text(
                  'Tap to open',
                  style: _style(13, palette['text_secondary']),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Ring extends StatelessWidget {
  const _Ring({required this.ring, required this.size});

  final HomeWidgetRing ring;
  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = WidgetPalette.of(context);
    return Center(
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _RingPainter(ring, palette),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (size >= 84)
                  Text('Day', style: _style(12, palette['text_secondary'])),
                Text(
                  '${ring.day}',
                  style: _style(
                    size / 3.4,
                    palette['text_primary'],
                    weight: FontWeight.w600,
                    height: 1.1,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The same geometry as WidgetArt.ring.
class _RingPainter extends CustomPainter {
  const _RingPainter(this.ring, this.palette);

  final HomeWidgetRing ring;
  final WidgetPalette palette;

  @override
  void paint(Canvas canvas, Size area) {
    final size = area.shortestSide;
    final width = size * 0.092;
    final box = (Offset.zero & area).deflate(width * 0.85);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;
    final step = 2 * math.pi / ring.length;
    final radius = box.width / 2;
    final cap = width / 2 / radius;
    void days(int from, int to, String color) {
      if (from <= 0 || to < from) return;
      final sweep = (math.min(to, ring.length) - from + 1) * step - cap * 2;
      canvas.drawArc(
        box,
        -math.pi / 2 + (from - 1) * step + cap,
        math.max(0.002, sweep),
        false,
        paint..color = palette[color],
      );
    }

    canvas.drawOval(box, paint..color = palette['ring_track']);
    days(1, ring.period, 'mark_period');
    days(ring.fertileFrom, ring.fertileTo, 'mark_fertile');
    days(ring.ovulation, ring.ovulation, 'mark_ovulation');
    final angle =
        -math.pi / 2 + (math.min(ring.day, ring.length) - 0.5) * step;
    final at = area.center(Offset.zero) + Offset.fromDirection(angle, radius);
    canvas
      ..drawCircle(at, width * 0.78, Paint()..color = palette['ring_marker_edge'])
      ..drawCircle(at, width * 0.56, Paint()..color = palette['ring_marker']);
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.ring != ring || old.palette._dark != palette._dark;
}

/// The same geometry as WidgetArt.bar.
class _BarPainter extends CustomPainter {
  const _BarPainter(this.ring, this.palette);

  final HomeWidgetRing ring;
  final WidgetPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    const half = 3.0;
    final middle = size.height / 2;
    final step = (size.width - middle * 2) / ring.length;
    void days(int from, int to, String color) {
      if (from <= 0 || to < from) return;
      canvas.drawRRect(
        RRect.fromLTRBR(
          middle + (from - 1) * step,
          middle - half,
          middle + math.min(to, ring.length) * step,
          middle + half,
          const Radius.circular(half),
        ),
        Paint()..color = palette[color],
      );
    }

    days(1, ring.length, 'ring_track');
    days(1, ring.period, 'mark_period');
    days(ring.fertileFrom, ring.fertileTo, 'mark_fertile');
    days(ring.ovulation, ring.ovulation, 'mark_ovulation');
    final at = Offset(
      middle + (math.min(ring.day, ring.length) - 0.5) * step,
      middle,
    );
    canvas
      ..drawCircle(at, half * 2, Paint()..color = palette['ring_marker_edge'])
      ..drawCircle(at, half * 1.45, Paint()..color = palette['ring_marker']);
  }

  @override
  bool shouldRepaint(_BarPainter old) =>
      old.ring != ring || old.palette._dark != palette._dark;
}

class _Words extends StatelessWidget {
  const _Words({required this.entry, required this.big, this.detail = false});

  final HomeWidgetEntry entry;
  final double big;
  final bool detail;

  @override
  Widget build(BuildContext context) {
    final palette = WidgetPalette.of(context);
    final quiet = _style(13, palette['text_secondary']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: palette['phase_${entry.phase}'],
                shape: BoxShape.circle,
              ),
              child: const SizedBox.square(dimension: 8),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                entry.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: quiet,
              ),
            ),
          ],
        ),
        if (entry.big.isNotEmpty)
          Text(
            entry.big,
            maxLines: 1,
            style: _style(
              big,
              palette['text_primary'],
              weight: FontWeight.w600,
              height: 1.15,
            ),
          ),
        Text(
          entry.subtitle,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: quiet,
        ),
        if (detail && entry.detail.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              entry.detail,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: quiet,
            ),
          ),
      ],
    );
  }
}

class _Countdown extends StatelessWidget {
  const _Countdown({required this.entry});

  final HomeWidgetEntry entry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(16),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _Words(entry: entry, big: 44),
        if (entry.ring case final ring?) ...[
          const SizedBox(height: 10),
          CustomPaint(
            size: const Size(double.infinity, 14),
            painter: _BarPainter(ring, WidgetPalette.of(context)),
          ),
        ],
      ],
    ),
  );
}

class _Overview extends StatelessWidget {
  const _Overview({required this.entry});

  final HomeWidgetEntry entry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(14),
    child: Row(
      children: [
        if (entry.ring case final ring?) ...[
          _Ring(ring: ring, size: 92),
          const SizedBox(width: 14),
        ],
        Expanded(child: _Words(entry: entry, big: 30, detail: true)),
      ],
    ),
  );
}

class _Week extends StatelessWidget {
  const _Week({
    required this.entry,
    required this.today,
    required this.weekStart,
  });

  final HomeWidgetEntry entry;
  final DateTime today;
  final int weekStart;

  static const _letters = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  @override
  Widget build(BuildContext context) {
    final palette = WidgetPalette.of(context);
    final since = (today.weekday - weekStart + 7) % 7;
    return Padding(
      padding: const EdgeInsets.all(10),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            entry.big.isEmpty
                ? 'This week'
                : '${entry.title} ${entry.big} ${entry.subtitle}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _style(
              13,
              palette['text_primary'],
              weight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: _day(
                    palette,
                    addCalendarDays(today, i - since),
                    entry.week[6 - since + i],
                    isToday: i == since,
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _day(
    WidgetPalette palette,
    DateTime day,
    String mark, {
    required bool isToday,
  }) {
    final kind = mark.toLowerCase();
    final logged = mark != kind || mark == HomeWidgetMark.logged;
    return Column(
      children: [
        Text(
          _letters[day.weekday - 1],
          style: _style(12, palette['text_secondary']),
        ),
        const SizedBox(height: 2),
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: isToday ? palette['choice_fill'] : null,
          ),
          child: CustomPaint(
            painter: _MarkPainter(kind, palette),
            child: SizedBox.square(
              dimension: 30,
              child: Center(
                child: Text(
                  '${day.day}',
                  style: _style(
                    14,
                    palette[kind == HomeWidgetMark.period
                        ? 'on_period'
                        : 'text_primary'],
                    weight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 3),
        DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: logged ? palette['text_secondary'] : Colors.transparent,
          ),
          child: const SizedBox.square(dimension: 4),
        ),
      ],
    );
  }
}

/// res/drawable/widget_mark_*.xml.
class _MarkPainter extends CustomPainter {
  const _MarkPainter(this.mark, this.palette);

  final String mark;
  final WidgetPalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    final fill = Paint();
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    switch (mark) {
      case HomeWidgetMark.period:
        canvas.drawCircle(
          center,
          radius,
          fill..color = palette['mark_period'],
        );
      case HomeWidgetMark.spotting:
        canvas.drawCircle(
          center,
          radius - 1,
          line..color = palette['mark_period'],
        );
      case HomeWidgetMark.expected:
        const dashes = 16;
        const turn = 2 * math.pi / dashes;
        for (var i = 0; i < dashes; i++) {
          canvas.drawArc(
            Rect.fromCircle(center: center, radius: radius - 0.75),
            i * turn,
            turn * 0.55,
            false,
            line
              ..strokeWidth = 1.5
              ..color = palette['mark_period'],
          );
        }
      case HomeWidgetMark.fertile:
        canvas.drawCircle(
          center,
          radius,
          fill..color = palette['mark_fertile_soft'],
        );
      case HomeWidgetMark.ovulation:
        canvas
          ..drawCircle(
            center,
            radius,
            fill..color = palette['mark_fertile_soft'],
          )
          ..drawCircle(
            center,
            radius - 1,
            line..color = palette['mark_ovulation'],
          );
    }
  }

  @override
  bool shouldRepaint(_MarkPainter old) =>
      old.mark != mark || old.palette._dark != palette._dark;
}

class _QuickLog extends StatelessWidget {
  const _QuickLog({required this.items});

  final List<HomeWidgetQuickItem> items;

  @override
  Widget build(BuildContext context) {
    final palette = WidgetPalette.of(context);
    Widget choice(HomeWidgetQuickItem item) => Expanded(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AppSymbol(item.symbol, size: 38),
          const SizedBox(height: 3),
          Text(
            item.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _style(12, palette['text_primary']),
          ),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Column(
        children: [
          const SizedBox(height: 2),
          Text(
            'How is today?',
            style: _style(
              13,
              palette['text_primary'],
              weight: FontWeight.w600,
            ),
          ),
          for (var row = 0; row < 2; row++)
            Expanded(
              child: Row(
                children: [
                  for (final item in items.skip(row * 4).take(4)) choice(item),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Companion extends StatelessWidget {
  const _Companion({required this.companion, required this.line});

  final HomeWidgetCompanion companion;
  final String line;

  @override
  Widget build(BuildContext context) {
    final palette = WidgetPalette.of(context);
    return Padding(
      padding: const EdgeInsets.all(10),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: Image.asset('assets/pets/still/${companion.asset}.webp'),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 3,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  line.isEmpty ? companion.name : line,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: _style(15, palette['text_primary']),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
