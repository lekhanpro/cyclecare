import 'dart:convert';

import 'package:cyclecare/core/services/notification_actions.dart';
import 'package:cyclecare/core/services/notification_service.dart';
import 'package:cyclecare/core/storage/storage_registry.dart';
import 'package:cyclecare/features/health/application/medicine_controller.dart';
import 'package:cyclecare/features/health/presentation/medicines_screen.dart';
import 'package:cyclecare/features/reminders/application/reminders_controller.dart';
import 'package:cyclecare/features/reminders/domain/reminder_planner.dart';
import 'package:cyclecare/features/settings/application/csv_export.dart';
import 'package:cyclecare/features/settings/application/full_backup.dart';
import 'package:cyclecare/features/settings/application/full_backup_service.dart';
import 'package:cyclecare/features/tracking/domain/cycle_health_report.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/cycle_report.dart';
import 'package:cyclecare/features/tracking/presentation/home_care.dart';
import 'package:cyclecare/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../unit/reminder_scheduling_test.dart' show FakeNotificationGateway;
import '../pregnancy/fakes.dart';

const iron = Medicine(id: 'iron', name: 'Iron', dose: '14 mg');
const vitamin = Medicine(id: 'd', name: 'Vitamin D', days: {1, 3, 5});
const rescue = Medicine(id: 'r', name: 'Ibuprofen', days: {});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // A Saturday.
  final today = DateTime(2026, 12, 26);

  group('record', () {
    test('a medicine keeps the dose exactly as typed', () {
      const odd = Medicine(
        id: 'x',
        name: 'Levothyroxine',
        dose: '½ tablet (62,5 µg) ',
        days: {7, 2},
        reminderId: 'custom_1',
      );
      final back = Medicine.fromJson(
        jsonDecode(jsonEncode(odd.toJson())) as Map<String, Object?>,
      )!;
      expect(back.dose, '½ tablet (62,5 µg) ');
      expect(back.days, {2, 7});
      expect(back.reminderId, 'custom_1');
      expect(back.daysLabel, 'Tue, Sun');
      expect(iron.daysLabel, 'Every day');
      expect(rescue.daysLabel, 'When needed');
      expect(Medicine.fromJson(const {'id': 'a'}), isNull);
    });

    test('days hold names of their time, and bad rows are skipped', () {
      final days = const MedicineDays()
          .mark(iron, today, taken: true)
          .mark(vitamin, today, taken: true)
          .mark(iron, today, taken: true);
      expect(days.all.map((d) => d.label), ['Vitamin D', 'Iron, 14 mg']);
      expect(days.isTaken('iron', today), isTrue);
      final back = MedicineDays.fromJson({
        ...jsonDecode(jsonEncode(days.toJson())) as Map,
        'nonsense': 1,
        '2026-12-25': [
          {'id': 3},
          {'id': 'old', 'name': 'Old name'},
        ],
      });
      expect(back.all.map((d) => d.name), ['Old name', 'Vitamin D', 'Iron']);
      final cleared = back.mark(iron, today, taken: false);
      expect(cleared.isTaken('iron', today), isFalse);
      expect(cleared.isTaken('d', today), isTrue);
    });
  });

  group('with reminders', () {
    late NotificationService service;
    late FakeNotificationGateway gateway;

    ProviderContainer open([Map<String, Object> prefs = const {}]) {
      SharedPreferences.setMockInitialValues(prefs);
      gateway = FakeNotificationGateway();
      service = NotificationService(gateway: gateway);
      final container = ProviderContainer(
        overrides: [notificationServiceProvider.overrideWithValue(service)],
      );
      addTearDown(container.dispose);
      return container;
    }

    const reminder = Reminder(
      id: 'custom_1',
      type: ReminderType.medicationReminder,
      title: 'iron',
      body: 'It’s time.',
      hour: 9,
      minute: 0,
    );

    test(
      'Taken on the notification ticks the medicine it belongs to',
      () async {
        final container = open();
        await container.read(medicinesProvider.notifier).save(iron);
        await service.saveReminders([reminder]);
        await container.read(remindersControllerProvider.future);
        await container
            .read(remindersControllerProvider.notifier)
            .markDone(ReminderDone('custom_1', DateTime(2026, 11, 3, 9, 5)));
        final days = container.read(medicineDaysProvider).requireValue;
        // Matched by name, and recorded with the dose on the label.
        expect(days.all.single.medicineId, 'iron');
        expect(days.all.single.dose, '14 mg');
        expect(days.all.single.day, DateTime(2026, 11, 3));
        // The reminder's own history is still kept.
        expect(
          (await container.read(reminderHistoryProvider.future))['custom_1'],
          [DateTime(2026, 11, 3)],
        );
      },
    );

    test('a reminder without a medicine is one, and keeps its record when '
        'edited into one', () async {
      final container = open();
      await service.saveReminders([reminder.copyWith(title: 'Folic acid')]);
      await container.read(remindersControllerProvider.future);
      await container
          .read(remindersControllerProvider.notifier)
          .markDone(ReminderDone('custom_1', DateTime(2026, 11, 3, 9, 5)));
      final entry = container.read(medicineEntriesProvider).single;
      expect(entry.medicine.name, 'Folic acid');
      expect(entry.medicine.dose, isNull);
      await container
          .read(medicinesProvider.notifier)
          .save(entry.medicine.copyWith(dose: 'one tablet'));
      final after = container.read(medicineEntriesProvider).single;
      expect(after.reminder?.id, 'custom_1');
      expect(
        container
            .read(medicineDaysProvider)
            .requireValue
            .isTaken(after.medicine.id, DateTime(2026, 11, 3)),
        isTrue,
      );
    });

    test(
      'days ticked off before this record existed are brought over once',
      () async {
        final container = open({
          'cc.reminders.done.v1': jsonEncode({
            'custom_1': ['2026-10-02T00:00:00.000', '2026-10-01T00:00:00.000'],
            'water_default': ['2026-10-01T00:00:00.000'],
          }),
        });
        await service.saveReminders([reminder]);
        final days = await container.read(medicineDaysProvider.future);
        expect(days.all.map((d) => d.day), [
          DateTime(2026, 10, 1),
          DateTime(2026, 10, 2),
        ]);
        // A mark taken away afterwards does not come back.
        final medicine = medicineOfReminder(reminder);
        await container
            .read(medicineDaysProvider.notifier)
            .setTaken(medicine, DateTime(2026, 10, 1), false);
        container.invalidate(medicineDaysProvider);
        expect(
          (await container.read(medicineDaysProvider.future)).all.single.day,
          DateTime(2026, 10, 2),
        );
      },
    );

    test('chosen weekdays get one weekly notice each', () {
      final plan = planReminder(
        reminder.copyWith(weekdays: [1, 3, 6]),
        facts: const ReminderFacts(),
        now: DateTime(2026, 12, 26, 10), // Saturday, past nine.
      );
      expect(plan.notices.map((n) => n.when), [
        DateTime(2026, 12, 28, 9),
        DateTime(2026, 12, 30, 9),
        DateTime(2027, 1, 2, 9),
      ]);
      expect(
        plan.notices.every((n) => n.repeat == NoticeRepeat.weekly),
        isTrue,
      );
      // An older reminder has no weekdays and is unchanged.
      expect(Reminder.fromJson(reminder.toJson()).weekdays, isNull);
      expect(
        Reminder.fromJson(
          reminder.copyWith(weekdays: [2, 4]).toJson(),
        ).weekdays,
        [2, 4],
      );
    });
  });

  group('leaving the app', () {
    final logs = [
      // The single field older versions had stays part of the record.
      DailyLog(
        date: DateTime(2026, 12, 1),
        medicineTaken: true,
        medicineName: 'Iron',
        medicineDose: '14 mg',
      ),
    ];
    final doses = [
      MedicineDose.of(iron, DateTime(2026, 12, 1)),
      MedicineDose.of(iron, DateTime(2026, 12, 2)),
      MedicineDose.of(vitamin, DateTime(2026, 12, 2)),
      MedicineDose.of(vitamin, DateTime(2020)),
    ];

    test('the report counts each day once, and only when chosen', () {
      for (final chosen in [true, false]) {
        final options = HealthReportOptions(
          start: DateTime(2026, 11),
          end: today,
          includeMedication: chosen,
        );
        final report = buildCycleReport(
          periods: const [],
          logs: logs,
          medicineDoses: doses,
          options: options,
          today: today,
        ).allText;
        final text = buildCycleHealthReport(
          periods: const [],
          logs: logs,
          medicineDoses: doses,
          options: options,
          referenceDate: today,
        );
        if (chosen) {
          expect(report, contains('Iron\n14 mg\ntaken 2 days'));
          expect(report, contains('1 Dec 2026 to 2 Dec 2026'));
          expect(report, contains('Vitamin D\n\ntaken 1 day\n2 Dec 2026'));
          expect(text, contains('2026-12-02: Iron, 14 mg; Vitamin D'));
        } else {
          expect(report, isNot(contains('Iron')));
          expect(text, isNot(contains('Iron')));
        }
        expect(report, isNot(contains('2020')));
      }
    });

    test('the spreadsheet has a last column for them', () {
      final csv = buildCsv(
        logs,
        const [],
        CsvExportOptions(start: DateTime(2026)),
        medicineDoses: doses,
      ).trim().split('\r\n');
      expect(csv, hasLength(3));
      expect(csv[0], endsWith(',$csvMedicinesColumn'));
      expect(csv[1], startsWith('2026-12-01'));
      expect(csv[1], endsWith('"Iron, 14 mg"'));
      expect(csv[2], startsWith('2026-12-02'));
      expect(csv[2], endsWith('"Iron, 14 mg; Vitamin D"'));
      // Without any, the file is what it always was.
      expect(
        buildCsv(logs, const [], const CsvExportOptions()),
        isNot(contains(csvMedicinesColumn)),
      );
    });

    test('a backup carries both, and merging keeps what is here', () async {
      String days(MedicineDays d) => jsonEncode(d.toJson());
      final there = const MedicineDays()
          .mark(iron, DateTime(2026, 12, 1), taken: true)
          .mark(iron, DateTime(2026, 12, 2), taken: true);
      SharedPreferences.setMockInitialValues({
        MedicinesNotifier.storageKey: jsonEncode({
          'version': 1,
          'medicines': [iron.toJson(), vitamin.toJson()],
        }),
        MedicineDaysNotifier.storageKey: days(there),
      });
      const service = FullBackupService();
      final backup = await service.create();
      expect(
        BackupContents.of(backup).others.map((s) => '${s.label} ${s.count}'),
        containsAll(['Medicines 2', 'Days medicines were taken 2']),
      );

      final here = const MedicineDays().mark(
        vitamin,
        DateTime(2026, 12, 2),
        taken: true,
      );
      SharedPreferences.setMockInitialValues({
        MedicineDaysNotifier.storageKey: days(here),
      });
      await service.restore(backup, RestoreMode.merge);
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final merged = await container.read(medicineDaysProvider.future);
      expect(merged.isTaken('iron', DateTime(2026, 12, 1)), isTrue);
      expect(merged.isTaken('d', DateTime(2026, 12, 2)), isTrue);
      expect(await container.read(medicinesProvider.future), hasLength(2));
      expect(storageKeys[MedicinesNotifier.storageKey], isNotNull);
    });
  });

  group('on screen', () {
    ProviderContainer world() =>
        TestWorld(today.add(const Duration(hours: 10))).container([
          notificationServiceProvider.overrideWithValue(
            NotificationService(gateway: FakeNotificationGateway()),
          ),
        ]);

    Map<String, Object> stored(List<Medicine> medicines) => {
      MedicinesNotifier.storageKey: jsonEncode({
        'version': 1,
        'medicines': [for (final m in medicines) m.toJson()],
      }),
    };

    testWidgets('Today has one tick for each medicine due', (tester) async {
      seed(extra: stored([iron, vitamin, rescue]));
      final container = world();
      await pumpScreen(
        tester,
        container,
        const Scaffold(body: SingleChildScrollView(child: HomeCareCard())),
      );
      expect(find.text('Iron'), findsOneWidget);
      expect(find.text('14 mg'), findsOneWidget);
      expect(find.text('When needed'), findsOneWidget);
      // Monday, Wednesday and Friday only.
      expect(find.text('Vitamin D'), findsNothing);
      expect(find.text('Mark taken'), findsNWidgets(2));
      await tapOn(tester, find.text('Mark taken').first);
      bool taken() => container
          .read(medicineDaysProvider)
          .requireValue
          .isTaken('iron', today);
      expect(taken(), isTrue);
      expect(find.text('Taken'), findsOneWidget);
      await tapOn(tester, find.text('Undo'));
      expect(taken(), isFalse);
      expect(find.text('Taken'), findsNothing);
    });

    testWidgets('a medicine is added with its days and ticked for the week', (
      tester,
    ) async {
      seed();
      final container = world();
      await pumpScreen(tester, container, const MedicinesScreen());
      expect(find.text('What do you take?'), findsOneWidget);
      await tapOn(tester, find.text('Add a medicine'));
      await tester.enterText(
        find.byKey(const ValueKey('medicine-name')),
        ' Magnesium ',
      );
      await tester.enterText(
        find.byKey(const ValueKey('medicine-dose')),
        '1 sachet',
      );
      await tapOn(tester, find.text('Some days'));
      await tapOn(tester, find.text('Add medicine'));
      expect(find.text('Choose at least one day.'), findsOneWidget);
      await tapOn(tester, find.text('Tue'));
      await tapOn(tester, find.text('Sat'));
      await tapOn(tester, find.text('Add medicine'));
      final saved = container.read(medicinesProvider).requireValue.single;
      expect((saved.name, saved.dose), ('Magnesium', '1 sachet'));
      expect(saved.days, {2, 6});
      expect(saved.reminderId, isNull);
      expect(find.text('Tue, Sat'), findsOneWidget);

      await tapOn(
        tester,
        find.bySemanticsLabel(RegExp('Magnesium, Tue, Dec 22')),
      );
      expect(
        container
            .read(medicineDaysProvider)
            .requireValue
            .isTaken(saved.id, DateTime(2026, 12, 22)),
        isTrue,
      );

      // A reminder can be added later, on the same days.
      await tapOn(tester, find.text('Magnesium'));
      await tapOn(tester, find.text('Remind me'));
      await tapOn(tester, find.text('Save'));
      final reminder = container
          .read(remindersControllerProvider)
          .requireValue
          .singleWhere((r) => r.title == 'Magnesium');
      expect(reminder.enabled, isTrue);
      expect(reminder.weekdays, [2, 6]);
      expect(
        container.read(medicinesProvider).requireValue.single.reminderId,
        reminder.id,
      );
      expect(find.textContaining('reminder at 9:00'), findsOneWidget);

      // Removing it keeps what was recorded, and can be undone.
      await tapOn(tester, find.text('Magnesium'));
      await tapOn(tester, find.text('Remove medicine'));
      expect(container.read(medicineEntriesProvider), isEmpty);
      expect(
        container.read(medicineDaysProvider).requireValue.all,
        hasLength(1),
      );
      await tapOn(tester, find.text('Undo'));
      expect(container.read(medicineEntriesProvider), hasLength(1));
      expect(tester.takeException(), isNull);
    });

    testWidgets('no dose or interval is ever suggested', (tester) async {
      seed(extra: stored([iron]));
      await pumpScreen(tester, world(), const MedicinesScreen());
      await tapOn(tester, find.text('Add a medicine'));
      final words = [
        for (final t in tester.widgetList<Text>(find.byType(Text)))
          t.data ?? '',
      ].join(' ').toLowerCase();
      expect(
        words,
        isNot(contains(RegExp(r'every \d|hours|recommended|you should'))),
      );
      expect(words, contains('dose, as on the label'));
    });

    for (final dark in [false, true]) {
      testWidgets('the page and its sheet fit 320 px at 200%, dark: $dark', (
        tester,
      ) async {
        seed(extra: stored([iron, vitamin, rescue]));
        await pumpScreen(
          tester,
          world(),
          const MedicinesScreen(),
          scale: 2,
          dark: dark,
          size: const Size(320, 900),
        );
        await tapOn(tester, find.text('Vitamin D'));
        expect(find.byType(SwitchRow), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
