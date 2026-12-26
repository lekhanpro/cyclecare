import '../../../core/utils/calendar_day.dart';
import '../../health/domain/bleeding_summary.dart';
import '../../health/domain/medicine.dart';
import '../../health/domain/pain_entry.dart';
import '../../health/domain/pain_history.dart';
import '../../health/domain/premenstrual_checkin.dart';
import 'cycle_health_report.dart';
import 'cycle_models.dart';
import 'record_summaries.dart';

// ─────────────────────────────────────────────────────────────────────────────
// The report as data
//
// Built once and drawn twice: as the preview on screen and as the PDF. Neither
// can show something the other does not, and neither ever sees the raw
// records, so a field that was not chosen cannot reach the file.
// ─────────────────────────────────────────────────────────────────────────────

sealed class ReportBlock {
  const ReportBlock();
}

class ReportLines extends ReportBlock {
  const ReportLines(this.lines);
  final List<String> lines;
}

class ReportTable extends ReportBlock {
  const ReportTable(this.headers, this.rows);
  final List<String> headers;
  final List<List<String>> rows;
}

/// One bleeding day in a strip. Letters as well as shades, so a black and
/// white print still reads.
enum BleedMark {
  notLogged('', 0),
  none('0', 0),

  /// Inside a recorded period, without a flow level.
  period('P', 0.35),
  spotting('S', 0.15),
  light('L', 0.35),
  medium('M', 0.55),
  heavy('H', 0.8),
  veryHeavy('V', 1);

  const BleedMark(this.letter, this.strength);
  final String letter;
  final double strength;
}

class BleedingStripRow {
  const BleedingStripRow(this.start, this.days);
  final DateTime start;

  /// Index 0 is cycle day 1.
  final List<BleedMark> days;
}

class ReportBleedingStrip extends ReportBlock {
  const ReportBleedingStrip(this.rows);
  final List<BleedingStripRow> rows;
  static const legend =
      'S spotting, L light, M medium, H heavy, V very heavy, P period without '
      'a level, 0 no bleeding. Empty means not logged.';
}

class ReportPainChart extends ReportBlock {
  const ReportPainChart(this.days);
  final List<PainByCycleDay> days;
}

/// Front and back of the body, each place with 1 to 3 rings.
class ReportBodyMap extends ReportBlock {
  const ReportBodyMap(this.levels);
  final Map<String, int> levels;
}

class ReportSection {
  const ReportSection(this.title, this.blocks);
  final String title;
  final List<ReportBlock> blocks;
}

class CycleReport {
  const CycleReport({
    required this.start,
    required this.end,
    required this.created,
    required this.sections,
    this.name,
  });

  final DateTime start;
  final DateTime end;
  final DateTime created;
  final String? name;
  final List<ReportSection> sections;

  static const disclaimer =
      'Recorded by the person, not measured by a clinician. It does not '
      'diagnose a condition or confirm ovulation. Missing entries mean not '
      'logged, never "none".';

