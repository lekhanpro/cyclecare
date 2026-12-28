// Works out, on the Dart virtual machine, what the browser has to show.
//   node tool/web/tryout/estimates.mjs build/tryout-people.json
//   flutter test --no-pub --dart-define=PEOPLE=build/tryout-people.json --dart-define=OUT=... tool/web/tryout/estimates_test.dart
import 'dart:convert';
import 'dart:io';

import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/cycle_prediction_service.dart';
import 'package:flutter_test/flutter_test.dart';

const _people = String.fromEnvironment('PEOPLE');
const _out = String.fromEnvironment('OUT');

void main() {
  test('estimates', () {
    final file =
        jsonDecode(File(_people).readAsStringSync()) as Map<String, dynamic>;
    final today = DateTime.parse(file['today'] as String);
    final out = <String, Object?>{'today': file['today']};
    for (final MapEntry(key: name, value: stores)
        in (file['people'] as Map<String, dynamic>).entries) {
      stores as Map<String, dynamic>;
      List<Map<String, Object?>> rows(String key) =>
          (jsonDecode(stores[key] as String) as List)
              .cast<Map<String, Object?>>();
      DateTime? date(String key) =>
          DateTime.tryParse(stores[key] as String? ?? '');
      final p = const CyclePredictionService().buildPrediction(
        periods: rows('cyclecare.periods.v1').map(CycleEvent.fromJson).toList(),
        logs: rows('cyclecare.daily_logs.v1').map(DailyLog.fromJson).toList(),
        preferences: CyclePreferences.fromJson(
          jsonDecode(stores['cyclecare.preferences.v1'] as String)
              as Map<String, Object?>,
        ),
        referenceDate: today,
        context: PredictionContext(
          polycystic: (stores['cyclecare.health_conditions.v1'] as List? ?? [])
              .contains('pcos'),
          hormonesFrom: date('cc.life.hormones_from'),
          hormonesUntil: date('cc.life.hormones_until'),
        ),
      )!;
      String? day(DateTime? d) => d?.toIso8601String().substring(0, 10);
      out[name] = {
        'cycleDay': p.cycleDay,
        'unknown': p.isTimingUnknown,
        'late': p.isLate,
        'daysLate': p.daysLate,
        'next': day(p.nextPeriodStart),
        'from': day(p.periodRangeStart),
        'to': day(p.periodRangeEnd),
        'original': day(p.originalPeriodStart),
        'ovulation': day(p.ovulationDate),
        'fertileFrom': day(p.fertileWindowStart),
        'fertileTo': day(p.fertileWindowEnd),
        'likelyFrom': day(p.likelyFertileStart),
        'likelyTo': day(p.likelyFertileEnd),
      };
    }
    File(_out)
      ..createSync(recursive: true)
      ..writeAsStringSync(const JsonEncoder.withIndent(' ').convert(out));
  });
}
