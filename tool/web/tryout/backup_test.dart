// Backups between phones and the web. Runs the code phones run (isolates and
// dart:io), on the Dart virtual machine.
//   MAKE=file   writes a protected backup for the browser to restore
//   OPEN=file   opens the one the browser made
import 'dart:convert';
import 'dart:io';

import 'package:cyclecare/core/storage/storage_registry.dart';
import 'package:cyclecare/features/settings/application/full_backup.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:flutter_test/flutter_test.dart';

const _make = String.fromEnvironment('MAKE');
const _open = String.fromEnvironment('OPEN');

void main() {
  test('makes one for the browser', () async {
    final day = DateTime.now().subtract(const Duration(days: 40));
    final bytes = await BackupFile.encode(
      FullBackup(
        exportedAt: DateTime.now(),
        covers: {for (final entry in backupKeys) entry.key},
        stores: {
          periodsKey: (
            type: 'String',
            value: jsonEncode([
              CycleEvent(
                id: 'phone-1',
                startDate: DateTime(day.year, day.month, day.day),
                flow: FlowIntensity.medium,
              ).toJson(),
            ]),
          ),
          dailyLogsKey: (
            type: 'String',
            value: jsonEncode([
              DailyLog(
                date: DateTime(day.year, day.month, day.day),
                notes: 'Written on Android',
              ).toJson(),
            ]),
          ),
        },
      ),
      passphrase: 'made on android',
    );
    File(_make)
      ..createSync(recursive: true)
      ..writeAsBytesSync(bytes);
  }, skip: _make.isEmpty);

  test('opens the one the browser made', () async {
    final bytes = File(_open).readAsBytesSync();
    expect(await BackupFile.open(bytes), isA<BackupLocked>());
    final opening = await BackupFile.open(
      bytes,
      passphrase: 'seven small boats',
    );
    final backup = (opening as BackupOpened).backup;
    expect(decodePeriods(backup[periodsKey]).rows, hasLength(7));
    expect(
      decodeLogs(backup[dailyLogsKey]).rows.map((l) => l.notes),
      contains('Zanzibar trip'),
    );
  }, skip: _open.isEmpty);
}
