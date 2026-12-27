// The website's pictures of the app: real screens, one made-up person (Asha),
// one day (Saturday 26 December 2026, cycle day 23). See docs/site/shots/README.txt.
//
//   flutter test --dart-define=SHOTS=true docs/site/demo/shots_test.dart
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:cyclecare/core/providers/today_provider.dart';
import 'package:cyclecare/core/services/notification_service.dart';
import 'package:cyclecare/core/services/security_service.dart';
import 'package:cyclecare/core/theme/cyclecare_theme.dart';
import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/app/app_lock_screen.dart';
import 'package:cyclecare/features/app/cyclecare_app.dart';
import 'package:cyclecare/features/app/main_shell.dart';
import 'package:cyclecare/features/courses/domain/course_catalog.dart';
import 'package:cyclecare/features/courses/presentation/course_day_screen.dart';
import 'package:cyclecare/features/courses/presentation/courses_screen.dart';
import 'package:cyclecare/features/courses/presentation/facts_screen.dart';
import 'package:cyclecare/features/education/education_screen.dart';
import 'package:cyclecare/features/health/application/medicine_controller.dart';
import 'package:cyclecare/features/health/presentation/medicines_screen.dart';
import 'package:cyclecare/features/health_connect/data/health_connect_bridge.dart';
import 'package:cyclecare/features/health_connect/domain/phone_record.dart';
import 'package:cyclecare/features/health_connect/presentation/health_connect_screen.dart';
import 'package:cyclecare/features/modes/application/hot_flush_controller.dart';
import 'package:cyclecare/features/partner/data/partner_repository.dart';
import 'package:cyclecare/features/partner/domain/partner_help.dart';
import 'package:cyclecare/features/partner/domain/partner_share_code.dart';
import 'package:cyclecare/features/partner/domain/partner_share_settings.dart';
import 'package:cyclecare/features/partner/application/partner_share_settings_controller.dart';
import 'package:cyclecare/features/partner/partner_choose_screen.dart';
import 'package:cyclecare/features/partner/partner_flows.dart';
import 'package:cyclecare/features/partner/partner_shell.dart';
import 'package:cyclecare/features/patterns/presentation/compare_cycles_screen.dart';
import 'package:cyclecare/features/patterns/presentation/patterns_screen.dart';
import 'package:cyclecare/features/period_care/period_care.dart';
import 'package:cyclecare/features/period_care/domain/body_places.dart';
import 'package:cyclecare/features/period_care/presentation/body_figure.dart';
import 'package:cyclecare/features/pet/domain/found_things.dart';
import 'package:cyclecare/features/pet/pet_models.dart';
import 'package:cyclecare/features/pet/presentation/breathe_screen.dart';
import 'package:cyclecare/features/pet/presentation/garden_screen.dart';
import 'package:cyclecare/features/pregnancy/pregnancy_screen.dart';
import 'package:cyclecare/features/quick_words/quick_words.dart';
import 'package:cyclecare/features/relax/application/relax_audio.dart';
import 'package:cyclecare/features/relax/domain/relax_sound.dart';
import 'package:cyclecare/features/relax/presentation/relax_screen.dart';
import 'package:cyclecare/features/reminders/application/reminders_controller.dart';
import 'package:cyclecare/features/reminders/reminders_screen.dart';
import 'package:cyclecare/features/settings/application/app_lock_controller.dart';
import 'package:cyclecare/features/settings/data_backup_screen.dart';
import 'package:cyclecare/features/stages/stage_routes.dart';
import 'package:cyclecare/features/system/data/system_bridge.dart';
import 'package:cyclecare/features/system/presentation/widget_previews.dart';
import 'package:cyclecare/features/system/presentation/widgets_screen.dart';
import 'package:cyclecare/features/together/application/together_controller.dart';
import 'package:cyclecare/features/together/presentation/together_section.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/presentation/home_screen.dart';
import 'package:cyclecare/features/tracking/presentation/insights_screen.dart';
import 'package:cyclecare/features/tracking/presentation/period_import_screen.dart';
import 'package:cyclecare/widgets/liquid_pane.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../test/features/health_connect/fake_phone_bridge.dart';
import '../../../test/features/health_connect/phone_seed.dart';
import '../../../test/features/relax/fake_relax_audio.dart';
import '../../../test/shots/log_insights_seeds.dart';
import '../../../test/shots/patterns_shots_test.dart'
    show patternsSeed, syncPatterns;
import '../../../test/shots/shot_harness.dart';
import '../../../test/support/fake_partner_server.dart';
import '../../../test/support/fake_security.dart';
import '../../../test/support/home_seeds.dart';
import '../../../test/support/memory_partner_storage.dart';
import '../../../test/support/partner_app.dart';
import '../../../test/support/period_care_seeds.dart';
import '../../../test/unit/reminder_scheduling_test.dart'
    show FakeNotificationGateway;

