import '../../tracking/domain/cycle_models.dart';
import 'exact_tests.dart';
import 'pattern_items.dart';

// ─────────────────────────────────────────────────────────────────────────────
// What goes together in one person's own records
//
// Pure Dart, run on an isolate for long histories (see patterns_provider).
//
// 1. Days become yes/no items (pattern_items.dart). Unlogged days are left
//    out; a measure counts only on days it was recorded.
// 2. Every pair is asked on the same day, and every ordered pair on the next
//    day (A on one day, B the day after), so both directions are asked.
//    Cycle position is asked against everything on the same day.
// 3. Each question is a table of days split by cycle position (period days
//    1-2, later period days, the 7 days before a recorded period, the rest),
//    so two things that both follow the cycle are not called a link. The
//    exact stratified test gives a p-value, widened for things that run in
//    spells of several days (exact_tests.dart).
// 4. Only questions with enough days are asked at all (PatternRules). The
//    filter looks at margins only, never at whether A and B came together, so
//    it does not bias the test (Bourgon, Gentleman and Huber 2010).
// 5. Benjamini–Hochberg over the questions asked for this person keeps the
//    expected share of false links at PatternRules.falseDiscoveryRate: half
//    of it for cycle position and half for pairs, each family corrected on
//    its own. A link must also differ by
//    PatternRules.minDifference to be worth a sentence.
//
// The words describe how often things were logged together. They never say
// one thing causes another and never suggest a treatment.
// ─────────────────────────────────────────────────────────────────────────────

/// The thresholds, in one place so tests and docs quote the same numbers.
abstract final class PatternRules {
  /// Logged days before anything is looked at: about two months. With fewer,
  /// most pairs fail [minGroup] anyway, and a link found in a few weeks is
  /// more likely one unusual week than a pattern.
  static const int minLoggedDays = 60;

  /// Days on each side of a comparison (with A and without A). Below ten, a
  /// single day moves a share by more than ten points, so "3 out of 7" reads
  /// as a pattern when it is one bad week.
  static const int minGroup = 10;

  /// Days B was logged, and days it was not, among the days compared. Fewer
  /// than six cannot reach significance after the correction for many
  /// questions, so asking would only add to the count of questions.
  static const int minOutcome = 6;

  /// Expected share of false links among the links shown (Benjamini and
  /// Hochberg 1995). The simulation in test/unit/patterns measures the real
  /// rate on simulated people.
  static const double falseDiscoveryRate = 0.05;

  /// Smallest difference in share, in absolute terms, worth a sentence.
  static const double minDifference = 0.10;
}

/// One link that survived.
class PatternLink {
  const PatternLink({
    required this.exposure,
    required this.outcome,
    required this.nextDay,
    required this.withCount,
    required this.withDays,
    required this.otherCount,
    required this.otherDays,
    required this.p,
    required this.q,
    required this.stratified,
  });

  /// The "with" or "after" side.
  final PatternItem exposure;

  /// What was counted.
  final PatternItem outcome;

  /// True when [outcome] was counted on the day after [exposure].
  final bool nextDay;

  /// Days [outcome] was logged among the [withDays] days with [exposure].
  final int withCount;
  final int withDays;

  /// Days [outcome] was logged among the [otherDays] days without it.
  final int otherCount;
  final int otherDays;

  final double p;

  /// Benjamini–Hochberg adjusted p-value.
  final double q;

  /// True when the days were split by cycle position.
  final bool stratified;

  double get withShare => withDays == 0 ? 0 : withCount / withDays;
  double get otherShare => otherDays == 0 ? 0 : otherCount / otherDays;

  /// B came up more often with A than without.
  bool get more => withShare > otherShare;

  String get id => '${exposure.id}>${outcome.id}${nextDay ? '+1' : ''}';

