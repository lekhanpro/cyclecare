// ─────────────────────────────────────────────────────────────────────────────
// Contractions
//
// A record of timings to share with a midwife or maternity team. The app
// never says when to go to hospital or call; that advice comes from the
// person's own care team.
// ─────────────────────────────────────────────────────────────────────────────

class Contraction {
  const Contraction({required this.id, required this.start, this.end});

  final String id;
  final DateTime start;

  /// Null while the contraction is still being timed.
  final DateTime? end;

  bool get inProgress => end == null;

  /// Null while in progress.
  Duration? get duration => end?.difference(start);

  Contraction copyWith({DateTime? end}) =>
      Contraction(id: id, start: start, end: end ?? this.end);

  /// Times are written in UTC (with a `Z`), so a contraction still being
  /// timed keeps its true start across a restart in another time zone or
  /// after a daylight-saving change.
  Map<String, Object?> toJson() => {
        'id': id,
        'start': start.toUtc().toIso8601String(),
        if (end != null) 'end': end!.toUtc().toIso8601String(),
      };

  /// Null for a row that cannot be read, so one bad row never drops the rest.
  /// Times are returned in local time.
  static Contraction? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'];
    final start = _readTime(json['start']);
    if (id is! String || id.isEmpty || start == null) return null;
    final rawEnd = json['end'];
    DateTime? end;
    if (rawEnd != null) {
      end = _readTime(rawEnd);
      if (end == null || end.isBefore(start)) return null;
    }
    return Contraction(id: id, start: start, end: end);
  }

  static DateTime? _readTime(Object? value) =>
      value is String ? DateTime.tryParse(value)?.toLocal() : null;
}

/// Summary over a recent window (default the last 60 minutes).
class ContractionStats {
  const ContractionStats({
    required this.window,
    required this.count,
    required this.completedCount,
    this.averageDuration,
    this.averageInterval,
    this.lastInterval,
  });

  /// Contractions that started within [window] before `now`, including one in
  /// progress.
  final int count;

  /// Of [count], those that have ended.
  final int completedCount;
  final Duration window;

  /// Mean length of the completed contractions; null with none.
  final Duration? averageDuration;

  /// Mean start-to-start time between consecutive contractions in the window;
  /// null with fewer than two starts.
  final Duration? averageInterval;

  /// Start-to-start time between the two most recent starts in the window.
  final Duration? lastInterval;

  static const Duration defaultWindow = Duration(minutes: 60);

  /// Stats for [contractions] (any order) as of [now].
  factory ContractionStats.over(
    List<Contraction> contractions, {
    required DateTime now,
    Duration window = defaultWindow,
  }) {
    final since = now.subtract(window);
    final recent = contractions
        .where((c) => !c.start.isBefore(since) && !c.start.isAfter(now))
        .toList()
      ..sort((a, b) => a.start.compareTo(b.start));
    final completed = recent.where((c) => !c.inProgress).toList();
    Duration? averageDuration;
    if (completed.isNotEmpty) {
      final total = completed.fold<int>(
        0,
        (sum, c) => sum + c.duration!.inMicroseconds,
      );
      averageDuration = Duration(microseconds: total ~/ completed.length);
    }
    Duration? averageInterval;
    Duration? lastInterval;
    if (recent.length >= 2) {
      final span = recent.last.start.difference(recent.first.start);
      averageInterval =
          Duration(microseconds: span.inMicroseconds ~/ (recent.length - 1));
      lastInterval = recent.last.start.difference(recent[recent.length - 2].start);
    }
    return ContractionStats(
      window: window,
      count: recent.length,
      completedCount: completed.length,
      averageDuration: averageDuration,
      averageInterval: averageInterval,
      lastInterval: lastInterval,
    );
  }
}

/// "1 min 05 s" / "45 s" for a duration.
String formatContractionDuration(Duration value) {
  final totalSeconds = value.inSeconds < 0 ? 0 : value.inSeconds;
  final minutes = totalSeconds ~/ 60;
  final seconds = totalSeconds % 60;
  if (minutes == 0) return '$seconds s';
  return '$minutes min ${seconds.toString().padLeft(2, '0')} s';
}

/// Copy that defers to the care team. Never a rule about when to go in.
abstract final class ContractionCopy {
  static const String intro =
      'Time your contractions to keep a record you can share with your '
      'midwife or maternity team.';

  static const String careTeam =
      'Follow the advice your midwife or maternity team gave you about when '
      'to call or go in. If you are worried about anything, contact them '
      'straight away; you do not need to wait for a pattern.';

  static const String disclaimer =
      'These timings are a record, not medical advice, and cannot tell you '
      'whether labour has started.';
}
