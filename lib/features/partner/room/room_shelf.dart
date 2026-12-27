import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import 'room_light.dart';
import 'room_page.dart';
import 'room_parts.dart';
import 'room_things.dart';

/// Something on a board that opens.
class ShelfThing {
  const ShelfThing(this.item, this.onTap, {this.key, this.name, this.line});
  final RoomItem item;
  final VoidCallback onTap;
  final Key? key;

  /// In place of the thing's own name.
  final String? name;

  /// Small words under the name.
  final String? line;
}

/// A board across the page with a few things on it, [across] to a board, and their
/// names under it.
class ThingShelf extends StatelessWidget {
  const ThingShelf({
    super.key,
    required this.things,
    required this.across,
    this.high = 118,
    this.board = true,
  });
  final List<ShelfThing> things;
  final int across;
  final double high;
  final bool board;

  @override
  Widget build(BuildContext context) {
    final light = RoomScope.of(context);
    final p = RoomPalette.of(light);
    // Off a board the words stand on somebody else's ground.
    final inherited = DefaultTextStyle.of(context).style.color;
    return LayoutBuilder(
      builder: (context, box) {
        final cell = (box.maxWidth - 16) / across;
        return Stack(
          children: [
            if (board)
              Positioned(
                left: 0,
                right: 0,
                top: high,
                child: const RoomShelf(),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final thing in things)
                    SizedBox(
                      width: cell,
                      child: SpringPressable(
                        key: thing.key,
                        onTap: thing.onTap,
                        growth: -4,
                        semanticLabel: [
                          thing.name ?? thing.item.name,
                          if (thing.line != null) thing.line!,
                        ].join('. '),
                        excludeChildSemantics: true,
                        child: Column(
                          children: [
                            SizedBox(
                              height: high + (board ? 3 : 0),
                              child: Align(
                                alignment: Alignment.bottomCenter,
                                child: _fitted(thing.item, light, cell - 8),
                              ),
                            ),
                            SizedBox(height: board ? 22 : 10),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 3,
                              ),
                              child: Column(
                                children: [
                                  Text(
                                    thing.name ?? thing.item.name,
                                    textAlign: TextAlign.center,
                                    style:
                                        AppTextStyles.body(
                                          fontSize: across > 4 ? 12.5 : 15,
                                          height: 1.2,
                                          fontWeight: FontWeight.w600,
                                        ).copyWith(
                                          color: board ? p.ink : inherited,
                                        ),
                                  ),
                                  if (thing.line case final line?)
                                    Text(
                                      line,
                                      textAlign: TextAlign.center,
                                      style:
                                          AppTextStyles.body(
                                            fontSize: 13,
                                            height: 1.25,
                                          ).copyWith(
                                            color: board ? p.muted : inherited,
                                          ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _fitted(RoomItem item, RoomLight light, double wide) {
    final size = roomThingSize(item);
    final scale = math.min(
      1.0,
      math.min(wide / size.width, (high - 6) / size.height),
    );
    return Transform.translate(
      offset: Offset(roomThingLean(item) * scale, 0),
      child: RoomThingView(
        item: item,
        light: light,
        scale: scale,
        alive: false,
      ),
    );
  }
}
