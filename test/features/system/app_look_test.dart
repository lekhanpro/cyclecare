import 'dart:async';
import 'dart:io';

import 'package:cyclecare/core/services/notification_actions.dart';
import 'package:cyclecare/core/services/notification_service.dart';
import 'package:cyclecare/core/theme/app_theme.dart';
import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/birth_control/application/method_schedule_controller.dart';
import 'package:cyclecare/features/birth_control/domain/birth_control_method.dart';
import 'package:cyclecare/features/birth_control/domain/method_schedule.dart';
import 'package:cyclecare/features/partner/application/partner_reminder.dart';
import 'package:cyclecare/features/pregnancy/application/appointments_controller.dart';
import 'package:cyclecare/features/reminders/application/reminders_controller.dart';
import 'package:cyclecare/features/settings/application/csv_export.dart';
import 'package:cyclecare/features/settings/application/full_backup.dart';
import 'package:cyclecare/features/splash/splash_screen.dart';
import 'package:cyclecare/features/system/domain/app_look.dart';
import 'package:cyclecare/features/system/domain/look_switch.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
// Comes with the PDF package, and only the tests read XML.
// ignore: depend_on_referenced_packages
import 'package:xml/xml.dart';

import '../../unit/reminder_scheduling_test.dart'
    show FakeNotificationGateway, daily;

/// A phone's home screen. [refuses] are looks it will not show, and after
/// [diesAfter] steps the app is gone.
class _Home implements LookPort {
  _Home(this.shown, {this.chosen, this.refuses = const {}, this.diesAfter});

  Set<AppLook> shown;
  AppLook? chosen;
  final Set<AppLook> refuses;
  int? diesAfter;
  int fewest = 99;

  @override
  Future<LooksShown?> looks() async => (shown: {...shown}, chosen: chosen);

  @override
  Future<bool> setLook(AppLook look, {required bool on}) async {
    if (diesAfter case final left?) {
      if (left == 0) throw StateError('The app was closed');
      diesAfter = left - 1;
    }
    if (refuses.contains(look)) return false;
    if (on) {
      chosen = look;
      shown = {...shown, look};
    } else {
      shown = {...shown}..remove(look);
    }
    if (shown.length < fewest) fewest = shown.length;
    return true;
  }
}

