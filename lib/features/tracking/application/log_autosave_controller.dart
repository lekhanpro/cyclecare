import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/calendar_day.dart';
import '../domain/cycle_models.dart';
import '../domain/daily_log_validator.dart';
import '../domain/log_edit.dart';
import '../domain/period_editing.dart';
import 'cycle_tracker_controller.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Autosave for the daily log
//
// The form never holds a copy of the day. It queues small edits, shows them at
// once over what is stored, and this controller writes them through the
// tracker's queue a moment later. Edits outlive the screen: they are written
// when the app leaves the foreground, and kept with a retry when writing fails.
// ─────────────────────────────────────────────────────────────────────────────

/// Long enough to join quick taps into one write, short enough to feel saved.
const Duration kLogAutosaveDelay = Duration(milliseconds: 450);

/// Something the bleeding just saved did, or asks.
class LogBleedingEvent {
  const LogBleedingEvent(this.day, {this.change, this.offer});
  final DateTime day;
  final PeriodChange? change;
  final PeriodOffer? offer;
}

class LogAutosaveState {
  const LogAutosaveState({
    this.pending = const {},
    this.undo = const {},
    this.saved = const {},
    this.failed = false,
    this.event,
    this.offers = const {},
  });

  /// Edits not written yet, by day.
  final Map<DateTime, List<LogEdit>> pending;

  /// Steps back, newest last, for days edited since the app opened.
  final Map<DateTime, List<List<LogEdit>>> undo;

  /// Days something was saved for since the app opened.
  final Set<DateTime> saved;

  /// The last write failed. Its edits are still in [pending].
  final bool failed;

  final LogBleedingEvent? event;

  /// Questions about bleeding that have not been answered, by day. Kept here,
  /// not in the log screen, so closing the log before the answer (or before
  /// the write that asks it) does not lose them. Cleared by an answer or by a
  /// new value for the flow.
  final Map<DateTime, PeriodOffer> offers;

  /// [stored] as the person sees it: with the edits still on their way.
  DailyLog view(DateTime day, DailyLog? stored) =>
      (pending[calendarDay(day)] ?? const <LogEdit>[]).fold(
        stored ?? DailyLog(date: calendarDay(day)),
        (log, edit) => edit.apply(log),
      );

  bool isPending(DateTime day) =>
      pending[calendarDay(day)]?.isNotEmpty ?? false;
  bool canUndo(DateTime day) => undo[calendarDay(day)]?.isNotEmpty ?? false;

  LogAutosaveState copyWith({
    Map<DateTime, List<LogEdit>>? pending,
    Map<DateTime, List<List<LogEdit>>>? undo,
    Set<DateTime>? saved,
    bool? failed,
    LogBleedingEvent? event,
    Map<DateTime, PeriodOffer>? offers,
  }) => LogAutosaveState(
    pending: pending ?? this.pending,
    undo: undo ?? this.undo,
    saved: saved ?? this.saved,
    failed: failed ?? this.failed,
    event: event ?? this.event,
    offers: offers ?? this.offers,
  );
}

final logAutosaveProvider =
    NotifierProvider<LogAutosaveController, LogAutosaveState>(
      LogAutosaveController.new,
    );

class LogAutosaveController extends Notifier<LogAutosaveState> {
  Timer? _timer;
  Future<bool>? _running;

  /// Period changes made by bleeding logged here, so undoing the bleeding
  /// takes the period back with it.
  final _changes = <DateTime, PeriodChange>{};
  final _takeBack = <DateTime>{};
  bool _disposed = false;

  @override
  LogAutosaveState build() {
    final lifecycle = AppLifecycleListener(
      onInactive: flush,
      onHide: flush,
      onPause: flush,
      onResume: () {
        if (state.failed) flush();
      },
    );
    ref.onDispose(() {
      _disposed = true;
      _timer?.cancel();
      lifecycle.dispose();
    });
    return const LogAutosaveState();
  }

  DailyLog? _stored(DateTime day) =>
      ref.read(cycleTrackerControllerProvider).valueOrNull?.logFor(day);

  /// The steps back there are, by day.
  Map<DateTime, List<List<LogEdit>>> get stepsBack => state.undo;

  /// Queues [edits] as one step, which [undo] takes back together. Returns
  /// the reason when the result is not a valid day; nothing is queued then.
  DailyLogIssue? edit(DateTime date, List<LogEdit> edits) {
    final day = calendarDay(date);
    final before = state.view(day, _stored(day));
    var after = before;
    final inverse = <LogEdit>[];
    for (final edit in edits) {
      inverse.insertAll(0, edit.inverse(after));
      after = edit.apply(after);
    }
    final known = DailyLogValidator.validate(before).toSet();
    for (final issue in DailyLogValidator.validate(after)) {
      if (!known.contains(issue)) return issue;
    }

    final steps = [...?state.undo[day]];
    final queue = state.pending[day] ?? const [];
    // Typing "36.55" or dragging a slider is one step, not five.
    final continues =
        edits.length == 1 &&
        edits.single.item == null &&
        steps.isNotEmpty &&
        steps.last.length == 1 &&
        steps.last.single.key == edits.single.key &&
        queue.any((queued) => queued.key == edits.single.key);
    if (continues) {
      steps.last = [
        steps.last.single.retarget(edits.single.field.binding.read(after)),
      ];
    } else if (inverse.isNotEmpty) {
      steps.add(inverse);
    }
    _queue(day, edits, steps);
    return null;
  }