  /// The finding in plain words, with the counts.
  String get sentence {
    final lead = switch ((exposure.isCycle, exposure.measure, nextDay)) {
      (true, _, _) => 'On ${exposure.noun}',
      (false, true, false) => 'On days with ${exposure.noun}',
      (false, true, true) => 'On days after ${exposure.noun}',
      (false, false, false) => 'On days you logged ${exposure.noun}',
      (false, false, true) => 'On days after you logged ${exposure.noun}',
    };
    final also = !nextDay && !exposure.isCycle && !exposure.measure
        ? 'also '
        : '';
    return '$lead you ${also}logged ${outcome.noun} '
        '${_times(withCount)} out of $withDays, '
        'otherwise ${otherCount == 1 ? 'once' : '$otherCount'} '
        'out of $otherDays.';
  }

  /// A short heading: what, and when.
  String get title {
    final a = _capital(exposure.noun);
    return nextDay
        ? '$a, then ${outcome.noun} the next day'
        : '$a and ${outcome.noun}';
  }

  /// Read out after [sentence].
  String get direction => more ? 'Logged more often' : 'Logged less often';

  @override
  String toString() => '$id p=$p q=$q';
}

String _times(int n) => switch (n) {
  1 => 'once',
  _ => '$n times',
};

String _capital(String s) =>
    s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// Everything the patterns page shows.
class PatternReport {
  const PatternReport({
    required this.loggedDays,
    required this.questions,
    required this.links,
    required this.stratified,
  });

  static const empty = PatternReport(
    loggedDays: 0,
    questions: 0,
    links: [],
    stratified: false,
  );

  final int loggedDays;

  /// How many pairs had enough days to be asked about.
  final int questions;

  /// What survived, strongest evidence first.
  final List<PatternLink> links;

  /// True when recorded periods split the days by cycle position.
  final bool stratified;

  bool get enoughDays => loggedDays >= PatternRules.minLoggedDays;

  /// Days still to log before anything is looked at.
  int get daysToGo => enoughDays ? 0 : PatternRules.minLoggedDays - loggedDays;
}

/// The input, sendable to an isolate.
class PatternInput {
  const PatternInput({
    required this.logs,
    required this.periods,
    this.includePrivate = false,
    this.includeCycle = true,
  });

  final List<DailyLog> logs;
  final List<CycleEvent> periods;
  final bool includePrivate;
  final bool includeCycle;
}

PatternReport findPatternsFor(PatternInput input) => findPatterns(
  DayTable.build(
    logs: input.logs,
    periods: input.periods,
    includePrivate: input.includePrivate,
    includeCycle: input.includeCycle,
  ),
);

class _Question {
  _Question(
    this.exposure,
    this.outcome,
    this.nextDay,
    this.strata, {
    required double rhoA,
    required double rhoB,
  }) : result = stratifiedExactTest(strata) {
    p = spellAdjustedP(result, strata, rhoA: rhoA, rhoB: rhoB);
  }

  final PatternItem exposure;
  final PatternItem outcome;
  final bool nextDay;
  final List<StratumTable> strata;
  final ExactResult result;
  late final double p;
}

int _order(PatternItem item) => switch (item.kind) {
  PatternKind.cycle => 0,
  PatternKind.sleep => 1,
  PatternKind.water => 2,
  PatternKind.energy => 3,
  PatternKind.movement => 4,
  PatternKind.medicine => 5,
  PatternKind.pain => 6,
  PatternKind.symptom => 7,
  PatternKind.mood => 8,
};

