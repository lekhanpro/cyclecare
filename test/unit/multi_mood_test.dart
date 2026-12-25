import 'dart:convert';

import 'package:cyclecare/core/services/ai_service.dart';
import 'package:cyclecare/features/partner/application/partner_sharing_controller.dart';
import 'package:cyclecare/features/partner/domain/partner_snapshot_builder.dart';
import 'package:cyclecare/features/settings/application/backup_service.dart';
import 'package:cyclecare/features/settings/application/full_backup.dart';
import 'package:cyclecare/features/settings/application/full_backup_service.dart';
import 'package:cyclecare/features/tracking/data/cycle_repository.dart';
import 'package:cyclecare/features/tracking/domain/cycle_analytics.dart';
import 'package:cyclecare/features/tracking/domain/cycle_health_report.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/daily_log_validator.dart';
import 'package:cyclecare/features/tracking/domain/insights_extras.dart';
import 'package:cyclecare/features/tracking/domain/logging_catalog.dart';
import 'package:cyclecare/features/tracking/domain/month_summary.dart';
import 'package:cyclecare/features/tracking/domain/record_summaries.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _day = DateTime(2026, 10, 3);

String _backupWith(List<Map<String, Object?>> logs) =>
    jsonEncode({'periods': <Object?>[], 'dailyLogs': logs});

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('DailyLog.moods', () {
    test('a legacy record with only mood reads as one mood', () {
      final log = DailyLog.fromJson({
        'date': '2025-03-01T00:00:00.000',
        'mood': 'Tense',
      });
      expect(log.moods, ['Tense']);
      expect(log.mood, 'Tense');
      expect(log.observationCount, 1);
    });

    test('a schema-2 record without moods reads as one mood', () {
      final log = DailyLog.fromJson({
        'schema': 2,
        'date': '2026-10-03T00:00:00.000',
        'mood': 'Calm',
      });
      expect(log.moods, ['Calm']);
    });

    test('no mood reads as not logged', () {
      final log = DailyLog(date: _day);
      expect(log.moods, isEmpty);
      expect(log.mood, isNull);
      expect(log.observationCount, 0);
      final json = log.toJson();
      expect(json['mood'], isNull);
      expect(json['moods'], isEmpty);
    });

    test('toJson writes every mood and the first as mood', () {
      final log = DailyLog(date: _day, moods: const ['Calm', 'Sensitive']);
      final json = log.toJson();
      expect(json['schema'], 2);
      expect(json['mood'], 'Calm');
      expect(json['moods'], ['Calm', 'Sensitive']);
    });

    test('round trips through JSON', () {
      final log = DailyLog(
        date: _day,
        moods: const ['Happy', 'Tension', 'Meh'],
      );
      final back = DailyLog.fromJson(
        jsonDecode(jsonEncode(log.toJson())) as Map<String, Object?>,
      );
      expect(back.moods, ['Happy', 'Tension', 'Meh']);
      expect(back.mood, 'Happy');
      expect(back.toJson(), log.toJson());
    });

    test('an older app reading only mood still sees the primary mood', () {
      final json = DailyLog(
        date: _day,
        moods: const ['Anxious', 'Tired'],
      ).toJson();
      // What an app version that predates moods would read.
      expect(json['mood'], 'Anxious');
    });

    test('mood and moods that disagree are both kept, mood first', () {
      final log = DailyLog.fromJson({
        'schema': 2,
        'date': '2026-10-03T00:00:00.000',
        'mood': 'Sad',
        'moods': ['Calm', 'Sad', 'Tired'],
      });
      expect(log.moods, ['Sad', 'Calm', 'Tired']);
      expect(log.mood, 'Sad');
    });

    test('alias and custom labels are kept as stored', () {
      final log = DailyLog(date: _day, moods: const ['Tense', 'Anxiety']);
      expect(log.moods, ['Tense', 'Anxiety']);
      expect(DailyLog.fromJson(log.toJson()).moods, ['Tense', 'Anxiety']);
      expect(DailyLogValidator.validate(log), isEmpty);
    });

    test('blank entries are not observations', () {
      final log = DailyLog(date: _day, moods: const ['  ', 'Calm', '']);
      expect(log.moods, ['Calm']);
      expect(log.observationCount, 1);
    });

    test('a wrong type in moods is a format error', () {
      expect(
        () => DailyLog.fromJson({
          'schema': 2,
          'date': '2026-10-03T00:00:00.000',
          'moods': 'Calm',
        }),
        throwsFormatException,
      );
    });

    test('observationCount counts each mood once', () {
      final log = DailyLog(
        date: _day,
        moods: const ['Calm', 'Sensitive', 'Tired'],
        flow: FlowIntensity.light,
      );
      expect(log.observationCount, 4);
    });
  });

  group('copyWith', () {
    final log = DailyLog(date: _day, moods: const ['Calm', 'Sensitive']);

    test('keeps moods when not passed', () {
      expect(log.copyWith(painLevel: 3).moods, ['Calm', 'Sensitive']);
    });

    test('moods replaces the selection', () {
      expect(log.copyWith(moods: const ['Happy']).moods, ['Happy']);
    });

    test('an empty list clears every mood', () {
      final cleared = log.copyWith(moods: const []);
      expect(cleared.moods, isEmpty);
      expect(cleared.mood, isNull);
      expect(cleared.toJson()['mood'], isNull);
    });

    test('mood: null clears every mood', () {
      expect(log.copyWith(mood: null).moods, isEmpty);
    });

    test('mood replaces the selection with one mood', () {
      expect(log.copyWith(mood: 'Focused').moods, ['Focused']);
    });

    test('moods wins over mood when both are passed', () {
      expect(
        log.copyWith(mood: 'Focused', moods: const ['Happy', 'Calm']).moods,
        ['Happy', 'Calm'],
      );
    });
  });

  group('validator', () {
    test('accepts up to eight moods', () {
      final log = DailyLog(
        date: _day,
        moods: const [
          'Happy',
          'Calm',
          'Energetic',
          'Sensitive',
          'Sad',
          'Anxious',
          'Irritable',
          'Emotional',
        ],
      );
      expect(DailyLogValidator.maxMoods, 8);
      expect(DailyLogValidator.validate(log), isEmpty);
    });

    test('rejects a ninth mood on the mood field', () {
      final log = DailyLog(
        date: _day,
        moods: const [
          'Happy',
          'Calm',
          'Energetic',
          'Sensitive',
          'Sad',
          'Anxious',
          'Irritable',
          'Emotional',
          'Focused',
        ],
      );
      final issues = DailyLogValidator.validate(log);
      expect(issues.map((i) => i.field), ['mood']);
      expect(DailyLogValidator.isValid(log), isFalse);
    });

    test('rejects a repeated mood', () {
      final log = DailyLog(date: _day, moods: const ['Calm', 'Happy', 'Calm']);
      expect(
        DailyLogValidator.validate(log).map((i) => i.message),
        contains('contains duplicates'),
      );
    });
  });

  group('catalogue binding', () {
    final field = LoggingCatalog.field('mood')!;

    test('mood is multi-select', () {
      expect(field.kind, LogFieldKind.multi);
      expect(field.jsonKey, 'mood');
    });

    test('reads and writes the whole selection', () {
      final log = field.binding.write(DailyLog(date: _day), [
        'Calm',
        'Sensitive',
      ]);
      expect(log.moods, ['Calm', 'Sensitive']);
      expect(field.binding.read(log), ['Calm', 'Sensitive']);
      expect(field.binding.isLogged(log), isTrue);
    });

    test('a single label is accepted as a one-item selection', () {
      final log = field.binding.write(DailyLog(date: _day), 'Calm');
      expect(log.moods, ['Calm']);
    });

    test('clear and an empty list leave the field not logged', () {
      final log = DailyLog(date: _day, moods: const ['Calm', 'Sad']);
      expect(field.binding.read(field.binding.clear(log)), isNull);
      expect(
        field.binding.read(field.binding.write(log, const <String>[])),
        isNull,
      );
    });
  });

  group('backup', () {
    const service = BackupService();

    test('an export restores every mood', () async {
      final prefs = await SharedPreferences.getInstance();
      final repository = CycleRepository(prefs);
      final original = DailyLog(
        date: DateTime(2026, 9, 2),
        moods: const ['Calm', 'Tension', 'Tired'],
      );
      await repository.saveLogs([original]);
      await repository.savePeriods([
        CycleEvent(id: 'p', startDate: DateTime(2026, 8, 30)),
      ]);

      final check = service.inspect(await repository.exportJson());
      expect(check, isA<BackupReady>());
      final preview = (check as BackupReady).preview;
      expect(preview.logs.single.moods, ['Calm', 'Tension', 'Tired']);

      await repository.deleteAll();
      await const FullBackupService().restore(
        FullBackup.fromLegacy(preview),
        RestoreMode.replace,
      );
      final restored = repository.loadLogs().single;
      expect(restored.moods, ['Calm', 'Tension', 'Tired']);
      expect(restored.mood, 'Calm');
    });

    test('a legacy single-mood backup restores as one mood', () {
      final check = service.inspect(
        _backupWith([
          {'date': '2025-03-01T00:00:00.000', 'mood': 'Tense'},
        ]),
      );
      expect(check, isA<BackupReady>());
      expect((check as BackupReady).preview.logs.single.moods, ['Tense']);
    });

    test('nine moods are rejected and nothing is restored', () {
      final check = service.inspect(
        _backupWith([
          {
            'schema': 2,
            'date': '2026-10-03T00:00:00.000',
            'moods': [
              'Happy',
              'Calm',
              'Energetic',
              'Sensitive',
              'Sad',
              'Anxious',
              'Irritable',
              'Emotional',
              'Focused',
            ],
          },
        ]),
      );
      expect(check, isA<BackupRejected>());
    });

    test('a repeated mood is rejected', () {
      final check = service.inspect(
        _backupWith([
          {
            'schema': 2,
            'date': '2026-10-03T00:00:00.000',
            'moods': ['Calm', 'Calm'],
          },
        ]),
      );
      expect(check, isA<BackupRejected>());
    });
  });

  group('consumers count every mood', () {
    final logs = [
      DailyLog(date: DateTime(2025, 10, 1), moods: const ['Calm', 'Tired']),
      DailyLog(date: DateTime(2025, 10, 2), moods: const ['Tired']),
      DailyLog(date: DateTime(2025, 10, 3), mood: 'Happy'),
      DailyLog(date: DateTime(2025, 10, 4), painLevel: 2),
    ];

    test('moodDayCounts and daysWithMood', () {
      expect(moodDayCounts(logs), [
        (mood: 'Tired', count: 2),
        (mood: 'Calm', count: 1),
        (mood: 'Happy', count: 1),
      ]);
      expect(daysWithMood(logs), 3);
    });

    test('insights moodCounts and moodLoggedDays', () {
      final a = CycleAnalytics(
        periods: const [],
        logs: logs,
        preferences: const CyclePreferences(),
      );
      expect(moodCounts(a).first, (mood: 'Tired', count: 2));
      expect(moodCounts(a).map((m) => m.mood), containsAll(['Calm', 'Happy']));
      expect(moodLoggedDays(a), 3);
    });

    test('moodByPhase adds one to each mood of a day', () {
      // Two completed cycles so the logs fall inside a known phase.
      final a = CycleAnalytics(
        periods: [
          CycleEvent(
            id: 'a',
            startDate: DateTime(2025, 9, 1),
            endDate: DateTime(2025, 9, 5),
          ),
          CycleEvent(
            id: 'b',
            startDate: DateTime(2025, 9, 29),
            endDate: DateTime(2025, 10, 3),
          ),
          CycleEvent(id: 'c', startDate: DateTime(2025, 10, 27)),
        ],
        logs: logs,
        preferences: const CyclePreferences(),
      );
      final menstrual = moodByPhase(a)[CyclePhase.menstrual]!;
      // 4 mood selections over 3 days: Tired 2, Calm 1, Happy 1.
      expect(menstrual['Tired'], closeTo(0.5, 1e-9));
      expect(menstrual['Calm'], closeTo(0.25, 1e-9));
      expect(menstrual['Happy'], closeTo(0.25, 1e-9));
    });

    test('month summary counts mood days and every mood', () {
      final byDay = {for (final log in logs) log.date: log};
      final summary = MonthSummary.of(
        DateTime(2025, 10),
        statusFor: (_) => DayStatus.normal,
        hasLogFor: byDay.containsKey,
        logFor: (day) => byDay[day],
      );
      expect(summary.moodDays, 3);
      expect(summary.topMoods.first, (mood: 'Tired', count: 2));
    });

    test('health report lists moods only when included', () {
      final options = HealthReportOptions(
        start: DateTime(2025, 10, 1),
        end: DateTime(2025, 10, 4),
      );
      final plain = buildCycleHealthReport(
        periods: const [],
        logs: logs,
        options: options,
        referenceDate: DateTime(2025, 10, 5),
      );
      expect(plain, isNot(contains('Tired')));
      expect(plain, isNot(contains('MOOD COUNTS')));

      final withMoods = buildCycleHealthReport(
        periods: const [],
        logs: logs,
        options: HealthReportOptions(
          start: options.start,
          end: options.end,
          includeMoods: true,
        ),
        referenceDate: DateTime(2025, 10, 5),
      );
      expect(withMoods, contains('  Moods: Calm, Tired'));
      expect(withMoods, contains('  Moods: not logged'));
      expect(withMoods, contains('MOOD COUNTS'));
      expect(withMoods, contains('Tired: 2 of 3 days with a mood entry'));
    });

    test('partner snapshot shares every mood only when switched on', () {
      final log = DailyLog(date: _day, moods: const ['Calm', 'Sensitive']);
      final now = DateTime(2026, 10, 3, 9);
      final on = buildPartnerSnapshot(
        prediction: null,
        todayLog: log,
        options: const PartnerSharingOptions(shareMood: true),
        ownerName: 'Ava',
        now: now,
      );
      expect(on.mood, 'Calm, Sensitive');

      final off = buildPartnerSnapshot(
        prediction: null,
        todayLog: log,
        options: const PartnerSharingOptions(),
        ownerName: 'Ava',
        now: now,
      );
      expect(off.mood, isNull);

      final none = buildPartnerSnapshot(
        prediction: null,
        todayLog: DailyLog(date: _day),
        options: const PartnerSharingOptions(shareMood: true),
        ownerName: 'Ava',
        now: now,
      );
      expect(none.mood, isNull);
    });

    test('AI context lists every mood', () {
      final context = const AIContextBuilder().buildUserContext(
        periods: const [],
        recentLogs: [
          DailyLog(date: _day, moods: const ['Calm', 'Sensitive']),
        ],
        prediction: null,
        includeIntimacy: false,
      );
      expect(
        context.map((m) => m.values.join(' ')).join('\n'),
        contains('mood: Calm, Sensitive'),
      );
    });
  });
}
