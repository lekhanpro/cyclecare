import 'package:flutter/foundation.dart' show immutable;

import '../../../core/utils/calendar_day.dart';
import '../../tracking/domain/cycle_models.dart';
import 'period_product.dart';
import 'product_wear.dart';

// ─────────────────────────────────────────────────────────────────────────────
// How heavy was it
//
// The pictorial blood loss assessment chart: Higham JM, O'Brien PMS, Shaw RW.
// "Assessment of menstrual blood loss using a pictorial chart." Br J Obstet
// Gynaecol 1990;97:734-739. Points as printed on the Royal Children's Hospital
// Melbourne chart and by the World Federation of Hemophilia:
//
//   pad     a little 1, about half 5, soaked 20
//   tampon  a little 1, about half 5, soaked 10
//   clots   small 1, large 5       bled through 5
//
// 100 or more for one period went with a loss above 80 ml in that study.
//
// Its limits, which are shown wherever the number is: it was made for the pads
// and tampons of 1990 and says nothing about cups, discs or period pants; it
// judges by eye; and later studies put the line anywhere from 50 to 185 (Magnay
// JL et al. BMC Women's Health 2020;20:24). So a number below the line is never
// called normal, and one above it is only "worth telling a doctor".
//
// A cup or disc is read in millilitres and compared with the 80 ml the study
// measured. The other signs are those of the NHS, "Heavy periods".
// ─────────────────────────────────────────────────────────────────────────────

const int chartLine = 100;
const int heavyMl = 80;

@immutable
class Heaviness {
  const Heaviness._({
    required this.changes,
    required this.judged,
    required this.soaked,
    required this.quickly,
    required this.leaks,
    required this.largeClots,
    required this.points,
    required this.onChart,
    required this.offChart,
    required this.ml,
    required this.days,
  });

  factory Heaviness.of(Iterable<ProductWear> wears, {int? days}) {
    var changes = 0, judged = 0, soaked = 0, quickly = 0, leaks = 0;
    var largeClots = 0, points = 0, onChart = 0, offChart = 0, ml = 0;
    for (final wear in wears) {
      if (wear.isWorn) continue;
      changes++;
      final fullness = wear.fullness;
      if (fullness != null || wear.ml != null) judged++;
      if (fullness == Fullness.full) {
        soaked++;
        if (wear.off != null &&
            wear.off!.difference(wear.on) <= const Duration(hours: 2)) {
          quickly++;
        }
      }
      if (wear.leaked) leaks++;
      if (wear.clots == ClotSize.large) largeClots++;
      ml += wear.ml ?? 0;
      final chart =
          wear.product == PeriodProduct.pad ||
          wear.product == PeriodProduct.tampon;
      if (!chart) {
        offChart++;
        continue;
      }
      if (fullness != null) onChart++;
      points +=
          switch (fullness) {
            null => 0,
            Fullness.light => 1,
            Fullness.half => 5,
            Fullness.full => wear.product == PeriodProduct.pad ? 20 : 10,
          } +
          switch (wear.clots) {
            null => 0,
            ClotSize.small => 1,
            ClotSize.large => 5,
          } +
          (wear.leaked ? 5 : 0);
    }
    return Heaviness._(
      changes: changes,
      judged: judged,
      soaked: soaked,
      quickly: quickly,
      leaks: leaks,
      largeClots: largeClots,
      points: onChart == 0 ? null : points,
      onChart: onChart,
      offChart: offChart,
      ml: ml,
      days: days,
    );
  }

  final int changes;

  /// Changes where it was said how full it was.
  final int judged;
  final int soaked;

  /// Soaked through within two hours.
  final int quickly;
  final int leaks;
  final int largeClots;

  /// Null when no pad or tampon was judged, so nothing recorded is never 0.
  final int? points;
  final int onChart;

  /// Cups, discs and pants, which the chart does not know.
  final int offChart;
  final int ml;

  /// How many days it lasted, once it ended.
  final int? days;

  /// Why a doctor should hear about it. Empty is not "all is well".
  List<String> get reasons => [
    if ((points ?? 0) >= chartLine)
      'The changes add up to $points on a published picture chart. '
          'From $chartLine, bleeding may be heavy.',
    if (ml >= heavyMl)
      'You measured $ml ml. Above $heavyMl ml is a lot for one period.',
    if (quickly >= 2) 'You soaked through within 2 hours, $quickly times.',
  ];

  bool get tellDoctor => reasons.isNotEmpty;

  /// Other signs of a heavy period (NHS), said as counts.
  List<String> get otherSigns => [
    if (leaks > 0) 'Bled through to clothes or bedding: ${_times(leaks)}',
    if (largeClots > 0) 'Clots larger than 2.5 cm: ${_times(largeClots)}',
    if ((days ?? 0) > 7) 'It lasted $days days, more than 7',
  ];

  /// What the number leaves out. Null when it leaves out nothing.
  String? get gaps {
    final parts = [
      if (changes > judged)
        '${changes - judged} of $changes changes do not say how full it was',
      if (points != null && offChart > 0)
        'the chart does not count cups, discs or period pants',
    ];
    if (parts.isEmpty) return null;
    final text = parts.join(', and ');
    return '${text[0].toUpperCase()}${text.substring(1)}. '
        'The true number may be higher.';
  }

  static String _times(int n) => n == 1 ? 'once' : '$n times';
}

/// A period that ended, with what its changes add up to.
typedef PeriodHeaviness = ({CycleEvent period, Heaviness heaviness});

/// Every finished period with at least one change, newest first.
List<PeriodHeaviness> finishedPeriods(
  Iterable<CycleEvent> periods,
  Iterable<ProductWear> wears, {
  required DateTime today,
}) {
  final sorted = [
    for (final period in periods)
      if (period.endDate != null &&
          !calendarDay(period.endDate!).isAfter(today))
        period,
  ]..sort((a, b) => b.startDate.compareTo(a.startDate));
  return [
    for (final period in sorted)
      if (Heaviness.of(
            wearsIn(period, wears),
            days: calendarDaysBetween(period.startDate, period.endDate!) + 1,
          )
          case final sum when sum.changes > 0)
        (period: period, heaviness: sum),
  ];
}

/// Signs of too little iron, to mention at the same visit. NHS, "Iron
/// deficiency anaemia", the common ones.
const List<String> ironSigns = [
  'Tired, with little energy',
  'Short of breath',
  'A heartbeat you notice',
  'Paler skin than usual',
  'Headaches',
];