void main() {
  group('Changing the icon', () {
    test('shows the new one before it hides the old one', () {
      expect(planLookSwitch({AppLook.classic}, AppLook.notes), const [
        LookStep.show(AppLook.notes),
        LookStep.hide(AppLook.classic),
      ]);
    });

    test('never leaves fewer than one icon, from any look to any other', () async {
      for (final from in AppLook.values) {
        for (final to in AppLook.values) {
          final home = _Home({from}, chosen: from);
          expect(await LookSwitcher(home).change(to), to);
          expect(home.shown, {to});
          expect(home.fewest, greaterThanOrEqualTo(1));
        }
      }
    });

    test('keeps the old icon when the new one does not appear', () async {
      final home = _Home({AppLook.classic}, refuses: {AppLook.moon});
      expect(await LookSwitcher(home).change(AppLook.moon), AppLook.classic);
      expect(home.shown, {AppLook.classic});
    });

    test('an old icon that will not go is only a second one', () async {
      final home = _Home({AppLook.classic}, refuses: {AppLook.classic});
      expect(await LookSwitcher(home).change(AppLook.moon), AppLook.moon);
      expect(home.shown, {AppLook.classic, AppLook.moon});
    });

    test('is finished at the next start when it was cut short', () async {
      for (final (from, to) in [
        (AppLook.classic, AppLook.weather),
        (AppLook.weather, AppLook.classic),
      ]) {
        final home = _Home({from}, chosen: from, diesAfter: 1);
        await expectLater(LookSwitcher(home).change(to), throwsStateError);
        expect(home.shown, {from, to});
        home.diesAfter = null;
        expect(await LookSwitcher(home).settle(), to);
        expect(home.shown, {to});
      }
    });

    test('a phone without any icon gets the classic one back', () async {
      final home = _Home({});
      expect(await LookSwitcher(home).settle(), AppLook.classic);
      expect(home.shown, {AppLook.classic});
    });

    test('nothing changes at an ordinary start', () async {
      final home = _Home({AppLook.plumDrop}, diesAfter: 0);
      expect(await LookSwitcher(home).settle(), AppLook.plumDrop);
    });
  });

  group('Android', () {
    const main = 'android/app/src/main';
    const android = 'http://schemas.android.com/apk/res/android';
    String? attribute(XmlElement e, String name) =>
        e.getAttribute(name, namespace: android);
    final manifest = XmlDocument.parse(
      File('$main/AndroidManifest.xml').readAsStringSync(),
    );
    // Those with an icon in the launcher. Health Connect's page is an alias too.
    final aliases = [
      for (final alias in manifest.findAllElements('activity-alias'))
        if (alias
            .findAllElements('category')
            .any(
              (c) =>
                  c.getAttribute('android:name') ==
                  'android.intent.category.LAUNCHER',
            ))
          alias,
    ];

    test('has one alias for each look, and one of them is on', () {
      final kotlin = File(
        '$main/kotlin/com/lekhanpro/cyclecare/system/LauncherLooks.kt',
      ).readAsStringSync();
      final looks = {
        for (final match in RegExp(
          r'^    \w+\("(\w+)", "(\w+)", R\.string\.\w+, R\.mipmap\.(\w+)(, discreet = true)?\)',
          multiLine: true,
        ).allMatches(kotlin))
          match[1]!: (match[2]!, match[3]!, match[4] != null),
      };
      expect(looks.keys, [for (final look in AppLook.values) look.id]);
      for (final look in AppLook.values) {
        final (alias, icon, discreet) = looks[look.id]!;
        expect(discreet, look.discreet, reason: look.id);
        final element = aliases.singleWhere(
          (e) => attribute(e, 'name') == '.$alias',
        );
        expect(attribute(element, 'icon'), '@mipmap/$icon');
        expect(attribute(element, 'enabled'), '${look == AppLook.classic}');
        expect(File(look.picture).existsSync(), isTrue);
        expect(
          File(
            '$main/res/drawable/${look.statusIcon.split('/').last}.xml',
          ).existsSync(),
          isTrue,
        );
        expect(
          File('$main/res/mipmap-anydpi-v26/$icon.xml').readAsStringSync(),
          contains('<monochrome'),
        );
      }
      expect(aliases, hasLength(AppLook.values.length));
    });

    // A launcher remembers an icon by these. One that is gone after an update
    // takes the icon with it.
    test('keeps every alias a phone may already use', () {
      expect(
        {for (final alias in aliases) attribute(alias, 'name')},
        containsAll([
          '.MainActivity',
          '.LookRoseGlass',
          '.LookNightGarden',
          '.LookPlumDrop',
          '.LookPaperFlower',
          '.LookCalendar',
          '.LookNotes',
          '.LookWeather',
          '.LookMoon',
        ]),
      );
    });

    test('Flutter finds its settings under every name', () {
      final activity = manifest
          .findAllElements('activity')
          .singleWhere((e) => attribute(e, 'name') == '.AppActivity');
      expect(activity.findAllElements('intent-filter'), isEmpty);
      for (final element in [activity, ...aliases]) {
        final data = {
          for (final meta in element.findElements('meta-data'))
            attribute(meta, 'name'): attribute(meta, 'value'),
        };
        expect(data['flutter_deeplinking_enabled'], 'false');
        expect(data, contains('io.flutter.embedding.android.NormalTheme'));
      }
    });

    test('no build has an icon outside the aliases', () {
      const tools = 'http://schemas.android.com/tools';
      for (final activity in manifest.findAllElements('activity')) {
        if (!activity.toXmlString().contains(
          'android.intent.category.LAUNCHER',
        )) {
          continue;
        }
        expect(activity.getAttribute('node', namespace: tools), 'remove');
      }
    });

    test('fixed shortcuts, with their plain words, only under our own name', () {
      for (final alias in aliases) {
        final ours = !attribute(alias, 'label')!.startsWith('@string/look_');
        expect(
          alias
              .findElements('meta-data')
              .any((m) => attribute(m, 'name') == 'android.app.shortcuts'),
          ours,
          reason: attribute(alias, 'name'),
        );
      }
    });
  });

  test('notifications follow the name and the picture', () {
    addTearDown(() => CurrentLook.value = AppLook.classic);
    expect(discreetTitle, 'CycleCare');
    expect(notificationIcon, '@drawable/ic_stat_cyclecare');
    CurrentLook.value = AppLook.nightGarden;
    expect(discreetTitle, 'CycleCare');
    expect(notificationIcon, '@drawable/ic_stat_cyclecare');
    CurrentLook.value = AppLook.notes;
    expect(discreetTitle, 'Notes');
    expect(notificationIcon, '@drawable/ic_stat_notes');
  });

  test('under another name a reminder says nothing, whatever was chosen', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    addTearDown(() => CurrentLook.value = AppLook.classic);
    SharedPreferences.setMockInitialValues({});
    final gateway = FakeNotificationGateway();
    final service = NotificationService(
      gateway: gateway,
      clock: () => DateTime(2026, 11, 2, 10),
    );
    await service.saveSettings(
      const ReminderSettings(privacy: ReminderPrivacy.full),
    );
    await service.saveReminders([daily]);
    final open = gateway.scheduled.single.body;
    expect(open, isNot(discreetBody));

    CurrentLook.value = AppLook.weather;
    gateway.scheduled.clear();
    await service.reschedule([daily]);
    expect(gateway.scheduled.single.title, 'Weather');
    expect(gateway.scheduled.single.body, discreetBody);
    expect(gateway.scheduled.single.privacy, isNot(ReminderPrivacy.full));
  });

  test('dated notices go by the new name, also those set before', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    addTearDown(() => CurrentLook.value = AppLook.classic);
    SharedPreferences.setMockInitialValues({});
    final gateway = FakeNotificationGateway();
    final service = NotificationService(gateway: gateway);
    final when = DateTime.now().add(const Duration(days: 3));

    // Everything that sets a dated notice, through its own code.
    Future<void> book() async {
      final container = ProviderContainer(
        overrides: [notificationServiceProvider.overrideWithValue(service)],
      );
      addTearDown(container.dispose);
      await container
          .read(appointmentsProvider.notifier)
          .add(
            Appointment(
              id: 'visit',
              title: 'Scan',
              dateTime: when,
              reminderMinutes: 60,
            ),
          );
      final today = calendarDay(DateTime.now());
      await container
          .read(methodSchedulesProvider.notifier)
          .save(
            MethodSchedule(
              method: BirthControlMethod.injection,
              start: today,
              interval: const MethodInterval.weeks(13),
              remind: true,
            ),
          );
      await PartnerReminders(notifications: service).apply([when]);
    }

    await book();
    expect(gateway.scheduled.length, greaterThanOrEqualTo(3));
    expect(
      gateway.scheduled.map((r) => r.body),
      contains('Open CycleCare for the time and your questions.'),
    );

    void expectHidden(String name) {
      expect(gateway.scheduled.length, greaterThanOrEqualTo(3));
      for (final request in gateway.scheduled) {
        expect((request.title, request.body), (name, discreetBody));
        expect(
          '${request.channelName} ${request.channelDescription}',
          isNot(contains('CycleCare')),
        );
      }
    }

    // The look changes; [LookController.choose] sets everything again.
    CurrentLook.value = AppLook.calendar;
    gateway.scheduled.clear();
    await service.reschedule([]);
    expectHidden('Calendar');

    gateway.scheduled.clear();
    await book();
    expectHidden('Calendar');

    // And back: the words were kept.
    CurrentLook.value = AppLook.classic;
    gateway.scheduled.clear();
    await service.reschedule([]);
    expect(
      gateway.scheduled.map((r) => r.body),
      contains('Open CycleCare for the time and your questions.'),
    );
  });

  test('saved files go by the name on the icon', () {
    addTearDown(() => CurrentLook.value = AppLook.classic);
    final day = DateTime(2026, 12, 6);
    expect(BackupFile.nameFor(day), 'cyclecare-2026-12-06.cyclecare');
    for (final look in AppLook.hidden) {
      CurrentLook.value = look;
      for (final name in [BackupFile.nameFor(day), csvFileName(day)]) {
        expect(name, startsWith('${look.id}-'));
        expect(name, isNot(contains('cyclecare')));
      }
    }
  });

  testWidgets('the opening screen goes by the name on the icon', (tester) async {
    addTearDown(() => CurrentLook.value = AppLook.classic);
    CurrentLook.value = AppLook.weather;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          cycleTrackerControllerProvider.overrideWith(_NeverReady.new),
        ],
        child: MaterialApp(theme: AppTheme.light(const Color(0xFF793F58)), home: const SplashScreen()),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Weather'), findsOneWidget);
    expect(find.textContaining('CycleCare'), findsNothing);
    expect(find.textContaining('cycle'), findsNothing);
    expect(find.byType(BrandMark), findsNothing);
  });

  // What Android shows is written in Kotlin, which these tests cannot run.
  test('the sound player shows the current name and picture', () {
    final player = File(
      'android/app/src/main/kotlin/com/lekhanpro/cyclecare/relax/RelaxService.kt',
    ).readAsStringSync();
    expect(player, isNot(contains('"CycleCare Relax"')));
    expect(player, isNot(contains('ic_stat_cyclecare')));
    expect(player, contains('setSmallIcon(LauncherLooks.current(this).statusIcon)'));
    final looks = File(
      'android/app/src/main/kotlin/com/lekhanpro/cyclecare/system/LauncherLooks.kt',
    ).readAsStringSync();
    expect(looks, contains('RelaxService.follow(app)'));
  });
}

/// Records that are still being read.
class _NeverReady extends CycleTrackerController {
  @override
  Future<CycleTrackerState> build() => Completer<CycleTrackerState>().future;
}
