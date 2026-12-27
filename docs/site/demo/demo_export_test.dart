// Runs the app's own code on made-up people and writes docs/site/demo/demo.json,
// which the website shows. Nothing on the website works out a date by itself.
//
//   flutter test docs/site/demo/demo_export_test.dart
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/partner/application/partner_sharing_controller.dart';
import 'package:cyclecare/features/partner/domain/partner_help.dart';
import 'package:cyclecare/features/partner/domain/partner_share_code.dart';
import 'package:cyclecare/features/partner/domain/partner_snapshot_builder.dart';
import 'package:cyclecare/features/quick_words/domain/quick_words_parser.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/cycle_prediction_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// The sample person's first day: day 23 is Saturday 26 December 2026.
final _start = DateTime(2026, 12, 4);

const _sources = [
  'lib/features/tracking/domain/cycle_prediction_service.dart',
  'lib/features/tracking/domain/cycle_models.dart',
  'lib/features/quick_words/domain/quick_words_parser.dart',
  'lib/features/quick_words/domain/quick_words_lexicon.dart',
  'lib/features/partner/domain/partner_snapshot_builder.dart',
  'lib/features/partner/domain/partner_share_code.dart',
];

String _iso(DateTime d) => d.toIso8601String().substring(0, 10);

List<CycleEvent> _periods(DateTime start, List<int> lengths) {
  final out = <CycleEvent>[];
  var at = start;
  for (var i = 0; i <= lengths.length; i++) {
    out.add(
      CycleEvent(
        id: 'p$i',
        startDate: at,
        endDate: addCalendarDays(at, 4),
        flow: FlowIntensity.medium,
      ),
    );
    if (i < lengths.length) at = addCalendarDays(at, -lengths[i]);
  }
  return out;
}

CyclePrediction _predict(DateTime start, List<int> lengths, DateTime today) =>
    const CyclePredictionService().buildPrediction(
      periods: _periods(start, lengths),
      preferences: const CyclePreferences(
        averageCycleLength: 28,
        averagePeriodLength: 5,
        onboardingCompleted: true,
      ),
      referenceDate: today,
    )!;

Map<String, Object?> _dates(CyclePrediction p) => {
  'likely': _iso(p.nextPeriodStart),
  'from': _iso(p.nextPeriodEarliest!),
  'to': _iso(p.nextPeriodLatest!),
  'days': p.daysUntilPeriod,
};

void main() {
  test('export', () {
    // The same history as the pictures of the app (test/shots/shot_harness.dart).
    const steady = [28, 27, 29, 28, 28, 28];
    final ring = <Map<String, Object?>>[];
    for (var day = 1; day <= 28; day++) {
      final today = addCalendarDays(_start, day - 1);
      final p = _predict(_start, steady, today);
      ring.add({
        'day': day,
        'date': _iso(today),
        'phase': p.currentPhase.label,
        'late': p.isLate,
        ..._dates(p),
        'fertileFrom': _iso(p.fertileWindowStart),
        'fertileTo': _iso(p.fertileWindowEnd),
        'mostFertileFrom': p.likelyFertileStart == null ? null : _iso(p.likelyFertileStart!),
        'mostFertileTo': p.likelyFertileEnd == null ? null : _iso(p.likelyFertileEnd!),
        'ovulation': _iso(p.ovulationDate),
      });
    }

    final june = DateTime(2026, 6, 1);
    final vary = {
      for (final (name, lengths) in const [
        ('hardly', [28, 28, 28, 28, 28, 28]),
        ('bit', [30, 27, 28, 26, 29, 28]),
        ('lot', [24, 37, 28, 41, 26, 33]),
      ])
        name: {
          'lengths': lengths,
          'start': _iso(june),
          ..._dates(_predict(june, lengths, addCalendarDays(june, 9))),
        },
    };

    final today = addCalendarDays(_start, 22);
    final words = [
      for (final text in const [
        'bad cramps since morning, sad, slept 6 hours, took ibuprofen',
        'happy, 6 glasses of water, went for a run, no headache',
        'tired, bloated, slept 9 hours, light flow',
        'back pain 4, anxious, yoga, drank 2 l of water',
      ])
        () {
          final r = parseQuickWords(text, today: today);
          return {
            'text': text,
            'entries': [
              for (final e in r.entries)
                {
                  'field': e.field.id,
                  'label': e.label,
                  'words': e.words,
                  'level': e.level,
                  'value': e.value?.toString(),
                },
            ],
            'leftOut': r.leftOut,
            'unknown': [for (final u in r.unknown) u.words],
          };
        }(),
    ];

    PartnerSnapshot snapshot(DateTime day) => buildPartnerSnapshot(
      prediction: _predict(_start, steady, day),
      todayLog: DailyLog(date: day, mood: 'Calm'),
      options: const PartnerSharingOptions(
        sharePhase: true,
        shareNextPeriod: true,
        shareMood: true,
        helps: {HelpIdea.heat, HelpIdea.rest},
      ),
      ownerName: 'Asha',
      now: day,
    );
    Map<String, Object?> note(PartnerSnapshot s, DateTime day) => {
      'part': s.part?.label,
      'cycleDay': s.cycleDay,
      'from': s.nextPeriodEarliest == null ? null : _iso(s.nextPeriodEarliest!),
      'to': s.nextPeriodLatest == null ? null : _iso(s.nextPeriodLatest!),
      'inFrom': s.nextPeriodEarliest == null
          ? null
          : calendarDaysBetween(day, s.nextPeriodEarliest!),
      'inTo': s.nextPeriodLatest == null
          ? null
          : calendarDaysBetween(day, s.nextPeriodLatest!),
      'mood': s.mood,
      'helps': [for (final h in s.helps ?? const <HelpIdea>[]) h.label],
      'noEstimate': s.noEstimate,
      'opensDays': calendarDaysBetween(day, s.expiresAt),
    };
    final lateDay = addCalendarDays(_start, 33);

    final out = File('docs/site/demo/demo.json');
    out.writeAsStringSync(
      '${const JsonEncoder.withIndent(' ').convert({
        'ring': ring,
        'vary': vary,
        'words': words,
        'note': note(snapshot(today), today),
        'late': note(snapshot(lateDay), lateDay),
        'sources': {for (final s in _sources) s: sha256.convert(File(s).readAsBytesSync()).toString()},
      })}\n',
    );
  });
}
