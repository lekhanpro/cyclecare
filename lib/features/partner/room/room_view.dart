import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_motion.dart';
import '../../pet/presentation/baked_scenery.dart';
import 'room_art.dart';
import 'room_light.dart';
import 'room_page.dart' show RoomScope;
import 'room_painters.dart';
import 'room_picture.dart';

/// The room at the top of a page: what is outside, the wall with its window, the
/// curtains, and in front of them [children], placed by [RoomPlace].
///
/// It takes a light and nothing else about the day, so it cannot say anything. See
/// [RoomLight.of].
class RoomView extends StatelessWidget {
  const RoomView({
    super.key,
    required this.light,
    required this.width,
    this.room = 'today',
    this.scroll,
    this.words,
    this.children = const [],
    this.opens = false,
    this.detail = 1,
  });

  final RoomLight light;

  /// Of the room as drawn. Everything in it goes with this, words excepted.
  final double width;

  /// In the manifest.
  final String room;

  /// How far the page has gone, for the depth. Null holds it still.
  final ValueNotifier<double>? scroll;

  /// Stands in the window, on the sky.
  final Widget? words;

  /// In the room's own logical pixels, see [RoomPlace].
  final List<Widget> children;

  /// Whether the curtains may part when it opens. They do so once a day.
  final bool opens;

  /// Less than 1 for a room seen from close by, so that it uses the pictures that
  /// are in memory already.
  final double detail;

  static double scaleOf(double width) => width / RoomFrame.width;

  static RoomFrame frameOf([String room = 'today']) =>
      RoomArt.now.value.rooms[room]?.frame ??
      (room == 'us' ? _usFrame : const RoomFrame());

  static const _usFrame = RoomFrame(
    size: Size(412, 490),
    centre: Offset(206, 196),
    glass: 98,
    frame: 118,
    back: 470,
    front: 470,
    edge: 470,
    names: 480,
    candle: Offset(206, 376),
  );

  @override
  Widget build(BuildContext context) =>
      _WallFirst(builder: (context, wall) => _room(context, wall));

  Widget _room(
    BuildContext context,
    ValueNotifier<bool> wall,
  ) => ValueListenableBuilder(
    valueListenable: RoomArt.now,
    builder: (context, art, _) {
      final plan = art.rooms[room];
      final view = art.rooms['today'];
      final frame = frameOf(room);
      final k = scaleOf(width);
      final behind = <Widget>[], front = <Widget>[];

      Widget picture(
        RoomLayer layer,
        Rect box, {
        WidgetBuilder? orElse,
        VoidCallback? onReady,
      }) => RoomPicture(
        file: layer.files.of(light),
        size: box.size,
        sharpness: layer.z < 6 ? 2 : 3,
        detail: detail,
        orElse: orElse,
        onReady: onReady,
      );

      // Outside. Another room looks out of its own window at the same lake.
      if (view != null) {
        final from = view.frame;
        final s = frame.glass / from.glass;
        for (final layer in view.layers.where((l) => l.z < 6)) {
          final box = Rect.fromCenter(
            center: (frame.centre + (layer.rect.center - from.centre) * s) * k,
            width: layer.rect.width * s * k,
            height: layer.rect.height * s * k,
          );
          behind.add(
            _Drift(
              scroll: scroll,
              pace: layer.pace,
              limit: (layer.rect.width / 2 - from.glass) * s * k * .9,
              box: box,
              child: picture(layer, box),
            ),
          );
        }
      } else {
        final box = Rect.fromCircle(
          center: frame.centre * k,
          radius: frame.glass * 1.23 * k,
        );
        behind
          ..add(
            _Drift(
              scroll: scroll,
              pace: .6,
              limit: frame.glass * .2 * k,
              box: box,
              child: _Baked(light: light, painter: RoomViewPainter(light)),
            ),
          )
          ..add(
            Positioned.fromRect(
              rect: Rect.fromCircle(
                center: frame.centre * k,
                radius: frame.glass * k,
              ),
              child: CustomPaint(painter: RoomGlassPainter(light)),
            ),
          );
      }

      final whole = Offset.zero & frame.size * k;
      if (plan == null) {
        front.add(
          Positioned.fromRect(
            rect: whole,
            child: _Baked(
              light: light,
              painter: RoomWallPainter(light, frame, sill: room == 'today'),
            ),
          ),
        );
        if (room == 'us') {
          front.add(
            Positioned.fromRect(
              rect: whole,
              child: _Baked(light: light, painter: RoomTablePainter(light)),
            ),
          );
        }
      } else {
        for (final layer in plan.layers.where((l) => l.z >= 6)) {
          final box = Rect.fromLTWH(
            layer.rect.left * k,
            layer.rect.top * k,
            layer.rect.width * k,
            layer.rect.height * k,
          );
          final curtain = layer.name.startsWith('curtain');
          final shown = picture(
            layer,
            box,
            onReady: layer.name == 'wall' ? () => wall.value = true : null,
            orElse: layer.name == 'wall'
                ? (_) => CustomPaint(
                    size: box.size,
                    painter: RoomWallPainter(light, frame),
                  )
                : null,
          );
          front.add(
            _Drift(
              scroll: scroll,
              pace: layer.pace,
              limit: 14 * k,
              box: box,
              child: curtain && opens
                  ? _Curtain(left: layer.name.endsWith('_l'), child: shown)
                  : shown,
            ),
          );
        }
      }

      return SizedBox.fromSize(
        size: whole.size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            ExcludeSemantics(
              child: IgnorePointer(
                child: SizedBox.fromSize(
                  size: whole.size,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      // Files come one by one in a browser. Without the wall
                      // the lake would hang in the room as a square.
                      if (kIsWeb && plan != null)
                        ValueListenableBuilder(
                          valueListenable: wall,
                          builder: (context, there, outside) => Visibility(
                            visible: there,
                            maintainState: true,
                            child: outside!,
                          ),
                          child: Stack(
                            clipBehavior: Clip.none,
                            fit: StackFit.expand,
                            children: behind,
                          ),
                        )
                      else
                        ...behind,
                      ...front,
                    ],
                  ),
                ),
              ),
            ),
            if (light != RoomLight.night)
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: RoomVeil(light, words == null ? null : frame, k),
                  ),
                ),
              ),
            if (words != null)
              Positioned.fromRect(
                rect: Rect.fromCircle(
                  center: frame.centre * k,
                  radius: frame.glass * k,
                ),
                child: words!,
              ),
            // The wall runs out into the page without an edge.
            Positioned(
              left: 0,
              right: 0,
              bottom: -150 * k,
              height: 196 * k,
              child: IgnorePointer(
                child: _Foot(light: light, full: 46 / 196),
              ),
            ),
            RoomScale(
              scale: k,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  SizedBox.fromSize(size: whole.size),
                  ...children,
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
}