  /// Takes back the last step made on [date].
  void undo(DateTime date) {
    final day = calendarDay(date);
    final steps = [...?state.undo[day]];
    if (steps.isEmpty) return;
    final step = steps.removeLast();
    if (step.any((edit) => edit.field.id == 'flow') &&
        _changes.containsKey(day)) {
      _takeBack.add(day);
    }
    _queue(day, step, steps);
  }

  /// The question about [date]'s bleeding was answered, either way.
  void settleOffer(DateTime date) {
    final day = calendarDay(date);
    if (!state.offers.containsKey(day)) return;
    state = state.copyWith(offers: {...state.offers}..remove(day));
  }

  /// Bleeding for [date] was written elsewhere. [offer] is the question it
  /// leaves, or null when it answers the one there was.
  void bleedingWritten(DateTime date, PeriodOffer? offer) {
    final day = calendarDay(date);
    if (offer == null) return settleOffer(day);
    state = state.copyWith(offers: {...state.offers, day: offer});
  }

  void _queue(DateTime day, List<LogEdit> edits, List<List<LogEdit>> steps) {
    final keys = {for (final edit in edits) edit.key};
    // A new flow makes any question about the old one moot.
    final offers = edits.any((edit) => edit.field.id == 'flow')
        ? ({...state.offers}..remove(day))
        : null;
    state = state.copyWith(
      offers: offers,
      pending: {
        ...state.pending,
        day: [
          for (final queued in state.pending[day] ?? const <LogEdit>[])
            // A later value of the same thing replaces the earlier one, except
            // where the later one only applies on top of it.
            if (!keys.contains(queued.key) || edits.any((edit) => edit.isUndo))
              queued,
          ...edits,
        ],
      },
      undo: {...state.undo, day: steps},
    );
    _timer?.cancel();
    _timer = Timer(kLogAutosaveDelay, flush);
  }

  /// Forgets the steps back for [date], after the whole day was replaced.
  void clearUndo(DateTime date) {
    final day = calendarDay(date);
    _changes.remove(day);
    state = state.copyWith(undo: {...state.undo}..remove(day));
  }

  /// Writes everything waiting. True when nothing is left.
  Future<bool> flush() {
    _timer?.cancel();
    // The screen flushes as it closes, which may be the app closing.
    if (_disposed) return Future.value(true);
    // Runs after a write already under way, never beside it.
    final previous = _running;
    final run = () async {
      if (previous != null) await previous;
      return _writeAll();
    }();
    _running = run;
    run.whenComplete(() {
      if (identical(_running, run)) _running = null;
    });
    return run;
  }

  Future<bool> _writeAll() async {
    for (final day in state.pending.keys.toList()) {
      final edits = state.pending[day] ?? const [];
      if (edits.isEmpty) continue;
      final tracker = ref.read(cycleTrackerControllerProvider.notifier);
      try {
        final result = await tracker.patchLog(
          day,
          (latest) => edits.fold(latest, (log, edit) => edit.apply(log)),
        );
        LogBleedingEvent? event;
        final change = result.periodChange;
        final taken = _takeBack.remove(day) ? _changes.remove(day) : null;
        if (taken != null) {
          await tracker.undoPeriodChange(taken);
        } else if (change != null || result.offer != null) {
          if (change != null) _changes[day] = change;
          event = LogBleedingEvent(day, change: change, offer: result.offer);
        }
        if (_disposed) return true;
        _written(day, edits);
        // A flow tapped while this was written has the last word.
        final newer = (state.pending[day] ?? const <LogEdit>[]).any(
          (edit) => edit.field.id == 'flow',
        );
        final offer = taken == null && !newer ? result.offer : null;
        state = state.copyWith(
          saved: {...state.saved, day},
          event: event,
          offers: offer == null ? null : {...state.offers, day: offer},
        );
      } on InvalidDailyLogException catch (error) {
        if (_disposed) return false;
        // Checked when queued, so only a day that changed underneath gets
        // here. Dropping the edit it refuses lets the others through.
        final refused = {for (final issue in error.issues) issue.field};
        final dropped = [
          for (final edit in edits)
            if (refused.contains(edit.field.id) ||
                refused.contains(edit.field.jsonKey))
              edit,
        ];
        _written(day, dropped.isEmpty ? edits : dropped);
        return _writeAll();
      } catch (_) {
        if (!_disposed) state = state.copyWith(failed: true);
        return false;
      }
    }
    if (state.failed) state = state.copyWith(failed: false);
    return true;
  }

  /// Takes [done] off the queue. Edits made while it was written stay.
  void _written(DateTime day, List<LogEdit> done) {
    final left = [
      for (final edit in state.pending[day] ?? const <LogEdit>[])
        if (!done.any((other) => identical(other, edit))) edit,
    ];
    final pending = {...state.pending};
    left.isEmpty ? pending.remove(day) : pending[day] = left;
    state = state.copyWith(pending: pending);
  }
}
