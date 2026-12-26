import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../tracking/application/cycle_tracker_controller.dart';
import '../../tracking/domain/cycle_models.dart';
import '../../tracking/domain/log_edit.dart';
import '../../tracking/domain/logging_catalog.dart';
import '../../tracking/domain/period_editing.dart';
import '../domain/quick_words_parser.dart';

/// What one save did, so it can be taken back.
class QuickWordsSaved {
  const QuickWordsSaved({
    required this.day,
    required this.undo,
    required this.count,
    this.periodChange,
  });

  final DateTime day;

  /// Replayed over the day as stored at the time of the undo. Each one only
  /// applies while the field still holds what this save put there.
  final List<LogEdit> undo;

  /// How many entries were recorded, the note included.
  final int count;

  /// Set when the flow recorded started or extended a period.
  final PeriodChange? periodChange;
}

final quickWordsSaverProvider = Provider<QuickWordsSaver>(QuickWordsSaver.new);

/// Saves a parse through the tracker's own queue: the day is read, the edits
/// are applied on top of what is stored and validated there. Nothing here
/// holds a copy of the day.
class QuickWordsSaver {
  QuickWordsSaver(this._ref);

  final Ref _ref;

  CycleTrackerController get _tracker =>
      _ref.read(cycleTrackerControllerProvider.notifier);

  /// Records [result]'s entries, and [note] added to the day's note when it is
  /// given. Throws `InvalidDailyLogException` without writing anything when
  /// the day would not be valid.
  Future<QuickWordsSaved> save(QuickWordsResult result, {String? note}) async {
    final notes = LoggingCatalog.field('notes')!;
    final undo = <LogEdit>[];
    final saved = await _tracker.patchLog(result.day, (latest) {
      undo.clear();
      var log = latest;
      final edits = [
        for (final entry in result.entries) ...entry.editsOn(latest),
        if (note != null && note.trim().isNotEmpty)
          LogEdit.set(
            notes,
            latest.notes.trim().isEmpty
                ? note.trim()
                : '${latest.notes.trimRight()}\n${note.trim()}',
          ),
      ];
      for (final edit in edits) {
        undo.insertAll(0, edit.inverse(log));
        log = edit.apply(log);
      }
      return log;
    });
    return QuickWordsSaved(
      day: result.day,
      undo: List.unmodifiable(undo),
      count:
          result.entries.length +
          (note != null && note.trim().isNotEmpty ? 1 : 0),
      periodChange: saved.periodChange,
    );
  }

  /// Takes [saved] back. A field changed again since is left as it is now.
  Future<void> undo(QuickWordsSaved saved) async {
    await _tracker.patchLog(
      saved.day,
      (latest) =>
          saved.undo.fold<DailyLog>(latest, (log, edit) => edit.apply(log)),
    );
    final change = saved.periodChange;
    if (change != null) await _tracker.undoPeriodChange(change);
  }
}