/// How large the room is drawn, for what stands in it.
class RoomScale extends InheritedWidget {
  const RoomScale({super.key, required this.scale, required super.child});
  final double scale;

  static double of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<RoomScale>()?.scale ?? 1;

  @override
  bool updateShouldNotify(RoomScale old) => old.scale != scale;
}

/// Puts [child] with the middle of its foot at [foot], in the room's own pixels.
class RoomPlace extends StatelessWidget {
  const RoomPlace({
    super.key,
    required this.foot,
    required this.size,
    required this.child,
  });
  final Offset foot;

  /// In the room's own pixels too.
  final Size size;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final k = RoomScale.of(context);
    return Positioned(
      left: (foot.dx - size.width / 2) * k,
      top: (foot.dy - size.height) * k,
      width: size.width * k,
      height: size.height * k,
      child: child,
    );
  }
}

/// A layer that goes by at its own pace. Only a transform changes while the page
/// scrolls; nothing is built or painted again.
class _Drift extends StatelessWidget {
  const _Drift({
    required this.scroll,
    required this.pace,
    required this.limit,
    required this.box,
    required this.child,
  });
  final ValueNotifier<double>? scroll;
  final double pace;
  final double limit;
  final Rect box;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final layer = RepaintBoundary(child: child);
    final scroll = this.scroll;
    final still = scroll == null || pace == 1 || Motion.of(context).reduced;
    return Positioned.fromRect(
      rect: box,
      child: still
          ? layer
          : ValueListenableBuilder(
              valueListenable: scroll,
              child: layer,
              builder: (context, at, child) => Transform.translate(
                // Slower than the page is a step back towards where it was.
                offset: Offset(
                  0,
                  (math.max(0, at) * (1 - pace) * .35).clamp(-limit, limit),
                ),
                child: child,
              ),
            ),
    );
  }
}

/// Painted scenery of one light over the last one.
class _Baked extends StatelessWidget {
  const _Baked({required this.light, required this.painter});
  final RoomLight light;
  final CustomPainter painter;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: Motion.of(context)(const Duration(milliseconds: 1200)),
    switchInCurve: AppCurves.fade,
    switchOutCurve: const Threshold(1),
    layoutBuilder: (child, before) =>
        Stack(fit: StackFit.expand, children: [...before, ?child]),
    child: SizedBox.expand(
      key: ValueKey(light),
      child: BakedScenery(painter: painter),
    ),
  );
}

/// One side of the curtains, drawn back when the room is first opened on a day.
/// The day is kept in memory only: nothing says when the app was opened.
class _Curtain extends StatefulWidget {
  const _Curtain({required this.left, required this.child});
  final bool left;
  final Widget child;

  @override
  State<_Curtain> createState() => _CurtainState();
}

