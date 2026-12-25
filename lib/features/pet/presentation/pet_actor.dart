import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';

import '../../../core/theme/app_motion.dart';
import '../pet_models.dart';
import '../rig/pet_assets.dart';
import '../rig/pet_painter.dart';
import '../rig/pet_rig_engine.dart' show PetRegion;
import 'pet_controller.dart';

/// Whether the companion holds still: the person's own choice for it, or the
/// app's motion setting when they left that alone.
bool companionHoldsStill(BuildContext context, CompanionMotion motion) =>
    switch (motion) {
      CompanionMotion.play => false,
      CompanionMotion.pause => true,
      CompanionMotion.system => Motion.of(context).reduced,
    };

/// A living character.
///
/// It owns the only ticker, and stops it while [still], while the app is in the
/// background, while its page is covered or on another tab, and while it is
/// scrolled out of sight. Until the rig is ready, and if it cannot be read, it
/// shows the same artwork as a still picture in the same place.
class PetActor extends StatefulWidget {
  const PetActor({
    super.key,
    required this.type,
    required this.controller,
    required this.width,
    required this.still,
    this.touchable = true,
    this.held,
    this.semanticLabel,
    this.semanticActions = const {},
    this.dark,
  });

  final PetType type;
  final PetController controller;
  final double width;
  final bool still;
  final bool touchable;

  /// Draws something in its paws. See [PetController.holding].
  final void Function(Canvas canvas, Rect box)? held;

  /// Null leaves it out of the semantics tree: decoration.
  final String? semanticLabel;
  final Map<CustomSemanticsAction, VoidCallback> semanticActions;

  /// Whether it stands on something dark. Defaults to the theme.
  final bool? dark;

  static double heightFor(double width) => width / PetPainter.aspect;

  @override
  State<PetActor> createState() => _PetActorState();
}