Map<String, Object> _asha(Map<String, Object> prefs) => prefs.map(
  (k, v) => MapEntry(k, v is String ? v.replaceAll('"Ava"', '"Asha"') : v),
);

Map<String, Object> _agreed() => {
  ..._asha(ShotSeed.typical()),
  PartnerShareSettingsController.storageKey: PartnerShareSettings(
    categories: const {
      ...PartnerShareSettings.suggestedCategories,
      PartnerCategory.name,
      PartnerCategory.help,
    },
    helps: const {HelpIdea.heat, HelpIdea.rest},
    consentedAt: DateTime(2026, 12, 1),
    consentedStage: 'cycles',
  ).encode(),
};

Future<MemoryPartnerStorage> _partner(
  FakePartnerServer server,
  PartnerSnapshot snapshot,
) async {
  final partner = MemoryPartnerStorage();
  PartnerRepository phone(MemoryPartnerStorage storage) => PartnerRepository(
    config: fakePartnerConfig,
    storage: storage,
    client: server.client(),
  );
  final asha = phone(MemoryPartnerStorage());
  final sam = phone(partner);
  final invite = await asha.createCode();
  await sam.redeem(invite.code!, 'Sam');
  await asha.refresh();
  await asha.respond(invite.id, approve: true);
  await asha.publish(invite.id, snapshot);
  await sam.refresh();
  return partner;
}

/// The code is set in the phone's own monospace, which a test has not got.
Future<void> _loadMono() async {
  final file = File(const String.fromEnvironment('MONO'));
  if (!file.existsSync()) return;
  await (FontLoader('monospace')..addFont(
        file.readAsBytes().then((b) => ByteData.sublistView(b)),
      ))
      .load();
}

class _SheetOpener extends ConsumerWidget {
  const _SheetOpener();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(ownerSnapshotProvider);
    return Scaffold(
      body: Center(
        child: TextButton(
          onPressed: () => showPartnerShareSheet(context, ref),
          child: const Text(''),
        ),
      ),
    );
  }
}

// ── Cut-outs: the same widgets with no page behind them ──────────────────────

final _cutKey = GlobalKey();

/// Every page change as it is, with no wallpaper, so glass stays clear.
class _Bare extends PageTransitionsBuilder {
  const _Bare();
  @override
  Widget buildTransitions<T>(_, __, ___, ____, Widget child) => child;
}

Future<void> _pumpBare(
  WidgetTester t,
  Widget screen, {
  required bool dark,
  Map<String, Object>? prefs,
  List<Override> overrides = const [],
  double height = 844,
}) async {
  // The harness sets the phone up; then the page alone, on nothing.
  await pumpShotScreen(
    t,
    const SizedBox(),
    dark: dark,
    prefs: _asha(prefs ?? ShotSeed.typical()),
    height: height,
  );
  await t.pumpWidget(const SizedBox());
  final look = dark
      ? AppTheme.dark(AppColors.plum)
      : AppTheme.light(AppColors.plum);
  await t.pumpWidget(
    RepaintBoundary(
      key: _cutKey,
      child: ProviderScope(
        overrides: overrides,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: look.copyWith(
            pageTransitionsTheme: const PageTransitionsTheme(
              builders: {
                TargetPlatform.android: _Bare(),
                TargetPlatform.linux: _Bare(),
              },
            ),
          ),
          home: Scaffold(backgroundColor: Colors.transparent, body: screen),
        ),
      ),
    ),
  );
  await settleShot(t);
}