class _CurtainState extends State<_Curtain>
    with SingleTickerProviderStateMixin {
  static final Map<bool, DateTime> _drawn = {};

  late final AnimationController _open;
  late final Animation<double> _eased;
  bool _asked = false;

  @override
  void initState() {
    super.initState();
    _open = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1050),
      value: 1,
    );
    _eased = CurvedAnimation(parent: _open, curve: AppCurves.inOut);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_asked) return;
    _asked = true;
    final now = DateTime.now();
    final day = DateTime(now.year, now.month, now.day);
    if (_drawn[widget.left] == day || Motion.of(context).reduced) return;
    _drawn[widget.left] = day;
    _open.forward(from: 0);
  }

  @override
  void dispose() {
    _open.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _eased,
    child: widget.child,
    builder: (context, child) => _open.isCompleted
        ? child!
        : Transform.scale(
            scaleX: 1.95 - .95 * _eased.value,
            alignment: widget.left
                ? Alignment.centerLeft
                : Alignment.centerRight,
            child: child,
          ),
  );
}

/// Dusk is as bright as white words. A little less light on the wall, more behind
/// the title, and a deeper sky behind words in the window.
class RoomVeil extends CustomPainter {
  const RoomVeil(this.light, this.frame, this.scale);
  final RoomLight light;

  /// Null without words in the window.
  final RoomFrame? frame;
  final double scale;

  static const Color colour = Color(0xFF2B1730);
  static const double wall = .11;

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    if (light != RoomLight.dusk) {
      // By day the words are dark: a little more light on the curtain behind the
      // title. It is gone before the window.
      final top = Rect.fromLTWH(0, 0, size.width, 150 * scale);
      final pale = light == RoomLight.day
          ? const Color(0xFFFFF3E2)
          : const Color(0xFFFFD9B8);
      canvas.drawRect(
        top,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              pale.withValues(alpha: .46),
              pale.withValues(alpha: .42),
              pale.withValues(alpha: 0),
            ],
            stops: const [0, .56, 1],
          ).createShader(top),
      );
      return;
    }
    final window = frame;
    final glass = window == null
        ? null
        : Rect.fromCircle(
            center: window.centre * scale,
            radius: window.glass * scale,
          );
    canvas.drawRect(
      box,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            colour.withValues(alpha: .34),
            colour.withValues(alpha: .28),
            colour.withValues(alpha: wall),
            colour.withValues(alpha: wall),
          ],
          stops: const [0, .13, .28, 1],
        ).createShader(box),
    );
    if (glass == null) return;
    canvas.drawOval(
      glass,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFF231A48).withValues(alpha: .10),
            const Color(0xFF231A48).withValues(alpha: .40),
            const Color(0xFF231A48).withValues(alpha: .40),
            const Color(0xFF231A48).withValues(alpha: 0),
          ],
          stops: const [0, .26, .46, .66],
        ).createShader(glass),
    );
  }

  @override
  bool shouldRepaint(RoomVeil old) =>
      old.light != light || old.frame != frame || old.scale != scale;
}

class _Foot extends StatelessWidget {
  const _Foot({required this.light, required this.full});
  final RoomLight light;

  /// How far down the picture ends. From there it thins out over the page, whose
  /// own soft light moves under it.
  final double full;

  @override
  Widget build(BuildContext context) {
    final foot =
        context.dependOnInheritedWidgetOfExactType<RoomScope>()?.foot ??
        RoomPalette.of(light).wall.last;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [foot.withValues(alpha: 0), foot, foot.withValues(alpha: 0)],
          stops: [0, full, 1],
        ),
      ),
    );
  }
}

/// The lake through a round pane of its own, for a door or a picture.
class RoomOutlook extends StatelessWidget {
  const RoomOutlook({super.key, required this.light, required this.radius});
  final RoomLight light;
  final double radius;

  @override
  Widget build(BuildContext context) => ClipOval(
    child: SizedBox.square(
      dimension: radius * 2,
      child: ValueListenableBuilder(
        valueListenable: RoomArt.now,
        builder: (context, art, _) {
          final view = art.rooms['today'];
          if (view == null) {
            return CustomPaint(
              painter: RoomViewPainter(light),
              foregroundPainter: RoomGlassPainter(light),
            );
          }
          final s = radius / view.frame.glass;
          return Stack(
            children: [
              for (final layer in view.layers.where((l) => l.z < 6))
                Positioned(
                  left: radius + (layer.rect.left - view.frame.centre.dx) * s,
                  top: radius + (layer.rect.top - view.frame.centre.dy) * s,
                  child: RoomPicture(
                    file: layer.files.of(light),
                    size: layer.rect.size * s,
                    sharpness: 2,
                  ),
                ),
            ],
          );
        },
      ),
    ),
  );
}

/// Remembers whether the wall of a room has come.
class _WallFirst extends StatefulWidget {
  const _WallFirst({required this.builder});
  final Widget Function(BuildContext context, ValueNotifier<bool> wall) builder;

  @override
  State<_WallFirst> createState() => _WallFirstState();
}

class _WallFirstState extends State<_WallFirst> {
  final _wall = ValueNotifier(false);

  @override
  void dispose() {
    _wall.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _wall);
}
