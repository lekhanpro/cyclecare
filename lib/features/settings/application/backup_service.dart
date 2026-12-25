import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../../tracking/domain/cycle_models.dart';
import '../../tracking/domain/daily_log_validator.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Version 1 backups
//
// Up to 2.4 a backup was JSON text with periods, daily logs and cycle
// settings. This reads it into real models without touching storage, so a
// subtly wrong file is refused here and not found out as a crash later. The
// full backup file is in full_backup.dart; writing happens in
// full_backup_service.dart.
// ─────────────────────────────────────────────────────────────────────────────

/// A backup that parsed cleanly, alongside the counts the confirmation copy
/// needs so the user can recognise their own data before replacing it.
@immutable
class BackupPreview {
  const BackupPreview({
    required this.periods,
    required this.logs,
    required this.preferences,
    required this.exportedAt,
    required this.formatVersion,
  });

  final List<CycleEvent> periods;
  final List<DailyLog> logs;

  /// Null only when a legacy export genuinely omitted its settings block.
  /// A present but malformed block is rejected during inspection.
  final CyclePreferences? preferences;

  /// Null when the export carried no timestamp, or an unparseable one.
  final DateTime? exportedAt;

  /// Null for accepted legacy exports that predate the versioned envelope.
  final int? formatVersion;

  bool get isCurrentFormat =>
      formatVersion == CycleBackupFormat.currentVersion;

  int get periodCount => periods.length;
  int get logCount => logs.length;
}

/// Result of inspecting pasted text. Either a backup ready to be confirmed, or
/// a reason the user can act on.
@immutable
sealed class BackupCheck {
  const BackupCheck();
}

final class BackupReady extends BackupCheck {
  const BackupReady(this.preview);

  final BackupPreview preview;
}

final class BackupRejected extends BackupCheck {
  const BackupRejected(this.reason);

  /// Written for the person holding the paste buffer, not for a log file.
  final String reason;
}

class BackupService {
  const BackupService();

  /// Parses [source] without touching storage.
  ///
  /// Never throws: every malformed input comes back as a [BackupRejected] with
  /// copy the UI can show verbatim.
  BackupCheck inspect(String source) {
    final trimmed = source.trim();
    if (trimmed.isEmpty) {
      return const BackupRejected('Paste your backup first.');
    }

    final decoded = _tryDecode(trimmed);
    if (decoded == null) {
      return const BackupRejected(
        'That is not valid JSON. Paste the whole export, including the outer '
        'curly braces.',
      );
    }
    if (decoded is! Map<String, Object?>) {
      return const BackupRejected(
        'A CycleCare backup is a single JSON object. This looks like something '
        'else.',
      );
    }

    final hasFormat = decoded.containsKey('format');
    final hasVersion = decoded.containsKey('version');
    int? formatVersion;
    if (hasFormat || hasVersion) {
      final format = decoded['format'];
      final version = decoded['version'];
      if (format != CycleBackupFormat.identifier || version is! int) {
        return const BackupRejected(
          'This is not a supported CycleCare backup. Export a new copy and '
          'paste the whole JSON object.',
        );
      }
      if (version > CycleBackupFormat.currentVersion) {
        return const BackupRejected(
          'This backup was made by a newer version of CycleCare. Update the '
          'app before restoring it.',
        );
      }
      if (version != CycleBackupFormat.currentVersion) {
        return const BackupRejected(
          'This CycleCare backup version is not supported by this app.',
        );
      }
      formatVersion = version;
    }

    final rawPeriods = decoded['periods'];
    final rawLogs = decoded['dailyLogs'];
    if (rawPeriods is! List || rawLogs is! List) {
      return const BackupRejected(
        'No "periods" and "dailyLogs" lists in here, so this is not a '
        'CycleCare export.',
      );
    }

    final periods = <CycleEvent>[];
    for (final entry in rawPeriods) {
      if (entry is! Map<String, Object?>) {
        return const BackupRejected('One of the period entries is unreadable.');
      }
      final period = _tryParse(() => CycleEvent.fromJson(entry));
      if (period == null) {
        return const BackupRejected(
          'One of the period entries is missing fields CycleCare needs.',
        );
      }
      periods.add(period);
    }

    final logs = <DailyLog>[];
    for (final entry in rawLogs) {
      if (entry is! Map<String, Object?>) {
        return const BackupRejected('One of the daily logs is unreadable.');
      }
      final schema = entry['schema'];
      if (schema is int && schema > DailyLog.schemaVersion) {
        return const BackupRejected(
          'A daily log in this backup was made by a newer version of '
          'CycleCare. Update the app before restoring it.',
        );
      }
      // Old exports carry no schema version; fromJson migrates them, so the
      // defaults the old log screen saved are not restored as observations.
      final log = _tryParse(() => DailyLog.fromJson(entry));
      if (log == null) {
        return const BackupRejected(
          'One of the daily logs is missing fields CycleCare needs.',
        );
      }
      final issues = DailyLogValidator.validate(log);
      if (issues.isNotEmpty) {
        final day = log.date.toIso8601String().split('T').first;
        return BackupRejected(
          'The daily log for $day has a value CycleCare cannot accept '
          '(${issues.first}). Nothing was restored.',
        );
      }
      logs.add(log);
    }

    // Only the versioned format can prove that an empty export came from
    // CycleCare. The same two empty lists in legacy JSON are too ambiguous to
    // use for a destructive replacement.
    if (periods.isEmpty && logs.isEmpty && formatVersion == null) {
      return const BackupRejected(
        'This backup has no periods or logs in it — restoring it would only '
        'clear your data.',
      );
    }

    CyclePreferences? preferences;
    if (decoded.containsKey('preferences')) {
      final rawPreferences = decoded['preferences'];
      if (rawPreferences is! Map<String, Object?>) {
        return const BackupRejected(
          'The cycle settings in this backup are unreadable. Nothing was '
          'restored.',
        );
      }
      preferences =
          _tryParse(() => CyclePreferences.fromJson(rawPreferences));
      if (preferences == null) {
        return const BackupRejected(
          'The cycle settings in this backup are unreadable. Nothing was '
          'restored.',
        );
      }
    }

    final rawExportedAt = decoded['exportedAt'];
    return BackupReady(
      BackupPreview(
        periods: periods,
        logs: logs,
        preferences: preferences,
        exportedAt:
            rawExportedAt is String ? DateTime.tryParse(rawExportedAt) : null,
        formatVersion: formatVersion,
      ),
    );
  }

  Object? _tryDecode(String source) {
    try {
      return jsonDecode(source);
    } catch (_) {
      // Malformed JSON is the expected case here, not an exceptional one.
      return null;
    }
  }

  T? _tryParse<T>(T Function() parse) {
    try {
      return parse();
    } catch (_) {
      return null;
    }
  }
}
