import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/utils/calendar_day.dart';
import '../domain/cycle_models.dart';
import '../domain/history_import_plan.dart';
import '../domain/logging_catalog.dart';
import 'cycle_tracker_controller.dart';
import 'life_stage_provider.dart';

/// Marks periods an import added. Kept from the first importer, so periods it
/// added can still be found.
const historyImportedPrefix = 'import-';

/// The last import, so it can be undone after a restart. Listed in
/// `storage_registry.dart`.
const historyImportUndoKey = 'cc.import.last_undo.v1';

/// What one import changed, enough to take it back.
class HistoryImportRecord {
  const HistoryImportRecord({
    required this.at,
    required this.added,
    required this.replaced,
    required this.days,
    this.failedDays = 0,
  });

  final DateTime at;

  /// Periods that did not exist before, by id.
  final List<String> added;

  /// Recorded periods changed to the file's dates, as they were.
  final List<({String id, DateTime start, DateTime? end})> replaced;

  /// Day fields written, with what they held before.
  final List<({DateTime day, String field, Object? before, Object after})> days;

  /// Days the tracker refused, so nothing was written for them.
  final int failedDays;

  int get count => added.length + replaced.length + days.length;

  static String _date(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  static DateTime _parse(String s) {
    final p = s.split('-').map(int.parse).toList();
    return DateTime(p[0], p[1], p[2]);
  }

  static Object? _encode(Object? v) => v is FlowIntensity ? v.name : v;

  static Object? _decode(String field, Object? v) {
    if (v == null) return null;
    if (field == 'flow') return FlowIntensity.values.byName(v as String);
    if (field == 'temperatureCelsius') return (v as num).toDouble();
    return v;
  }

  Map<String, Object?> toJson() => {
    'at': at.toIso8601String(),
    'added': added,
    'replaced': [
      for (final r in replaced)
        {
          'id': r.id,
          'start': _date(r.start),
          if (r.end != null) 'end': _date(r.end!),
        },
    ],
    'days': [
      for (final d in days)
        {
          'day': _date(d.day),
          'field': d.field,
          'before': _encode(d.before),
          'after': _encode(d.after),
        },
    ],
  };

  static HistoryImportRecord? fromJson(Object? json) {
    try {
      if (json is! Map) return null;
      return HistoryImportRecord(
        at: DateTime.parse(json['at'] as String),
        added: [...(json['added'] as List).cast<String>()],
        replaced: [
          for (final r in (json['replaced'] as List).cast<Map>())
            (
              id: r['id'] as String,
              start: _parse(r['start'] as String),
              end: r['end'] == null ? null : _parse(r['end'] as String),
            ),
        ],
        days: [
          for (final d in (json['days'] as List).cast<Map>())
            (
              day: _parse(d['day'] as String),
              field: d['field'] as String,
              before: _decode(d['field'] as String, d['before']),
              after: _decode(d['field'] as String, d['after'])!,
            ),
        ],
      );
    } catch (_) {
      // A damaged record only means there is nothing to undo.
      return null;
    }
  }
}

final historyImporterProvider = Provider<HistoryImporter>(HistoryImporter.new);

/// The last import that can still be undone, or null.
final lastHistoryImportProvider = FutureProvider<HistoryImportRecord?>((
  ref,
) async {
  final raw = (await SharedPreferences.getInstance()).getString(
    historyImportUndoKey,
  );
  if (raw == null) return null;
  try {
    return HistoryImportRecord.fromJson(jsonDecode(raw));
  } on FormatException {
    return null;
  }
});

class HistoryImporter {
  HistoryImporter(this._ref);
  final Ref _ref;

  CycleTrackerController get _tracker =>
      _ref.read(cycleTrackerControllerProvider.notifier);

  Future<List<CycleEvent>> _periods() async =>
      (await _ref.read(cycleTrackerControllerProvider.future)).periods;

