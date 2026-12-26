// The app's own sentence reader and forecast, compiled for the website.
//
//   python3 tool/site/build_demo.py
//
// Nothing here has rules of its own: it calls lib/ and hands back JSON, so the
// page can say truthfully that its demos run the app's code. No Flutter.
import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/quick_words/domain/quick_words_parser.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/cycle_prediction_service.dart';
import 'package:cyclecare/features/tracking/domain/log_symbols.g.dart';

/// What the app would record from [text].
String read(String text) {
  final result = parseQuickWords(text, today: DateTime.now());
  final urgent = result.urgent;
  return jsonEncode({
    'day': result.dayWords,
    'problem': result.dayProblem,
    'entries': [
      for (final e in result.entries)
        {
          'field': e.field.label,
          'label': e.label,
          'level': e.level,
          'detail': e.detail,
          'symbol':
              logSymbols['${e.field.id}|${e.option?.label ?? e.label}'] ??
              logSymbols[e.field.id],
          'id': e.field.id,
        },
    ],
    'unknown': [
      for (final u in result.unknown) {'words': u.words, 'why': u.reason},
    ],
    'no': result.leftOut,
    'urgent': urgent == null ? null : {'title': urgent.title, 'body': urgent.body},
  });
}

/// The forecast after finished cycles of [lengths] days (oldest first), seen on
/// [day] of the cycle in progress. Days are cycle days: 1 is the first.
String forecast(List<int> lengths, int day) {
  final start = DateTime(2026, 6, 1);
  var at = start;
  final periods = <CycleEvent>[
    CycleEvent(id: 'now', startDate: start, endDate: addCalendarDays(start, 4)),
  ];
  for (final (i, length) in lengths.reversed.indexed) {
    at = addCalendarDays(at, -length);
    periods.add(
      CycleEvent(id: '$i', startDate: at, endDate: addCalendarDays(at, 4)),
    );
  }
  final p = const CyclePredictionService().buildPrediction(
    periods: periods,
    preferences: const CyclePreferences(),
    referenceDate: addCalendarDays(start, day - 1),
  );
  if (p == null || p.isTimingUnknown) {
    return jsonEncode({'unknown': p?.timingUnknownReason ?? ''});
  }
  int cycleDay(DateTime d) => calendarDaysBetween(start, d) + 1;
  return jsonEncode({
    'from': cycleDay(p.periodRangeStart),
    'to': cycleDay(p.periodRangeEnd),
    'likely': cycleDay(p.nextPeriodStart),
    'word': p.confidenceLabel,
    'late': p.isLate,
  });
}

void main() {
  globalContext['cyclecare'] = {
    'read': null,
  }.jsify();
  final api = globalContext['cyclecare']! as JSObject;
  api['read'] = ((JSString text) => read(text.toDart).toJS).toJS;
  api['forecast'] = ((JSArray<JSNumber> lengths, JSNumber day) => forecast([
    for (final n in lengths.toDart) n.toDartInt,
  ], day.toDartInt).toJS).toJS;
}
