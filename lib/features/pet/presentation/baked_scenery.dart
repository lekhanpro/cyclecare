import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

/// Paints [painter] once into an image and shows that from then on.
///
/// The renderer redraws the whole screen for every frame a companion moves. A
/// landscape of several hundred shapes would be redrawn with it; as one image
/// it costs next to nothing.
class BakedScenery extends StatefulWidget {
  const BakedScenery({super.key, required this.painter});

  final CustomPainter painter;

  @override
  State<BakedScenery> createState() => _BakedSceneryState();
}

class _BakedSceneryState extends State<BakedScenery> {
  ui.Image? _image;
  CustomPainter? _imageOf;
  Size? _size;
  double _ratio = 1;
  int _run = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Three pixels a point is past what soft shapes can show.
    _ratio = MediaQuery.devicePixelRatioOf(context).clamp(1, 3);
  }

  @override
  void didUpdateWidget(BakedScenery old) {
    super.didUpdateWidget(old);
    if (widget.painter.shouldRepaint(old.painter)) _imageOf = null;
  }

  Future<void> _bake(Size size) async {
    final run = ++_run;
    final painter = widget.painter;
    _imageOf = painter;
    _size = size;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(_ratio);
    painter.paint(canvas, size);
    final picture = recorder.endRecording();
    try {
      final image = await picture.toImage(
        (size.width * _ratio).ceil(),
        (size.height * _ratio).ceil(),
      );
      if (!mounted || run != _run) {
        image.dispose();
        return;
      }
      setState(() {
        _image?.dispose();
        _image = image;
      });
    } catch (_) {
      // No memory for it: it goes on being painted directly.
    } finally {
      picture.dispose();
    }
  }

  @override
  void dispose() {
    _run++;
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final size = box.biggest;
      final stale = _imageOf == null || _size != size;
      if (stale && !size.isEmpty) {
        // Until the new one is ready the shapes are painted as they are.
        _image?.dispose();
        _image = null;
        _bake(size);
      }
      return RepaintBoundary(
        child: _image == null
            ? CustomPaint(size: size, painter: widget.painter)
            : RawImage(
                image: _image,
                width: size.width,
                height: size.height,
                fit: BoxFit.fill,
                filterQuality: FilterQuality.low,
              ),
      );
    },
  );
}
