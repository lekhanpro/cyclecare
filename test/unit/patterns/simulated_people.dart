import 'dart:math' as math;

import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';

/// A made-up person's records, for measuring the pattern finder.
///
/// Everything follows the cycle and yesterday, as real records do: cramps,
/// pain and medicine are far more common on the first period days, bloating
/// and irritability before a period, symptoms run in spells, sleep and water
/// drift from day to day, and many days or fields go unlogged. In a person
/// with no planted links nothing depends on anything else, so any link found
/// is a false one.
class SimulatedPerson {
  SimulatedPerson(
    this.seed, {
    this.days = 240,
    this.plantSleepHeadache = 0,
    this.plantWaterBloating = 0,
    this.cycleDriven = true,
    this.steady = false,
    DateTime? from,
  }) : start = from ?? DateTime(2025, 1, 1);

  /// Logs nine days in ten, sleep and water on most of them, and sleeps
  /// about six and a half hours, so short nights are common: the person a
  /// sleep link could be seen in at all.
  final bool steady;

  /// False for a person in whom nothing, not even the cycle, changes how
  /// often anything is logged.
  final bool cycleDriven;

  final int seed;
  final int days;

  /// Added to the chance of a headache on the day after under 6 hours of
  /// sleep. 0 for none.
  final double plantSleepHeadache;

  /// Added to the chance of bloating on a day with under 1.5 litres of water
  /// logged. 0 for none.
  final double plantWaterBloating;

  late final List<DailyLog> logs;
  late final List<CycleEvent> periods;

  /// The first simulated day.
  final DateTime start;

