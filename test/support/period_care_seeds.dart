import 'dart:convert';

import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/period_care/application/pain_map_controller.dart';
import 'package:cyclecare/features/period_care/application/period_products_controller.dart';

import '../shots/shot_harness.dart';

/// A cycle on its second day with a tampon in for [worn], a heavy period behind
/// it and three months of pain maps.
Map<String, Object> periodCareSeed({
  Duration worn = const Duration(hours: 2, minutes: 10),
  PeriodProduct product = PeriodProduct.tampon,
  bool remind = true,
  int cycleDay = 2,
}) {
  final now = DateTime.now();
  final today = calendarDay(now);
  final start = addCalendarDays(today, 1 - cycleDay);
  var id = 0;
  ProductWear wear(
    DateTime on,
    int hours,
    PeriodProduct product,
    String size, {
    Fullness? fullness,
    bool leaked = false,
    ClotSize? clots,
  }) => ProductWear(
    id: 'wear${id++}',
    product: product,
    size: size,
    on: on,
    off: on.add(Duration(hours: hours)),
    fullness: fullness,
    leaked: leaked,
    clots: clots,
  );
  final last = addCalendarDays(start, -28);
  final wears = [
    ProductWear(
      id: 'now',
      product: product,
      size: product.sizes[1],
      on: now.subtract(worn),
    ),
    wear(
      now.subtract(worn + const Duration(hours: 4)),
      4,
      PeriodProduct.pad,
      'Regular',
      fullness: Fullness.half,
    ),
    for (var day = 4; day >= 0; day--)
      for (var n = 3; n >= 0; n--)
        wear(
          addCalendarDays(last, day).add(Duration(hours: 8 + n * 4)),
          day == 1 ? 2 : 4,
          n.isEven ? PeriodProduct.pad : PeriodProduct.tampon,
          'Regular',
          fullness: day < 2
              ? Fullness.full
              : day < 4
              ? Fullness.half
              : n == 0
              ? null
              : Fullness.light,
          leaked: day == 1 && n == 2,
          clots: day == 1 ? ClotSize.large : null,
        ),
  ];
  const cramp = PainMark(3, {PainKind.cramping});
  const dull = PainMark(2, {PainKind.dull});
  return {
    ...ShotSeed.typical(cycleDay: cycleDay),
    PeriodProductsNotifier.storageKey: jsonEncode({
      'version': 1,
      'using': product.name,
      'sizes': {product.name: product.sizes[1]},
      'remind': remind,
      'wears': [for (final w in wears) w.toJson()],
    }),
    PainMapNotifier.storageKey: jsonEncode({
      'version': 1,
      'maps': [
        for (var cycle = 0; cycle < 4; cycle++)
          for (final (offset, marks) in const [
            (0, {'lower_belly': cramp, 'lower_back': dull, 'thigh_left': dull}),
            (1, {'lower_belly': cramp, 'lower_belly_left': dull}),
            (2, {'lower_back': PainMark(1)}),
            (
              14,
              {
                'lower_belly_right': PainMark(2, {PainKind.sharp}),
              },
            ),
            (
              24,
              {
                'breast_left': PainMark(1),
                'breast_right': PainMark(1),
                'head': dull,
              },
            ),
          ])
            if (addCalendarDays(start, offset - cycle * 28) case final day
                when !day.isAfter(today))
              PainMapDay(day, marks).toJson(),
      ],
    }),
  };
}
