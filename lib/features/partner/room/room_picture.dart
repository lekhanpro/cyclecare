import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../../core/theme/app_motion.dart';
import 'room_art.dart';

/// One picture of the room. When its file changes, because the light did, the new
/// one comes up over the old one.
///
/// While there is nothing to show, [orElse] stands in, and it stays for good when
/// the file cannot be read.
class RoomPicture extends StatefulWidget {
  const RoomPicture({
    super.key,
    required this.file,
    required this.size,
    this.orElse,
    this.sharpness = 3,
    this.detail = 1,
    this.fade = const Duration(milliseconds: 1200),
    this.onReady,
  });

  final String? file;

  /// As it is drawn, in logical pixels.
  final Size size;
  final WidgetBuilder? orElse;

  /// Pixels a point it is decoded at, at most. Two are enough for what lies
  /// behind glass.
  final double sharpness;

  /// Shares of that, for a picture shown larger than it needs to be sharp.
  final double detail;
  final Duration fade;

  /// The first picture is in memory, or there will be none.
  final VoidCallback? onReady;

  @override
  State<RoomPicture> createState() => _RoomPictureState();
}

class _RoomPictureState extends State<RoomPicture>
    with SingleTickerProviderStateMixin {
  late final AnimationController _over;
  late final Animation<double> _opacity;
  ui.Image? _now, _old;
  bool _failed = false;
  String? _asked;

  @override
  void initState() {
    super.initState();
    _over = AnimationController(vsync: this, duration: widget.fade, value: 1)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed && _old != null) {
          setState(() {
            _old?.dispose();
            _old = null;
          });
        }
      });
    _opacity = CurvedAnimation(parent: _over, curve: AppCurves.fade);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ask();
  }

  @override
  void didUpdateWidget(RoomPicture old) {
    super.didUpdateWidget(old);
    if (old.file != widget.file) _ask();
  }

  Future<void> _ask() async {
    final file = widget.file;
    if (file == _asked && _now != null) return;
    _asked = file;
    if (file == null) {
      if (_now != null || !_failed) {
        setState(() {
          _failed = true;
          _now?.dispose();
          _now = null;
        });
      }
      widget.onReady?.call();
      return;
    }
    final ratio = MediaQuery.devicePixelRatioOf(
      context,
    ).clamp(1.0, widget.sharpness);
    final still = Motion.of(context).reduced;
    final image = await RoomImages.instance.open(
      file,
      width: (widget.size.width * ratio * widget.detail).round(),
    );
    if (!mounted || _asked != file) {
      image?.dispose();
      return;
    }
    setState(() {
      _failed = image == null;
      if (image == null) return;
      _old?.dispose();
      _old = _now;
      _now = image;
      if (_old == null || still) {
        _over.value = 1;
        _old?.dispose();
        _old = null;
      } else {
        unawaited(_over.forward(from: 0));
      }
    });
    widget.onReady?.call();
  }

  @override
  void dispose() {
    _over.dispose();
    _now?.dispose();
    _old?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget picture(ui.Image image, [Animation<double>? opacity]) => RawImage(
      image: image,
      width: widget.size.width,
      height: widget.size.height,
      fit: BoxFit.fill,
      filterQuality: FilterQuality.medium,
      opacity: opacity,
    );
    final now = _now;
    return SizedBox.fromSize(
      size: widget.size,
      child: now == null
          ? (_failed || widget.file == null
                ? widget.orElse?.call(context)
                : null)
          : _old == null
          ? picture(now)
          : Stack(children: [picture(_old!), picture(now, _opacity)]),
    );
  }
}