  /// Every word in the report. For tests that check what is left out.
  String get allText => [
    ?name,
    for (final section in sections) ...[
      section.title,
      for (final block in section.blocks)
        ...switch (block) {
          ReportLines(:final lines) => lines,
          ReportTable(:final headers, :final rows) => [
            ...headers,
            for (final row in rows) ...row,
          ],
          ReportBleedingStrip(:final rows) => [
            for (final row in rows) reportDay(row.start),
          ],
          ReportPainChart(:final days) => [
            for (final day in days) 'Day ${day.cycleDay}: ${day.average}',
          ],
          ReportBodyMap() => const [],
        },
    ],
  ].join('\n');
}

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// "4 Mar 2026": the same everywhere, and never mistaken for another order.
String reportDay(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

/// Longest strip drawn. Longer gaps are stated in the table instead.
const reportStripDays = 45;

CycleReport buildCycleReport({
  required List<CycleEvent> periods,
  required List<DailyLog> logs,
  required HealthReportOptions options,
  required DateTime today,
  List<PainEntry> painEntries = const [],
  List<CheckIn> checkIns = const [],
  List<MedicineDose> medicineDoses = const [],
  CyclePrediction? prediction,
  List<ReportSection> periodCare = const [],
}) {
  final start = calendarDay(options.start), end = calendarDay(options.end);
  bool inRange(DateTime day) {
    final d = calendarDay(day);
    return !d.isBefore(start) && !d.isAfter(end);
  }

  final sorted = [...periods]
    ..sort((a, b) => a.startDate.compareTo(b.startDate));
  final entries = logs.where((l) => inRange(l.date)).toList()
    ..sort((a, b) => a.date.compareTo(b.date));
  final diary = painEntries.where((e) => inRange(e.date)).toList();
  final history = buildPainHistory(diary, entries, start: start, end: end);
  final covered = calendarDaysBetween(start, end) + 1;
  final loggedDays = entries.map((l) => calendarDay(l.date)).toSet().length;

  // ── Cycles ────────────────────────────────────────────────────────────────
  final cycleRows = <List<String>>[];
  final strips = <BleedingStripRow>[];
  final lengths = <int>[], bleeding = <int>[];
  final flowByDay = {for (final l in logs) calendarDay(l.date): l.flow};
  for (final (index, period) in sorted.indexed) {
    final first = calendarDay(period.startDate);
    if (!inRange(first)) continue;
    final last = period.endDate == null ? null : calendarDay(period.endDate!);
    final next = index + 1 < sorted.length
        ? calendarDay(sorted[index + 1].startDate)
        : null;
    final length = next == null ? null : calendarDaysBetween(first, next);
    // An end date in the future is a plan, not a record.
    final ended = last != null && !last.isAfter(today) ? last : null;
    final bled = ended == null ? null : calendarDaysBetween(first, ended) + 1;
    if (length != null && length > 0) lengths.add(length);
    if (bled != null) bleeding.add(bled);
    cycleRows.add([
      reportDay(first),
      bled == null ? 'End not logged' : '$bled days',
      length == null ? 'Current' : '$length days',
      period.excludeFromPredictions ? 'Marked unusual' : '',
    ]);

    final stripEnd = [
      if (next != null) addCalendarDays(next, -1),
      today,
      end,
      addCalendarDays(first, reportStripDays - 1),
    ].reduce((a, b) => a.isBefore(b) ? a : b);
    strips.add(
      BleedingStripRow(first, [
        for (final day in calendarDayRange(first, stripEnd))
          _mark(
            flowByDay[day],
            inPeriod: ended == null ? day == first : !day.isAfter(ended),
          ),
      ]),
    );
  }

  String range(List<int> values, String unit) {
    final low = values.reduce((a, b) => a < b ? a : b);
    final high = values.reduce((a, b) => a > b ? a : b);
    return low == high ? '$low $unit' : '$low to $high $unit';
  }

  final pain = PainSummary(history);
  final heavy = HeavyBleedingSummary(entries);
  final sections = <ReportSection>[
    ReportSection('Summary', [
      ReportLines([
        '${cycleRows.length} ${cycleRows.length == 1 ? 'period' : 'periods'} '
            'recorded.',
        if (lengths.isNotEmpty)
          'Cycle length: ${range(lengths, 'days')} '
              '(${lengths.length} ${lengths.length == 1 ? 'cycle' : 'cycles'}).',
        if (bleeding.isNotEmpty)
          'Bleeding: ${range(bleeding, 'days')} per period.',
        if (pain.painDays > 0)
          'Pain on ${pain.painDays} of ${pain.assessedDays} days with a level.',
        'Something was logged on $loggedDays of $covered days.',
      ]),
    ]),
    ReportSection('Cycles', [
      if (cycleRows.isEmpty)
        const ReportLines(['No periods recorded in these dates.'])
      else ...[
        ReportTable(const ['Started', 'Bleeding', 'Cycle', ''], cycleRows),
      ],
    ]),
    if (strips.isNotEmpty)
      ReportSection('Bleeding by cycle day', [ReportBleedingStrip(strips)]),
    if (heavy.sentence != null || heavy.products != null)
      ReportSection('Bleeding detail', [
        ReportLines([?heavy.sentence, ?heavy.products]),
      ]),
  ];

  // ── Pain ──────────────────────────────────────────────────────────────────
  if (pain.assessedDays > 0 || pain.interferenceAssessed > 0) {
    final byDay = painByCycleDay(history, periods);
    final locations = <String, int>{};
    for (final day in history) {
      for (final place in day.locations) {
        locations[place] = (locations[place] ?? 0) + 1;
      }
    }
    final average = pain.average;
    sections.add(
      ReportSection('Pain', [
        ReportLines([
          if (average != null)
            'Average ${average.toStringAsFixed(1)} of 10 on days with pain. '
                'Highest ${pain.worst} of 10.'
          else if (pain.assessedDays > 0)
            'No pain on the ${pain.assessedDays} days with a level.',
          if (pain.interferenceAssessed > 0)
            'Affected activities on ${pain.interfered} of '
                '${pain.interferenceAssessed} days answered.',
          if (locations.isNotEmpty)
            'Places: ${[for (final e in locations.entries) '${e.key} (${e.value} days)'].join(', ')}.',
          'The daily log and the pain diary are combined. Each day counts '
              'once, at its highest level.',
        ]),
        if (byDay.isNotEmpty) ReportPainChart(byDay),
      ]),
    );
  }
  sections.addAll(periodCare);
  if (options.includePainContext) {
    final contexts = <String, int>{};
    for (final day in history) {
      for (final context in day.contexts) {
        contexts[context] = (contexts[context] ?? 0) + 1;
      }
    }
    sections.add(
      ReportSection('Pain came with', [
        ReportLines(
          contexts.isEmpty
              ? const ['Nothing logged.']
              : [
                  for (final e in contexts.entries)
                    '${e.key}: ${e.value} ${e.value == 1 ? 'day' : 'days'}.',
                ],
        ),
      ]),
    );
  }
  final relief = summariseRelief(diary);
  if (relief.isNotEmpty) {
    sections.add(
      ReportSection('What was tried for pain', [
        ReportLines([
          for (final item in relief) '${item.sentence}.',
          'Pain also eases on its own. This does not show what caused it.',
        ]),
      ]),
    );
  }

  // ── Symptoms and moods ────────────────────────────────────────────────────
  if (options.symptoms.isNotEmpty) {
    final summaries = symptomCycleSummaries(
      sorted,
      entries,
    ).where((s) => options.symptoms.contains(s.symptom)).toList();
    sections.add(
      ReportSection('Symptoms', [
        if (summaries.isEmpty)
          const ReportLines(['None of the chosen symptoms were logged.'])
        else ...[
          ReportTable(
            const ['Symptom', 'Days', 'Cycles'],
            [
              for (final s in summaries)
                [
                  s.symptom,
                  '${s.daysWithSymptom} of ${s.observedDays}',
                  '${s.cyclesWithSymptom} of ${s.observedCycles}',
                ],
            ],
          ),
          ReportLines([
            for (final s in summaries) ?_strengths(s.symptom, entries),
            'Out of days and cycles with any symptom logged. Other days are '
                'left out, not counted as symptom-free.',
          ]),
        ],
      ]),
    );
  }
  if (options.includeMoods) {
    final moodDays = daysWithMood(entries);
    sections.add(
      ReportSection('Moods', [
        if (moodDays == 0)
          const ReportLines(['No moods logged.'])
        else
          ReportTable(
            const ['Mood', 'Days'],
            [
              for (final m in moodDayCounts(entries))
                [m.mood, '${m.count} of $moodDays'],
            ],
          ),
      ]),
    );
  }
  if (options.includePremenstrual) {
    final report = compareCheckIns(
      checkIns,
      periods.where((p) => inRange(p.startDate)).toList(),
    );
    sections.add(
      ReportSection('Week before and week after a period', [
        if (!report.ready || report.items.isEmpty)
          const ReportLines([
            'Not enough daily check-ins in these dates to compare.',
          ])
        else ...[
          ReportTable(
            const [
              'Rated 0 to 4',
              'Week before',
              'Week after',
              'Higher before',
            ],
            [
              for (final c in report.items)
                [
                  c.item.noun,
                  c.before.toStringAsFixed(1),
                  c.after.toStringAsFixed(1),
                  '${c.higherBefore} of ${report.usableCycles} cycles',
                ],
            ],
          ),
          ReportLines([
            report.coverage,
            'Daily ratings in the app\'s own words, not a validated '
                'questionnaire.',
          ]),
        ],
      ]),
    );
  }

  // ── Only when chosen ──────────────────────────────────────────────────────
  if (options.includeMedication) {
    // One row per medicine and dose. Two pages of "taken" help nobody. The
    // daily log and the medicine list are one record here, and a day counts
    // once however often it was written down.
    final byMedicine =
        <
          (String, String),
          ({Set<DateTime> taken, Set<DateTime> missed, Set<DateTime> noted})
        >{};
    ({Set<DateTime> taken, Set<DateTime> missed, Set<DateTime> noted}) row(
      String? name,
      String? dose,
    ) => byMedicine.putIfAbsent((
      name ?? 'Not named',
      dose ?? '',
    ), () => (taken: {}, missed: {}, noted: {}));
    for (final l in entries) {
      if (l.medicineTaken == null &&
          l.medicineName == null &&
          l.medicineDose == null) {
        continue;
      }
      final days = row(l.medicineName, l.medicineDose);
      switch (l.medicineTaken) {
        case true:
          days.taken.add(calendarDay(l.date));
        case false:
          days.missed.add(calendarDay(l.date));
        case null:
          days.noted.add(calendarDay(l.date));
      }
    }
    for (final d in medicineDoses) {
      if (inRange(d.day)) row(d.name, d.dose).taken.add(calendarDay(d.day));
    }
    String days(int count) => '$count ${count == 1 ? 'day' : 'days'}';
    String between(Iterable<DateTime> all) {
      final sorted = all.toSet().toList()..sort();
      return sorted.length == 1
          ? reportDay(sorted.first)
          : '${reportDay(sorted.first)} to ${reportDay(sorted.last)}';
    }

    final rows = [
      for (final MapEntry(:key, :value) in byMedicine.entries)
        [
          key.$1,
          key.$2,
          [
            if (value.taken.isNotEmpty) 'taken ${days(value.taken.length)}',
            if (value.missed.isNotEmpty)
              'not taken ${days(value.missed.length)}',
            if (value.noted.isNotEmpty) 'noted ${days(value.noted.length)}',
          ].join(', '),
          between([...value.taken, ...value.missed, ...value.noted]),
        ],
    ];
    sections.add(
      ReportSection('Medicines', [
        if (rows.isEmpty)
          const ReportLines(['No medicines logged.'])
        else ...[
          ReportTable(const ['Medicine', 'Dose', 'Logged', 'Between'], rows),
          const ReportLines([
            'Days without an entry are not counted as missed.',
          ]),
        ],
      ]),
    );
  }
  if (options.includeTests) {
    final rows = [
      for (final l in entries)
        if (l.ovulationTest != null ||
            l.pregnancyTest != null ||
            l.temperatureCelsius != null ||
            l.cervicalMucus != null ||
            (l.testNote ?? '').isNotEmpty)
          [
            reportDay(l.date),
            [
              if (l.ovulationTest != null) 'LH test: ${l.ovulationTest}',
              if (l.pregnancyTest != null) 'Pregnancy test: ${l.pregnancyTest}',
              if (l.temperatureCelsius != null)
                'Temperature: ${l.temperatureCelsius} °C',
              if (l.temperatureContext.isNotEmpty)
                l.temperatureContext.join(', '),
              if (l.cervicalMucus != null) 'Mucus: ${l.cervicalMucus}',
              if ((l.testNote ?? '').isNotEmpty) l.testNote!,
            ].join('; '),
          ],
    ];
    sections.add(
      ReportSection('Tests and fertility signs', [
        if (rows.isEmpty)
          const ReportLines(['None logged.'])
        else
          ReportTable(const ['Date', 'Recorded'], rows),
      ]),
    );
  }
  if (options.includeNotes) {
    final notes = [
      for (final p in sorted)
        if (inRange(p.startDate) && p.notes.trim().isNotEmpty)
          (p.startDate, 'Period: ${p.notes.trim()}'),
      for (final l in entries)
        if (l.notes.trim().isNotEmpty) (l.date, l.notes.trim()),
      for (final e in diary)
        if (e.notes.trim().isNotEmpty) (e.date, 'Pain: ${e.notes.trim()}'),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    sections.add(
      ReportSection('Notes', [
        ReportLines(
          notes.isEmpty
              ? const ['No notes in these dates.']
              : [for (final (day, text) in notes) '${reportDay(day)}: $text'],
        ),
      ]),
    );
  }
  if (options.includeEstimates) {
    sections.add(
      ReportSection('Estimate', [
        ReportLines([
          // As the app says it: no date when none can be estimated, and a
          // late period called late rather than given a new date.
          prediction == null
              ? 'No estimate available.'
              : prediction.isTimingUnknown
              ? 'No date can be estimated from the recorded cycles.'
              : prediction.isLate
              ? 'The next period is ${prediction.daysLate == 1 ? '1 day' : '${prediction.daysLate} days'} later than '
                    'estimated from past dates.'
              : 'Next period, estimated from past dates: '
                    '${reportDay(prediction.periodRangeStart)} to '
                    '${reportDay(prediction.periodRangeEnd)}. '
                    'A calculation, not a recorded event.',
        ]),
      ]),
    );
  }

  return CycleReport(
    start: start,
    end: end,
    created: calendarDay(today),
    name: options.name,
    sections: sections,
  );
}

/// "Cramps, where a strength was given: light on 1 day, strong on 3 days." Null
/// when no strength was.
String? _strengths(String symptom, List<DailyLog> logs) {
  final counts = <int, int>{};
  for (final log in logs) {
    if (log.symptomLevels[symptom] case final level?) {
      counts[level] = (counts[level] ?? 0) + 1;
    }
  }
  if (counts.isEmpty) return null;
  final parts = [
    for (var level = 1; level <= 3; level++)
      if (counts[level] case final days?)
        '${symptomLevelLabel(level).toLowerCase()} on $days '
            '${days == 1 ? 'day' : 'days'}',
  ];
  return '$symptom, where a strength was given: ${parts.join(', ')}.';
}

BleedMark _mark(FlowIntensity? flow, {required bool inPeriod}) =>
    switch (flow) {
      FlowIntensity.spotting => BleedMark.spotting,
      FlowIntensity.light => BleedMark.light,
      FlowIntensity.medium => BleedMark.medium,
      FlowIntensity.heavy => BleedMark.heavy,
      FlowIntensity.veryHeavy => BleedMark.veryHeavy,
      FlowIntensity.none => BleedMark.none,
      null => inPeriod ? BleedMark.period : BleedMark.notLogged,
    };