  void build() {
    final r = math.Random(seed);
    final warm = math.Random(seed + 7919);
    double between(double a, double b) => a + r.nextDouble() * (b - a);
    double normal() {
      final u = 1 - r.nextDouble();
      return math.sqrt(-2 * math.log(u)) *
          math.cos(2 * math.pi * r.nextDouble());
    }

    // ── Cycles ───────────────────────────────────────────────────────────────
    final cycleDay = List<int>.filled(days, 0);
    final untilNext = List<int>.filled(days, 99);
    final starts = <int>[];
    var at = -r.nextInt(20);
    while (at < days) {
      starts.add(at);
      at += (29 + normal() * 3).round().clamp(22, 40);
    }
    final periodLengths = [for (final _ in starts) 4 + r.nextInt(3)];
    periods = [];
    for (final (i, s) in starts.indexed) {
      if (s < 0) continue;
      periods.add(
        CycleEvent(
          id: 'p$i',
          startDate: addCalendarDays(start, s),
          endDate: addCalendarDays(start, s + periodLengths[i] - 1),
          flow: FlowIntensity.medium,
        ),
      );
    }
    for (var d = 0; d < days; d++) {
      final last = starts.lastWhere((s) => s <= d);
      cycleDay[d] = d - last;
      final next = starts.where((s) => s > d);
      untilNext[d] = next.isEmpty ? 99 : next.first - d;
    }
    bool inPeriod(int d) {
      final i = starts.lastIndexWhere((s) => s <= d);
      return cycleDay[d] < periodLengths[i];
    }

    // ── Habits of this person ────────────────────────────────────────────────
    final logChance = steady ? 0.9 : between(0.55, 0.95);
    const symptoms = [
      'Cramps',
      'Headache',
      'Bloating',
      'Fatigue',
      'Acne',
      'Tender breasts',
      'Nausea',
      'Back pain',
    ];
    final base = {for (final s in symptoms) s: between(0.04, 0.22)};
    final stick = {for (final s in symptoms) s: between(0, 0.45)};
    double cycleLift(String s, int d) {
      if (!cycleDriven) return 1;
      final cd = cycleDay[d];
      final before = untilNext[d] <= 7;
      final period = inPeriod(d);
      return switch (s) {
        'Cramps' => period ? math.max(1, 5.0 - cd) : (before ? 1.5 : 0.6),
        'Back pain' => period ? 2.2 : 1,
        'Bloating' || 'Tender breasts' => before ? 2.5 : 1,
        'Acne' => before ? 1.8 : 1,
        'Fatigue' => period && cd < 2 ? 2 : 1,
        'Headache' => period && cd < 2 ? 1.6 : 1,
        _ => 1,
      };
    }

    const moods = ['Calm', 'Happy', 'Irritable', 'Anxious', 'Tired', 'Sad'];
    final moodBase = {for (final m in moods) m: between(0.05, 0.35)};
    final sleepMean = steady ? 6.5 : between(6.2, 7.8);
    final waterMean = steady ? 1700.0 : between(1300, 2300);
    final sleepLogged = steady ? 0.9 : between(0.3, 0.9);
    final waterLogged = steady ? 0.8 : between(0.2, 0.8);
    final energyLogged = between(0.2, 0.7);
    final painLogged = between(0.2, 0.6);
    final qualityLogged = between(0.1, 0.5);
    final moveChance = between(0.1, 0.5);

    // ── Days ─────────────────────────────────────────────────────────────────
    final had = <String, bool>{};
    var sleepDrift = 0.0;
    var waterDrift = 0.0;
    var lastSleep = 7.0;
    logs = [];
    for (var d = 0; d < days; d++) {
      sleepDrift = 0.6 * sleepDrift + normal() * 0.8;
      waterDrift = 0.6 * waterDrift + normal() * 300;
      final sleep = (sleepMean + sleepDrift).clamp(3.0, 11.0);
      final water = (waterMean + waterDrift).clamp(200.0, 4000.0).round();
      final period = inPeriod(d);
      final early = cycleDriven && period && cycleDay[d] < 2;
      final before = cycleDriven && untilNext[d] <= 7;

      final today = <String>[];
      for (final s in symptoms) {
        var p = (base[s]! * cycleLift(s, d)).clamp(0.0, 0.9);
        if (s == 'Headache' && lastSleep < 6) p = (p + plantSleepHeadache);
        if (s == 'Bloating' && water < 1500) p = (p + plantWaterBloating);
        if (had[s] ?? false) p = p + stick[s]! * (1 - p);
        final yes = r.nextDouble() < p.clamp(0.0, 0.95);
        had[s] = yes;
        if (yes) today.add(s);
      }
      lastSleep = sleep;
      final dayMoods = <String>[
        for (final m in moods)
          if (r.nextDouble() <
              (moodBase[m]! *
                      (m == 'Irritable' && before ? 2 : 1) *
                      (m == 'Tired' && early ? 1.8 : 1))
                  .clamp(0.0, 0.9))
            m,
      ];
      if (r.nextDouble() > logChance) continue; // Not logged at all.
      final painLevel =
          r.nextDouble() < painLogged * (period && cycleDriven ? 1.8 : 1)
          ? (early
                ? 3 + r.nextInt(6)
                : (period && cycleDriven ? 1 + r.nextInt(6) : r.nextInt(5)))
          : null;
      logs.add(
        DailyLog(
          date: addCalendarDays(start, d),
          flow: period ? FlowIntensity.medium : null,
          moods: dayMoods,
          symptoms: today,
          painLevel: painLevel,
          sleepHours: r.nextDouble() < sleepLogged
              ? (sleep * 2).round() / 2
              : null,
          sleepQuality: r.nextDouble() < qualityLogged
              ? (r.nextDouble() < 0.25 ? 'Restless' : 'Restful')
              : null,
          energy: r.nextDouble() < energyLogged
              ? (r.nextDouble() < (early ? 0.45 : 0.22) ? 'Low' : 'Steady')
              : null,
          waterMl: r.nextDouble() < waterLogged ? water : null,
          exerciseTypes: r.nextDouble() < moveChance
              ? const ['Walking']
              : const [],
          // From its own stream, so adding it changed nothing else.
          temperatureCelsius: steady && warm.nextDouble() < 0.7
              ? ((untilNext[d] <= 14 ? 36.65 : 36.3) +
                        (warm.nextDouble() - 0.5) * 0.2)
                    .clamp(35.5, 37.5)
              : null,
          medicineTaken:
              r.nextDouble() <
                  (early ? 0.55 : (period && cycleDriven ? 0.2 : 0.06))
              ? true
              : null,
        ),
      );
    }
  }
}