  /// Adds what [plan] found new and, when [useTheirs], replaces the clashes
  /// with the file's values. Everything else that is recorded stays. Returns
  /// what was done, which is also kept for [undo].
  ///
  /// After a birth or loss, bleeding in the file does not switch estimates
  /// back on unless [periodsReturned]: the person said it was a period.
  Future<HistoryImportRecord> run(
    HistoryPlan plan, {
    required bool useTheirs,
    bool periodsReturned = false,
    void Function(double progress)? onProgress,
  }) async {
    final beforeEvents = {for (final p in await _periods()) p.id: p};
    final before = beforeEvents.keys.toSet();
    final batch =
        '$historyImportedPrefix${DateTime.now().millisecondsSinceEpoch}';
    final replaced = <({String id, DateTime start, DateTime? end})>[];
    final written =
        <({DateTime day, String field, Object? before, Object after})>[];
    var failed = 0;

    final ended = await _ref.read(postpartumProvider.future);
    if (ended != null && !periodsReturned) {
      // Before the periods themselves, so no estimate shows in between.
      final asked = plan.bleedsAfter(ended.since, useTheirs: useTheirs);
      await _ref.read(postpartumProvider.notifier).addNotReturns({
        for (final (i, period) in plan.newPeriods.indexed)
          if (asked.contains(period)) '$batch-$i',
        if (useTheirs)
          for (final clash in plan.periodClashes)
            if (asked.contains(clash.theirs)) clash.mine.id,
      });
    }

    for (final (i, period) in plan.newPeriods.indexed) {
      await _tracker.upsertPeriod(
        startDate: period.start,
        endDate: period.end,
        existingId: '$batch-$i',
      );
    }
    if (useTheirs) {
      for (final clash in plan.periodClashes) {
        final mine = clash.mine;
        await _tracker.upsertPeriod(
          existingId: mine.id,
          startDate: clash.theirs.start,
          endDate: clash.theirs.end ?? mine.endDate,
          flow: mine.flow,
          symptoms: mine.symptoms,
          notes: mine.notes,
        );
        replaced.add((
          id: mine.id,
          start: calendarDay(mine.startDate),
          end: mine.endDate == null ? null : calendarDay(mine.endDate!),
        ));
      }
    }

    // One save per day, with every field of that day.
    final byDay = <DateTime, List<DayValue>>{};
    for (final value in [
      ...plan.newValues,
      if (useTheirs) ...plan.valueClashes,
    ]) {
      byDay.putIfAbsent(value.day, () => []).add(value);
    }
    final days = byDay.keys.toList()..sort();
    for (final (i, day) in days.indexed) {
      final dayWritten =
          <({DateTime day, String field, Object? before, Object after})>[];
      try {
        await _tracker.patchLog(day, (latest) {
          dayWritten.clear();
          var log = latest;
          for (final value in byDay[day]!) {
            final now = recordedValue(log, value.field);
            // Only over what the plan saw: a value changed since is kept.
            if (now != value.mine) continue;
            log = LoggingCatalog.field(
              value.field,
            )!.binding.write(log, value.value);
            dayWritten.add((
              day: day,
              field: value.field,
              before: now,
              after: value.value,
            ));
          }
          return log;
        });
        written.addAll(dayWritten);
      } catch (_) {
        failed++;
      }
      onProgress?.call((i + 1) / days.length);
    }

    // Bleeding days written can stretch a recorded period; that is part of
    // this import too.
    for (final now in await _periods()) {
      final was = beforeEvents[now.id];
      if (was == null || replaced.any((r) => r.id == now.id)) continue;
      if (calendarDay(was.startDate) != calendarDay(now.startDate) ||
          was.endDate != now.endDate) {
        replaced.add((
          id: was.id,
          start: calendarDay(was.startDate),
          end: was.endDate == null ? null : calendarDay(was.endDate!),
        ));
      }
    }
    final replacedIds = {for (final r in replaced) r.id};
    final record = HistoryImportRecord(
      at: DateTime.now(),
      // Ours, and any the tracker made from the bleeding days written.
      added: [
        for (final p in await _periods())
          if (!before.contains(p.id) && !replacedIds.contains(p.id)) p.id,
      ],
      replaced: replaced,
      days: written,
      failedDays: failed,
    );
    await (await SharedPreferences.getInstance()).setString(
      historyImportUndoKey,
      jsonEncode(record.toJson()),
    );
    _ref.invalidate(lastHistoryImportProvider);
    return record;
  }

  /// Takes [record] back. A day field changed since the import keeps the
  /// newer value.
  Future<void> undo(HistoryImportRecord record) async {
    final byDay =
        <DateTime, List<({String field, Object? before, Object after})>>{};
    for (final d in record.days) {
      byDay.putIfAbsent(d.day, () => []).add((
        field: d.field,
        before: d.before,
        after: d.after,
      ));
    }
    for (final MapEntry(key: day, value: fields) in byDay.entries) {
      await _tracker.patchLog(day, (latest) {
        var log = latest;
        for (final f in fields) {
          if (recordedValue(log, f.field) != f.after) continue;
          final binding = LoggingCatalog.field(f.field)!.binding;
          log = f.before == null
              ? binding.clear(log)
              : binding.write(log, f.before);
        }
        return log;
      });
    }
    final existing = {for (final p in await _periods()) p.id: p};
    for (final id in record.added) {
      if (existing.containsKey(id)) await _tracker.deletePeriod(id);
    }
    await _ref
        .read(postpartumProvider.notifier)
        .removeNotReturns(record.added.toSet());
    for (final r in record.replaced) {
      // Put back even when taking a bleeding day back removed it.
      final now = existing[r.id];
      await _tracker.upsertPeriod(
        existingId: r.id,
        startDate: r.start,
        endDate: r.end,
        flow: now?.flow ?? FlowIntensity.medium,
        symptoms: now?.symptoms ?? const [],
        notes: now?.notes ?? '',
      );
    }
    await (await SharedPreferences.getInstance()).remove(historyImportUndoKey);
    _ref.invalidate(lastHistoryImportProvider);
  }
}
