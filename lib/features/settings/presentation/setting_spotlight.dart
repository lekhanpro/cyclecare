import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/semantics.dart';

import '../../../core/theme/cyclecare_theme.dart';

/// Scrolls its page to one setting and lights it for a moment, so a search ends
/// on the setting itself and not at the top of a page that has it somewhere.
///
/// It looks for the words on the page, so any page can be shown in it, whatever
/// its rows are made of. Lists build as they scroll, so it scrolls until the
/// words are there.
class SettingSpotlight extends StatefulWidget {
  const SettingSpotlight({super.key, this.title, required this.child});

  /// The setting to go to on opening. Null waits for [SettingSpotlightState.show].
  final String? title;
  final Widget child;

  @override
  State<SettingSpotlight> createState() => SettingSpotlightState();
}

class SettingSpotlightState extends State<SettingSpotlight>
    with SingleTickerProviderStateMixin {
  late final AnimationController _light = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );
  final GlobalKey _page = GlobalKey();
  final ValueNotifier<RenderBox?> _target = ValueNotifier(null);

  @override
  void initState() {
    super.initState();
    if (widget.title case final title?) {
      WidgetsBinding.instance.addPostFrameCallback((_) => show(title));
    }
  }

  @override
  void dispose() {
    _light.dispose();
    _target.dispose();
    super.dispose();
  }

  Future<void> show(String title) async {
    // Twice: a page that is still reading its records has no rows yet.
    for (var round = 0; round < 2; round++) {
      if (!mounted) return;
      final found = await _find(title);
      if (!mounted) return;
      if (found != null) return _reveal(found);
      if (round == 0) {
        await Future<void>.delayed(const Duration(milliseconds: 250));
      }
    }
  }

  /// The first [title] in a vertical list, scrolling down until it is built.
  Future<Element?> _find(String title) async {
    ScrollPosition? list;
    for (var screens = 0; screens < 40; screens++) {
      Element? words;
      void look(Element element) {
        if (words != null) return;
        final widget = element.widget;
        if (widget is Text &&
            widget.data == title &&
            Scrollable.maybeOf(element, axis: Axis.vertical) != null) {
          words = element;
          return;
        }
        if (element is StatefulElement &&
            element.state is ScrollableState &&
            list == null) {
          final position = (element.state as ScrollableState).position;
          if (position.axis == Axis.vertical) list = position;
        }
        element.visitChildElements(look);
      }

      (_page.currentContext as Element?)?.visitChildElements(look);
      if (words != null) return words;
      final position = list;
      if (position == null ||
          !position.hasContentDimensions ||
          position.pixels >= position.maxScrollExtent) {
        return null;
      }
      position.jumpTo(
        (position.pixels + position.viewportDimension * 0.8).clamp(
          0,
          position.maxScrollExtent,
        ),
      );
      WidgetsBinding.instance.scheduleFrame();
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return null;
    }
    return null;
  }

  Future<void> _reveal(Element words) async {
    await Scrollable.ensureVisible(
      words,
      alignment: 0.35,
      duration: Motion.of(context)(AppDurations.modal),
      curve: AppCurves.out,
    );
    if (!mounted || !words.mounted) return;
    // The row the words are in: the first box about as wide as the page.
    final page = _page.currentContext!.findRenderObject()! as RenderBox;
    RenderBox? row = words.findRenderObject() as RenderBox?;
    words.visitAncestorElements((element) {
      final box = element.findRenderObject();
      if (box is! RenderBox || !box.hasSize) return false;
      if (box.size.height > page.size.height * 0.6) return false;
      row = box;
      return box.size.width < page.size.width * 0.8;
    });
    _target.value = row;
    row?.sendSemanticsEvent(const FocusSemanticEvent());
    unawaited(_light.forward(from: 0));
  }

  @override
  Widget build(BuildContext context) => Stack(
    key: _page,
    fit: StackFit.passthrough,
    children: [
      widget.child,
      Positioned.fill(
        child: IgnorePointer(
          child: CustomPaint(
            painter: _LightPainter(
              page: _page,
              target: _target,
              light: _light,
              color: context.accent.fill,
            ),
          ),
        ),
      ),
    ],
  );
}

class _LightPainter extends CustomPainter {
  _LightPainter({
    required this.page,
    required this.target,
    required this.light,
    required this.color,
  }) : super(repaint: Listenable.merge([target, light]));

  final GlobalKey page;
  final ValueNotifier<RenderBox?> target;
  final Animation<double> light;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final box = target.value;
    final t = light.value;
    if (box == null || t == 0 || t == 1 || !box.attached || !box.hasSize) {
      return;
    }
    final strength = t < 0.12
        ? t / 0.12
        : t < 0.6
        ? 1.0
        : (1 - t) / 0.4;
    final rect = MatrixUtils.transformRect(
      box.getTransformTo(page.currentContext?.findRenderObject()),
      Offset.zero & box.size,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        rect.deflate(2),
        const Radius.circular(AppRadii.control),
      ),
      Paint()..color = color.withValues(alpha: 0.16 * strength),
    );
  }

  @override
  bool shouldRepaint(_LightPainter old) => old.color != color;
}