/// Asks every question [table] has enough days for and keeps what survives.
PatternReport findPatterns(
  DayTable table, {
  double falseDiscoveryRate = PatternRules.falseDiscoveryRate,
}) {
  final loggedDays = table.loggedDays;
  if (loggedDays < PatternRules.minLoggedDays) {
    return PatternReport(
      loggedDays: loggedDays,
      questions: 0,
      links: const [],
      stratified: false,
    );
  }
  final items = [...table.items]
    ..sort((a, b) {
      final o = _order(a).compareTo(_order(b));
      return o != 0 ? o : a.id.compareTo(b.id);
    });
  final positions = table.position;
  final strataUsed = positions.toSet().length > 1;
  final questions = <_Question>[];
  final rho = {
    for (final item in items)
      item: lagOneCorrelation(table.has[item]!, table.known[item]!),
  };

  void ask(PatternItem a, PatternItem b, {required bool nextDay}) {
    final knownA = table.known[a]!, hasA = table.has[a]!;
    final knownB = table.known[b]!, hasB = table.has[b]!;
    final split = !a.isCycle;
    // [total, exposed, outcomes, both] per stratum.
    final counts = List<List<int>>.generate(
      CyclePosition.values.length,
      (_) => [0, 0, 0, 0],
    );
    final last = table.length - (nextDay ? 1 : 0);
    for (var d = 0; d < last; d++) {
      final e = d + (nextDay ? 1 : 0);
      if (!knownA[d] || !knownB[e]) continue;
      final c = counts[split ? positions[e].index : 0];
      c[0]++;
      final x = hasA[d], y = hasB[e];
      if (x) c[1]++;
      if (y) c[2]++;
      if (x && y) c[3]++;
    }
    var total = 0, exposed = 0, outcomes = 0;
    for (final c in counts) {
      total += c[0];
      exposed += c[1];
      outcomes += c[2];
    }
    if (exposed < PatternRules.minGroup ||
        total - exposed < PatternRules.minGroup ||
        outcomes < PatternRules.minOutcome ||
        total - outcomes < PatternRules.minOutcome) {
      return;
    }
    questions.add(
      _Question(a, b, nextDay, rhoA: rho[a]!, rhoB: rho[b]!, [
        for (final c in counts)
          if (c[0] > 0)
            StratumTable(
              total: c[0],
              exposed: c[1],
              outcomes: c[2],
              both: c[3],
            ),
      ]),
    );
  }

  for (var i = 0; i < items.length; i++) {
    final a = items[i];
    for (var j = i + 1; j < items.length; j++) {
      final b = items[j];
      if (b.isCycle) continue;
      ask(a, b, nextDay: false);
    }
    if (a.isCycle) continue;
    for (final b in items) {
      if (b == a || b.isCycle) continue;
      // The day after is asked between a day's habits or body (sleep, water,
      // energy, movement, medicine, pain) and everything else, both ways.
      // Symptom to symptom and mood to mood on the next day are left out:
      // they mostly run on from one day to the next, and every question
      // asked raises the bar for all the others.
      if (!a.isDayMeasure && !b.isDayMeasure) continue;
      ask(a, b, nextDay: true);
    }
  }

  // Two families, each corrected on its own: cycle position against
  // everything, and pairs. Cycle position links are common and strong, and
  // in one family they would lower the bar for every pair.
  final q = List<double>.filled(questions.length, 1);
  for (final cycle in [true, false]) {
    final family = [
      for (var i = 0; i < questions.length; i++)
        if (questions[i].exposure.isCycle == cycle) i,
    ];
    final adjusted = benjaminiHochberg([
      for (final i in family) questions[i].p,
    ]);
    for (final (k, i) in family.indexed) {
      q[i] = adjusted[k];
    }
  }
  final links = <PatternLink>[];
  // Each family gets half the rate, so the two together stay within it.
  final perFamily = falseDiscoveryRate / 2;
  for (var i = 0; i < questions.length; i++) {
    if (q[i] > perFamily) continue;
    final x = questions[i];
    var withCount = 0, withDays = 0, otherCount = 0, otherDays = 0;
    for (final s in x.strata) {
      withCount += s.both;
      withDays += s.exposed;
      otherCount += s.outcomes - s.both;
      otherDays += s.total - s.exposed;
    }
    final link = PatternLink(
      exposure: x.exposure,
      outcome: x.outcome,
      nextDay: x.nextDay,
      withCount: withCount,
      withDays: withDays,
      otherCount: otherCount,
      otherDays: otherDays,
      p: x.p,
      q: q[i],
      stratified: strataUsed && !x.exposure.isCycle,
    );
    // Adjusting for the cycle can flip a crude difference; a sentence whose
    // counts point the other way from the test would mislead, so it is left
    // out.
    if (link.more != x.result.more) continue;
    if ((link.withShare - link.otherShare).abs() < PatternRules.minDifference) {
      continue;
    }
    links.add(link);
  }
  links.sort((a, b) {
    final byP = a.p.compareTo(b.p);
    if (byP != 0) return byP;
    return a.id.compareTo(b.id);
  });
  return PatternReport(
    loggedDays: loggedDays,
    questions: questions.length,
    links: links,
    stratified: strataUsed,
  );
}