class _PetActorState extends State<PetActor>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final Ticker _ticker = createTicker(_tick);
  Duration? _last;
  PetAssets? _assets;
  PetPainter? _painter;
  bool _foreground = true;
  bool _covered = false;
  bool _inView = true;
  ScrollPosition? _scroll;
  Timer? _relax;

  /// While still: a hand that stays goes on being felt, without a ticker.
  Timer? _held;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.controller.still = widget.still;
    _load();
  }

  void _load() {
    final type = widget.type;
    final ready = PetAssets.ready(type);
    if (ready != null) {
      _use(ready);
      return;
    }
    _assets = null;
    _painter = null;
    PetAssets.load(type).then(
      (assets) {
        if (!mounted || widget.type != type) return;
        setState(() => _use(assets));
        _sync();
      },
      onError: (Object _) {
        // The still picture is already on screen, and stays.
      },
    );
  }

  void _use(PetAssets assets) {
    _assets = assets;
    _painter = null;
    widget.controller.attach(assets);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _covered = !(ModalRoute.isCurrentOf(context) ?? true);
    final scroll = Scrollable.maybeOf(context)?.position;
    if (scroll != _scroll) {
      _scroll?.removeListener(_look);
      _scroll = scroll?..addListener(_look);
      WidgetsBinding.instance.addPostFrameCallback((_) => _look());
    }
    _painter = null; // Follows the theme.
    _sync();
  }

  @override
  void didUpdateWidget(PetActor old) {
    super.didUpdateWidget(old);
    if (old.type != widget.type || old.controller != widget.controller) _load();
    if (old.held != widget.held || old.dark != widget.dark) _painter = null;
    widget.controller.still = widget.still;
    _sync();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _sync();
  }

  /// Whether any of it is inside the scroll view it sits in.
  void _look() {
    if (!mounted) return;
    final box = context.findRenderObject();
    final view = box == null ? null : RenderAbstractViewport.maybeOf(box);
    if (box is! RenderBox || !box.hasSize || view == null) return;
    final scroll = _scroll;
    if (scroll == null || !scroll.hasPixels || !scroll.hasViewportDimension) {
      return;
    }
    final top = view.getOffsetToReveal(box, 0).offset;
    final height = box.size.height;
    final inView =
        top + height > scroll.pixels &&
        top < scroll.pixels + scroll.viewportDimension;
    if (inView == _inView) return;
    _inView = inView;
    _sync();
  }

  void _sync() {
    final run =
        !widget.still && _foreground && !_covered && _inView && _assets != null;
    if (run == _ticker.isActive) return;
    if (run) {
      _last = null;
      _ticker.start();
    } else {
      _ticker.stop();
    }
  }

  void _tick(Duration now) {
    final last = _last;
    _last = now;
    if (last == null) return;
    // A tab coming back hands over all the time it was away. None of it moved.
    final dt = (now - last).inMicroseconds / 1e6;
    if (dt > 0) widget.controller.advance(dt > .25 ? 1 / 60 : dt);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scroll?.removeListener(_look);
    _relax?.cancel();
    _held?.cancel();
    _ticker.dispose();
    super.dispose();
  }

  Offset _art(Offset p) {
    final s = widget.width / PetPainter.viewW;
    return Offset(p.dx / s - PetPainter.left, p.dy / s - PetPainter.top);
  }

  void _down(Offset p) {
    _relax?.cancel();
    _held?.cancel();
    if (widget.still) {
      _held = Timer.periodic(
        const Duration(milliseconds: 100),
        (_) => widget.controller.settle(.1),
      );
    }
    final a = _art(p);
    widget.controller.touchDown(a.dx, a.dy);
  }

  void _move(Offset p) {
    final a = _art(p);
    widget.controller.touchMove(a.dx, a.dy);
  }

  void _up() {
    _held?.cancel();
    widget.controller.touchUp();
    if (widget.still) {
      _relax = Timer(
        const Duration(milliseconds: 1600),
        widget.controller.relax,
      );
    }
  }

  bool _hits(Offset p) {
    final a = _art(p);
    return widget.controller.brain?.hit(a.dx, a.dy) != PetRegion.none;
  }

  @override
  Widget build(BuildContext context) {
    final assets = _assets, deformer = widget.controller.deformer;
    final height = PetActor.heightFor(widget.width);
    final Widget picture;
    if (assets == null || deformer == null) {
      final s = widget.width / PetPainter.viewW;
      picture = Stack(
        children: [
          Positioned(
            left: PetPainter.left * s,
            top: PetPainter.top * s,
            width: 1024 * s,
            height: 1024 * s,
            child: Image.asset(
              widget.type.stillAsset,
              excludeFromSemantics: true,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
        ],
      );
    } else {
      picture = RepaintBoundary(
        child: CustomPaint(
          size: Size(widget.width, height),
          painter: _painter ??= PetPainter(
            assets: assets,
            deformer: deformer,
            brain: widget.controller.brain!,
            frame: widget.controller.frame,
            dark:
                widget.dark ?? Theme.of(context).brightness == Brightness.dark,
            held: widget.held,
          ),
        ),
      );
    }
    Widget body = SizedBox(width: widget.width, height: height, child: picture);
    if (widget.touchable) {
      body = RawGestureDetector(
        behavior: HitTestBehavior.translucent,
        excludeFromSemantics: true,
        gestures: {
          PetTouchRecognizer:
              GestureRecognizerFactoryWithHandlers<PetTouchRecognizer>(
                PetTouchRecognizer.new,
                (r) => r
                  ..hits = _hits
                  ..onDown = _down
                  ..onMove = _move
                  ..onUp = _up,
              ),
        },
        child: body,
      );
    }
    final label = widget.semanticLabel;
    if (label == null) return ExcludeSemantics(child: body);
    return Semantics(
      container: true,
      image: true,
      label: label,
      onTap: widget.touchable ? widget.controller.greet : null,
      customSemanticsActions: widget.semanticActions,
      child: ExcludeSemantics(child: body),
    );
  }
}

/// One finger on the character.
///
/// It answers at once, and gives the finger back to the page when that turns
/// out to be scrolling. A hand that rests, or strokes sideways, is petting:
/// then the page stays where it is.
class PetTouchRecognizer extends OneSequenceGestureRecognizer {
  bool Function(Offset position)? hits;
  ValueChanged<Offset>? onDown;
  ValueChanged<Offset>? onMove;
  VoidCallback? onUp;

  static const _restFor = Duration(milliseconds: 170);

  Timer? _rest;
  Offset _start = Offset.zero;
  bool _touching = false;
  bool _won = false;

  @override
  bool isPointerAllowed(PointerDownEvent event) =>
      !_touching &&
      (hits?.call(event.localPosition) ?? false) &&
      super.isPointerAllowed(event);

  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    _start = event.position;
    _touching = true;
    _won = false;
    onDown?.call(event.localPosition);
    _rest = Timer(_restFor, _win);
  }

  void _win() {
    if (_won || !_touching) return;
    _won = true;
    resolve(GestureDisposition.accepted);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerMoveEvent) {
      onMove?.call(event.localPosition);
      final moved = event.position - _start;
      if (moved.dx.abs() > kTouchSlop && moved.dx.abs() > moved.dy.abs()) {
        _win();
      }
    } else if (event is PointerUpEvent) {
      _win();
      _end();
    } else if (event is PointerCancelEvent) {
      _end();
    }
    stopTrackingIfPointerNoLongerDown(event);
  }

  void _end() {
    _rest?.cancel();
    if (!_touching) return;
    _touching = false;
    onUp?.call();
  }

  @override
  void rejectGesture(int pointer) {
    _end();
    super.rejectGesture(pointer);
    stopTrackingPointer(pointer);
  }

  @override
  void didStopTrackingLastPointer(int pointer) => _rest?.cancel();

  @override
  void dispose() {
    _rest?.cancel();
    super.dispose();
  }

  @override
  String get debugDescription => 'companion touch';
}