/// [of] with [room] around it for its shadow, at 3x.
Future<void> _cut(
  WidgetTester t,
  String name,
  Finder of, {
  double room = 14,
}) async {
  await t.pump();
  final page = t.renderObject<RenderRepaintBoundary>(find.byKey(_cutKey));
  final rect = t.getRect(of).inflate(room);
  final out = File('build/shots/cut-$name.png');
  await t.runAsync(() async {
    final image = await (page.debugLayer! as OffsetLayer).toImage(
      rect,
      pixelRatio: 3,
    );
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    out.parent.createSync(recursive: true);
    out.writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

/// The glass card that holds [text].
Finder _card(String text) => find
    .ancestor(of: find.text(text).first, matching: find.byType(LiquidPane))
    .first;

// ── The rest of the app ──────────────────────────────────────────────────────

class _Phone extends SystemBridge {
  const _Phone();
  @override
  Future<bool> canPin() async => true;
  @override
  Future<bool> canOfferTile() async => true;
}

DateTime _ago(int days) => addCalendarDays(ShotSeed.today, -days);

Map<String, Object> _mode(
  TrackingGoal goal, {
  int cycleDay = 13,
  List<int> lengths = const [28, 29, 27, 28],
  List<DailyLog> logs = const [],
  Map<String, Object> extra = const {},
}) {
  var start = _ago(cycleDay - 1);
  final periods = [
    CycleEvent(
      id: 'p0',
      startDate: start,
      endDate: cycleDay > 5 ? addCalendarDays(start, 4) : null,
    ),
  ];
  for (final (i, length) in lengths.indexed) {
    start = addCalendarDays(start, -length);
    periods.add(
      CycleEvent(
        id: 'p${i + 1}',
        startDate: start,
        endDate: addCalendarDays(start, 4),
      ),
    );
  }
  return {
    ...ShotSeed.encode(
      periods: periods,
      logs: logs,
      preferences: CyclePreferences(
        goal: goal,
        profileName: 'Asha',
        profileBirthYear: 1994,
        onboardingCompleted: true,
      ),
    ),
    ...extra,
  };
}

Map<String, Object> _pregnant(int days) => _mode(
  TrackingGoal.pregnancy,
  cycleDay: days + 1,
  extra: {
    'cc.preg.active': true,
    'cc.preg.dueDate': addCalendarDays(
      ShotSeed.today,
      280 - days,
    ).toIso8601String(),
    'cc.preg.dating': 'lastPeriod',
    'cc.preg.datingDate': _ago(days).toIso8601String(),
    'cc.stages.movements.v1': jsonEncode({
      'version': 1,
      'sessions': [
        for (var i = 0; i < 6; i++)
          {
            'id': 's$i',
            'at': _ago(
              i,
            ).add(Duration(hours: i.isEven ? 13 : 9)).toIso8601String(),
            'feel': 'usual',
            'kinds': i.isEven ? ['kicks', 'rolls'] : ['hiccups'],
          },
      ],
    }),
  },
);

const _iron = Medicine(id: 'a', name: 'Iron', dose: '14 mg');
const _vitaminD = Medicine(
  id: 'b',
  name: 'Vitamin D',
  dose: '1 capsule',
  days: {1, 3, 6},
);
final _medicines = <String, Object>{
  MedicinesNotifier.storageKey: jsonEncode({
    'version': 1,
    'medicines': [
      _iron.toJson(),
      _vitaminD.toJson(),
      const Medicine(id: 'c', name: 'Ibuprofen', days: {}).toJson(),
    ],
  }),
  MedicineDaysNotifier.storageKey: jsonEncode(
    [0, 1, 2, 4, 5]
        .fold(
          const MedicineDays()
              .mark(_vitaminD, _ago(3), taken: true)
              .mark(_vitaminD, _ago(5), taken: true),
          (days, i) => days.mark(_iron, _ago(i), taken: true),
        )
        .toJson(),
  ),
};

final _reminders = <String, Object>{
  ..._medicines,
  'cyclecare.reminders.v1': jsonEncode([
    for (final r in builtInReminders)
      r
          .copyWith(
            enabled: const {
              'period_reminder_default',
              'water_default',
              'daily_log_reminder_default',
            }.contains(r.id),
          )
          .toJson(),
  ]),
};

final _ttcLogs = [
  for (var d = 1; d <= 22; d++)
    DailyLog(
      date: _ago(22 - d),
      temperatureCelsius: d == 4
          ? null
          : (d > 14 ? 36.75 : 36.4) + (d % 3) * 0.03,
      temperatureContext: const ['Usual conditions'],
      cervicalMucus: d < 6
          ? null
          : d < 9
          ? 'Sticky'
          : d < 11
          ? 'Creamy'
          : d < 15
          ? 'Egg-white'
          : 'Dry',
      ovulationTest: d < 10 || d > 14
          ? null
          : d == 13
          ? 'Positive'
          : 'Negative',
      intimacy: d == 11 || d == 13 ? 'Partnered' : null,
    ),
];

final _perimenopause = _mode(
  TrackingGoal.perimenopause,
  cycleDay: 52,
  lengths: const [26, 38, 24, 61, 30],
  logs: [
    for (var i = 1; i < 170; i += 3)
      DailyLog(
        date: _ago(i),
        sleepHours: 5.5 + i % 5 * 0.4,
        symptoms: i % 5 < 2 ? const ['Night sweats'] : const ['Fatigue'],
      ),
  ],
  extra: {
    HotFlushNotifier.storageKey: jsonEncode({
      'version': 1,
      'flushes': [
        for (final (ago, times) in const [
          1, 2, 0, 3, 1, 2, 4, 2, 1, 0, 2, 3, 1, 2, //
        ].indexed)
          for (var i = 0; i < times; i++)
            HotFlush(
              id: 'f$ago-$i',
              at: _ago(ago).add(Duration(hours: 2 + i * 3)),
              severity: FlushSeverity.values[(ago + i) % 3],
            ).toJson(),
        for (var i = 14; i < 170; i += 1 + i % 3)
          HotFlush(
            id: 'e$i',
            at: _ago(i),
            severity: FlushSeverity.mild,
          ).toJson(),
      ],
    }),
  },
);

final _firstPeriod = <String, Object>{
  ...ShotSeed.encode(
    periods: const [],
    logs: const [],
    preferences: const CyclePreferences(onboardingCompleted: true),
  ),
  'cc.stages.first_period.v1': jsonEncode({'version': 1, 'on': true}),
};

final _afterBirth = _mode(
  TrackingGoal.trackPeriods,
  cycleDay: 300,
  extra: {
    'cc.life.postpartum_since': _ago(8).toIso8601String(),
    'cc.life.postpartum_birth': true,
    'cc.postpartum.records.v1': jsonEncode({
      'version': 1,
      'birth': _ago(8).toIso8601String(),
      'notes': <Object>[],
    }),
    'cc.stages.nappies.v1': jsonEncode({
      'version': 1,
      'nappies': [
        for (final (i, kind) in ['wet', 'both', 'wet'].indexed)
          {
            'id': 'n$i',
            'at': ShotSeed.today
                .add(Duration(hours: 3 + i * 4))
                .toIso8601String(),
            'kind': kind,
          },
      ],
    }),
    'cc.stages.recovery.v1': jsonEncode({'version': 1, 'checks': <Object>[]}),
  },
);

/// A file from another app: two periods and a temperature.
String _exported() {
  String day(int ago) => _ago(ago).toIso8601String().substring(0, 10);
  return jsonEncode([
    for (final start in [107, 79, 51, 22])
      for (final (i, option) in ['medium', 'heavy', 'medium', 'light'].indexed)
        {
          'date': day(start - i),
          'type': 'period',
          'value': {'option': option},
        },
    for (var i = 10; i < 16; i++)
      {
        'date': day(i),
        'type': 'bbt',
        'value': {'temperature': 36.5 + i % 3 * .05},
      },
  ]);
}

Map<String, Object> _pet(Map<String, Object> prefs) => {
  ..._asha(prefs),
  'cc.companion.v2': jsonEncode(
    CompanionState(
      name: PetType.bunny.defaultName,
      found: [for (final t in foundThings.take(16)) t.id],
      placed: const {0: 'teapot', 1: 'nest', 3: 'lantern', 5: 'star_chart'},
    ).toJson(),
  ),
};

/// Moves the page up by [by] points, as a finger would.
Future<void> _up(WidgetTester t, double by, [Finder? on]) async {
  final page =
      on ??
      find
          .byWidgetPredicate(
            (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
          )
          .last;
  final position = t.state<ScrollableState>(page).position;
  position.jumpTo((position.pixels + by).clamp(0, position.maxScrollExtent).toDouble());
  await settleShot(t);
}

Future<void> _tap(WidgetTester t, Object what) async {
  final it = switch (what) {
    final Finder f => f,
    final String s when s.startsWith('#') => find.byKey(
      ValueKey(s.substring(1)),
    ),
    final Object s => find.text('$s').first,
  };
  await t.ensureVisible(it);
  await t.pump();
  await t.tap(it);
  await settleShot(t);
}

void main() {
  final now = DateTime.now();
  DateTime day(int n) => DateTime(now.year, now.month, now.day + n);
  final sees = PartnerSnapshot(
    createdAt: now,
    expiresAt: day(7),
    ownerName: 'Asha',
    part: PartnerPart.between,
    cycleDay: 23,
    nextPeriod: day(6),
    nextPeriodEarliest: day(4),
    nextPeriodLatest: day(8),
    supportTip: 'x',
    helps: const [HelpIdea.heat, HelpIdea.rest],
  );
  final quiet = PartnerSnapshot(
    createdAt: now,
    expiresAt: day(7),
    ownerName: 'Asha',
    noEstimate: true,
    supportTip: 'x',
  );

  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';
    Future<void> app(
      WidgetTester t,
      String slot,
      String route,
      Map<String, Object> prefs, [
      Future<void> Function()? act,
    ]) async {
      await pumpShotApp(t, route: route, dark: dark, prefs: _asha(prefs));
      await act?.call();
      await captureShot(t, 'web-$slot-$mode');
      expect(find.byType(CycleCareApp), findsOneWidget);
    }

    testShot('today $mode', (t) => app(t, 'today', '/home', ShotSeed.typical()));
    testShot(
      'late $mode',
      (t) => app(t, 'late', '/home', homeSeed(cycleDay: 32)),
    );
    testShot(
      'calendar $mode',
      (t) => app(t, 'calendar', '/calendar', ShotSeed.typical()),
    );
    testShot(
      'trend $mode',
      (t) => app(t, 'trend', '/insights', cyclesSeed(regular), () async {
        await t.tap(find.byKey(const ValueKey('insights-part-Trend')));
        await settleShot(t);
      }),
    );
    testShot(
      'report $mode',
      (t) => app(
        t,
        'report',
        '/health-report',
        cyclesSeed(regular),
        () => _up(t, 56),
      ),
    );
    testShot('words $mode', (t) async {
      await pumpShotScreen(t, const QuickWordsScreen(), dark: dark);
      await t.enterText(
        find.byKey(const ValueKey('quick-words-field')),
        'bad cramps since morning, sad, slept 6 hours, took ibuprofen',
      );
      await settleShot(t, frames: 4);
      await captureShot(t, 'web-words-$mode');
    });
    final states = {for (final (name, prefs) in homeStates()) name: prefs};
    for (final (slot, state) in const [
      ('stage-periods', 'period-3'),
      ('stage-irregular', 'irregular'),
      ('stage-conceive', 'conceive'),
      ('stage-pregnant', 'pregnant'),
      ('stage-after-loss', 'after-loss'),
      ('stage-perimenopause', 'perimenopause'),
      ('stage-off', 'predictions-off'),
    ]) {
      testShot('$slot $mode', (t) => app(t, slot, '/home', states[state]!));
    }
    testShot('partner choose $mode', (t) async {
      await pumpShotScreen(
        t,
        const PartnerChooseScreen(purpose: PartnerChoosePurpose.sendSnapshot),
        dark: dark,
        prefs: _agreed(),
        overrides: partnerOverrides().sublist(0, 4),
      );
      await _up(t, 28);
      await captureShot(t, 'web-partner-choose-$mode');
    });
    testShot('one-off $mode', (t) async {
      await t.runAsync(_loadMono);
      await pumpShotScreen(
        t,
        const _SheetOpener(),
        dark: dark,
        prefs: _agreed(),
        overrides: partnerOverrides().sublist(0, 4),
      );
      await t.tap(find.byType(TextButton));
      await settleShot(t);
      await captureShot(t, 'web-one-off-$mode');
    });
    for (final (slot, snapshot) in [('room', sees), ('quiet', quiet)]) {
      testShot('partner $slot $mode', (t) async {
        final server = FakePartnerServer();
        final phone = await t.runAsync(() => _partner(server, snapshot));
        await pumpShotScreen(
          t,
          const PartnerShell(),
          dark: dark,
          overrides: [
            ...partnerOverrides(server: server, storage: phone),
            clockProvider.overrideWithValue(
              () => DateTime(now.year, now.month, now.day, dark ? 21 : 13, 10),
            ),
          ],
        );
        for (var i = 0; i < 6; i++) {
          await t.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 120)),
          );
          await settleShot(t);
        }
        await captureShot(t, 'web-partner-$slot-$mode');
      });
    }
    // Every other part of the app: a route, its records, and what is touched.
    final gateway = [
      notificationServiceProvider.overrideWithValue(
        NotificationService(gateway: FakeNotificationGateway()),
      ),
    ];
    Override hour(int h, [int m = 30]) => clockProvider.overrideWithValue(
      () => DateTime(now.year, now.month, now.day, h, m),
    );
    void route(
      String slot,
      String path,
      Map<String, Object> Function() prefs, {
      List<Override> Function()? overrides,
      Future<void> Function(WidgetTester t)? act,
    }) => testShot('$slot $mode', (t) async {
      await pumpShotApp(
        t,
        route: path,
        dark: dark,
        prefs: _asha(prefs()),
        overrides: overrides?.call() ?? const [],
      );
      await act?.call(t);
      await captureShot(t, 'web-$slot-$mode');
      expect(t.takeException(), isNull);
    });
    void page(
      String slot,
      Widget Function() screen, {
      Map<String, Object> Function()? prefs,
      List<Override> Function()? overrides,
      Future<void> Function(WidgetTester t)? act,
      bool reducedMotion = true,
    }) => testShot('$slot $mode', (t) async {
      await pumpShotScreen(
        t,
        screen(),
        dark: dark,
        prefs: _asha(prefs?.call() ?? ShotSeed.typical()),
        overrides: overrides?.call() ?? const [],
        reducedMotion: reducedMotion,
      );
      await act?.call(t);
      await captureShot(t, 'web-$slot-$mode');
      expect(t.takeException(), isNull);
    });
    Map<String, Object> six() => cyclesSeed(regular);

    route('log', '/log', () => cyclesSeed(regular, cycleDay: 2), act: (t) async {
      await _tap(t, '#log-option-flow-Medium');
      await _up(t, -9999);
      for (final o in ['Tired', 'Cramps', 'Cramps']) {
        await t.tap(find.text(o).hitTestable().first);
        await settleShot(t);
      }
      await t.pump(const Duration(seconds: 12)); // its note has gone
      await settleShot(t);
    });
    route(
      'symptoms',
      '/log',
      () => cyclesSeed(regular, cycleDay: 2),
      act: (t) async {
        await _tap(t, '#log-rail-symptoms');
        for (final o in ['Cramps', 'Cramps', 'Cramps', 'Headache', 'Back pain']) {
          await t.tap(find.byKey(ValueKey('log-option-symptomsBody-$o')));
          await settleShot(t);
        }
      },
    );
    route('calendar-year', '/calendar', six, act: (t) => _tap(t, 'Year'));
    route(
      'period-edit',
      '/calendar',
      six,
      act: (t) async {
        await _tap(t, '#calendar-edit-periods');
        await t.tapAt(const Offset(195, 442)); // 3 December
        await settleShot(t);
      },
    );
    route('insights', '/insights', six);
    route(
      'temperature',
      '/insights',
      () => _mode(TrackingGoal.trackPeriods, cycleDay: 22, logs: _ttcLogs),
      act: (t) => _tap(t, '#insights-part-Temperature'),
    );
    route(
      'patterns',
      '/patterns',
      patternsSeed,
      overrides: () => syncPatterns,
      act: (t) => _up(t, 668),
    );
    route(
      'compare',
      '/compare-cycles',
      patternsSeed,
      act: (t) => _up(t, 245),
    );
    route(
      'year',
      '/your-year',
      patternsSeed,
      act: (t) async {
        for (var i = 0; i < 6; i++) {
          await t.tapAt(const Offset(350, 600));
          await settleShot(t);
        }
      },
    );
    route(
      'report-preview',
      '/health-report',
      six,
      act: (t) => _tap(t, 'Preview report'),
    );
    page(
      'pain-map',
      () => const PainMapScreen(),
      prefs: periodCareSeed,
      act: (t) async {
        await _up(t, 700);
        await _tap(t, '#place-lower_belly');
        await _up(t, -9999);
        await _up(t, 122);
      },
    );
    page(
      'products',
      () => const PeriodProductsScreen(),
      prefs: periodCareSeed,
    );
    route(
      'medicines',
      '/medicines',
      () => _mode(TrackingGoal.trackPeriods, extra: _medicines),
      overrides: () => gateway,
    );
    route(
      'reminders',
      '/reminders',
      () => _mode(TrackingGoal.trackPeriods, extra: _reminders),
      overrides: () => gateway,
    );
    route(
      'breast-check',
      '/breast-check',
      ShotSeed.typical,
      act: (t) async {
        await _tap(t, '#breast-check-start');
        await _tap(t, '#breast-check-next');
      },
    );
    page(
      'relax',
      () => const RelaxScreen(),
      overrides: () => [
        hour(21),
        relaxAudioProvider.overrideWithValue(FakeRelaxAudio()),
      ],
      act: (t) async {
        for (final sound in [RelaxSound.rain, RelaxSound.fireplace]) {
          await t.tap(find.byKey(ValueKey('relax-sound-${sound.id}')));
        }
        await settleShot(t);
        await t.tap(find.byKey(const ValueKey('relax-play')));
        await settleShot(t);
      },
    );
    page(
      'breathe',
      () => const BreatheScreen(),
      prefs: () => _pet(ShotSeed.typical()),
      overrides: () => [hour(dark ? 22 : 11)],
      act: (t) async {
        await t.tap(find.byKey(const ValueKey('breathe-start')));
        await t.pump(const Duration(seconds: 3));
      },
    );
    page('courses', () => const CoursesScreen());
    page(
      'course-day',
      () => const CourseDayScreen(course: eatingAndIron, day: 3),
    );
    route('articles', '/education', () => {
      ...ShotSeed.typical(),
      'cyclecare.education_read.v1': ['cycle-phases', 'bloating-fluid'],
    });
    page(
      'article',
      () => ArticleReaderScreen(
        article: kArticles.firstWhere((a) => a.id == 'normal-period'),
      ),
    );
    page(
      'fact',
      () => const FactsScreen(),
      act: (t) => _tap(t, '#fact-answer-Fact'),
    );
    route(
      'care',
      '/pet',
      () => _pet(ShotSeed.typical()),
      overrides: () => [hour(dark ? 22 : 11)],
    );
    route('pregnancy', '/pregnancy', () => _pregnant(24 * 7 + 3));
    route('movements', StageRoutes.babyMovements, () => _pregnant(210),
      act: (t) => _up(t, 326));
    route(
      'conceive-chart',
      StageRoutes.fertilityChart,
      () => _mode(
        TrackingGoal.tryingToConceive,
        cycleDay: 22,
        logs: _ttcLogs,
      ),
    );
    route('first-period', StageRoutes.firstPeriod, () => _firstPeriod);
    route('after-birth', StageRoutes.afterBirth, () => _afterBirth);
    route('perimenopause', '/home', () => _perimenopause,
      act: (t) async {
        await _up(t, 900);
        await t.ensureVisible(find.text('Hot flush?'));
        await _up(t, -110);
      });
    page(
      'import',
      () => const PeriodImportScreen(),
      prefs: () => ShotSeed.encode(
        periods: const [],
        logs: const [],
        preferences: const CyclePreferences(
          profileName: 'Asha',
          onboardingCompleted: true,
        ),
      ),
      overrides: () => [
        importFilePickerProvider.overrideWithValue(
          () async => ImportPick(
            'measurements.json',
            () => Stream.value(utf8.encode(_exported())),
          ),
        ),
      ],
      act: (t) => _tap(t, '#import-choose'),
    );
    page(
      'health-connect',
      () => const HealthConnectScreen(),
      prefs: () => phoneSeed(ShotSeed.typical(), ShotSeed.today),
      overrides: () => [
        phoneBridgeProvider.overrideWithValue(
          FakePhoneBridge()
            ..allowed = {
              for (final type in PhoneType.values) type.permission,
              for (final type in PhoneWrite.values) type.permission,
            },
        ),
      ],
    );
    final system = [
      systemBridgeProvider.overrideWithValue(const _Phone()),
      lockStatusProvider.overrideWith(
        (_) async => const LockStatus(
          enabled: false,
          type: LockType.pin,
          biometricAvailable: false,
        ),
      ),
    ];
    route(
      'widgets',
      '/widgets',
      () => _pet(ShotSeed.typical()),
      overrides: () => system,
    );
    route('icon', '/discreet', ShotSeed.typical, overrides: () => system);
    page(
      'lock',
      () {
        addTearDown(() => FlutterSecureStorage.setMockInitialValues({}));
        FlutterSecureStorage.setMockInitialValues({
          'cyclecare.pin': 'fast:2580',
        });
        return const AppLockScreen(child: SizedBox());
      },
      prefs: () => {
        ...ShotSeed.typical(),
        'cyclecare.lock_enabled': true,
        'cyclecare.lock_type': 'pin',
      },
      overrides: () => [
        securityServiceProvider.overrideWithValue(
          SecurityService(
            localAuth: FakeAuth()..answer = false,
            hasher: const FastHasher(),
          ),
        ),
      ],
    );
    page('backup', () => const DataBackupScreen());
    for (final palette in AppPalette.values) {
      route(
        'theme-${palette.label.toLowerCase()}',
        '/home',
        () => {...ShotSeed.typical(), 'cc.palette': palette.index},
      );
    }
    page(
      'together',
      () => const TogetherScreen(name: 'Sam'),
      overrides: () => [
        hour(dark ? 22 : 13),
        togetherRandomProvider.overrideWithValue(Random(4)),
      ],
    );
    // Cut-outs on transparent ground: build/shots/cut-NAME-MODE.png.
    void cut(
      String name,
      Widget Function() screen,
      Finder Function() of, {
      Map<String, Object> Function()? prefs,
      List<Override> Function()? overrides,
      Future<void> Function(WidgetTester t)? act,
      double height = 844,
      double room = 11,
    }) => testShot('cut $name $mode', (t) async {
      await _pumpBare(
        t,
        screen(),
        dark: dark,
        prefs: prefs?.call(),
        overrides: overrides?.call() ?? const [],
        height: height,
      );
      await act?.call(t);
      await _cut(t, '$name-$mode', of(), room: room);
    });

    for (final (tab, name) in [(0, 'today'), (1, 'calendar'), (3, 'care')]) {
      cut(
        'tabbar-$name',
        () => Align(
          alignment: Alignment.bottomCenter,
          child: CycleNavigationBar(
            selectedIndex: tab,
            onDestinationSelected: (_) {},
            onLog: () {},
          ),
        ),
        () => find.byKey(const ValueKey('floating-navigation-surface')),
        room: 14,
      );
    }
    cut(
      'ring',
      () => const HomeScreen(),
      () => find.byKey(const ValueKey('cycle-dial-paint')),
      room: 6,
    );
    cut(
      'card-trend',
      () => const InsightsScreen(),
      () => _card('How regular they are'),
      prefs: six,
      height: 5600,
    );
    cut(
      'card-temperature',
      () => const InsightsScreen(),
      () => _card('Basal temperature'),
      prefs: () => _mode(TrackingGoal.trackPeriods, cycleDay: 22, logs: _ttcLogs),
      height: 5600,
    );
    cut(
      'card-pattern',
      () => const PatternsScreen(),
      () => _card('Under 6 hours of sleep, then headache the next day'),
      prefs: patternsSeed,
      overrides: () => syncPatterns,
      height: 2600,
    );
    cut(
      'card-compare',
      () => const CompareCyclesScreen(),
      () => _card('Length'),
      prefs: patternsSeed,
      height: 3400,
    );
    cut(
      'card-words',
      () => const QuickWordsScreen(),
      () => find
          .ancestor(
            of: find.byKey(const ValueKey('quick-words-field')),
            matching: find.byType(LiquidPane),
          )
          .last,
      act: (t) async {
        await t.enterText(
          find.byKey(const ValueKey('quick-words-field')),
          'bad cramps since morning, sad, slept 6 hours, took ibuprofen',
        );
        await settleShot(t, frames: 4);
      },
    );
    cut(
      'card-medicine',
      () => const MedicinesScreen(),
      () => _card('Iron'),
      prefs: () => _mode(TrackingGoal.trackPeriods, extra: _medicines),
      overrides: () => gateway,
    );
    cut(
      'card-reminder',
      () => const RemindersScreen(),
      () => _card('Period coming up'),
      prefs: () => _mode(TrackingGoal.trackPeriods, extra: _reminders),
      overrides: () => gateway,
    );
    cut(
      'card-relax',
      () => const RelaxScreen(),
      () => find
          .ancestor(
            of: find.byKey(const ValueKey('relax-status')),
            matching: find.byWidgetPredicate(
              (w) => w is ClipRRect || w is Container && w.clipBehavior != Clip.none,
            ),
          )
          .first,
      overrides: () => [
        hour(21),
        relaxAudioProvider.overrideWithValue(FakeRelaxAudio()),
      ],
      act: (t) async {
        for (final sound in [RelaxSound.rain, RelaxSound.fireplace]) {
          await t.tap(find.byKey(ValueKey('relax-sound-${sound.id}')));
        }
        await settleShot(t);
        await t.tap(find.byKey(const ValueKey('relax-play')));
        await settleShot(t);
      },
    );
    cut(
      'card-fact',
      () => const FactsScreen(),
      () => _card('Yes, a fact.'),
      act: (t) => _tap(t, '#fact-answer-Fact'),
    );
    cut(
      'card-product',
      () => const PeriodProductsScreen(),
      () => _card('Tampon, regular'),
      prefs: periodCareSeed,
    );
    cut(
      'card-flush',
      () => const HomeScreen(),
      () => _card('Hot flush?'),
      prefs: () => _perimenopause,
      height: 2900,
    );
    cut(
      'card-pregnancy',
      () => const PregnancyScreen(),
      () => _card('24 weeks + 3 days'),
      prefs: () => _pregnant(24 * 7 + 3),
    );
    for (final side in BodySide.values) {
      cut(
        'body-${side.name}',
        () => Center(
          child: BodyFigure(
            side: side,
            height: 520,
            levels: const {'lower_belly': 3, 'lower_back': 2},
          ),
        ),
        () => find.byType(BodyFigure),
        room: 2,
      );
    }
    testShot('cut widgets $mode', (t) async {
      await _pumpBare(
        t,
        const WidgetsScreen(),
        dark: dark,
        prefs: _pet(ShotSeed.typical()),
        overrides: system,
        height: 2600,
      );
      final all = t
          .widgetList<HomeWidgetPreview>(find.byType(HomeWidgetPreview))
          .toList();
      expect(all.length, HomeWidgetKind.values.length);
      for (final w in all) {
        await _pumpBare(t, Center(child: w), dark: dark);
        final name = switch (w.kind) {
          HomeWidgetKind.quickLog => 'quick-log',
          final kind => kind.name,
        };
        await _cut(t, 'widget-$name-$mode', find.byWidget(w), room: 2);
      }
    });
    testShot('garden $mode', (t) async {
      await pumpShotScreen(
        t,
        const GardenScreen(),
        dark: dark,
        prefs: _asha(ShotSeed.typical()),
      );
      await captureShot(t, 'web-garden-$mode');
    });
  }
}
