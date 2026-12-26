import 'dart:typed_data';

import 'package:cyclecare/core/platform/app_restart.dart';
import 'package:cyclecare/core/storage/erase_service.dart';
import 'package:cyclecare/core/storage/encrypted_preferences_store.dart';
import 'package:cyclecare/core/storage/storage_registry.dart';
import 'package:cyclecare/core/theme/cyclecare_theme.dart';
import 'package:cyclecare/core/services/security_service.dart';
import 'package:cyclecare/features/app/storage_recovery_screen.dart';
import 'package:cyclecare/features/settings/application/app_lock_controller.dart';
import 'package:cyclecare/features/settings/application/backup_transport.dart';
import 'package:cyclecare/features/settings/application/full_backup.dart';
import 'package:cyclecare/features/settings/data_backup_screen.dart';
import 'package:cyclecare/features/settings/data_erase_screen.dart';
import 'package:cyclecare/features/settings/data_restore_screen.dart';
import 'package:cyclecare/features/settings/data_settings_screen.dart';
import 'package:cyclecare/features/settings/security_settings_screen.dart';
import 'package:cyclecare/features/tracking/data/cycle_repository.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_security.dart';

class _Transport extends BackupTransport {
  Uint8List? file;
  String? name;
  bool accept = true;

  @override
  Future<bool> save(Uint8List bytes, String name) async {
    if (!accept) return false;
    file = bytes;
    this.name = name;
    return true;
  }

  @override
  Future<Uint8List?> pick() async => file;
}

class _Erase implements EraseService {
  int calls = 0;
  EraseReport report = const EraseReport();

  @override
  Future<EraseReport> eraseEverything() async {
    calls++;
    return report;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late _Transport transport;
  late _Erase erase;
  late SecurityService security;
  late int starts;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    transport = _Transport();
    erase = _Erase();
    security =
        SecurityService(localAuth: FakeAuth(), hasher: const FastHasher());
    starts = 0;
  });

  Future<void> pump(
    WidgetTester tester,
    Widget screen, {
    double textScale = 1,
    Size size = const Size(390, 844),
    Brightness brightness = Brightness.light,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final seed = AppPalette.values.first.seed;
    // A new key per start, as the real router has.
    var navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      AppRestart(
        builder: (_) {
          starts++;
          navigator = GlobalKey<NavigatorState>();
          return ProviderScope(
            overrides: [
              backupTransportProvider.overrideWithValue(transport),
              eraseServiceProvider.overrideWithValue(erase),
              securityServiceProvider.overrideWithValue(security),
            ],
            child: MaterialApp(
              theme: brightness == Brightness.light
                  ? AppTheme.light(seed)
                  : AppTheme.dark(seed),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(textScale),
                  disableAnimations: true,
                ),
                child: child!,
              ),
              navigatorKey: navigator,
              home: const Scaffold(),
            ),
          );
        },
      ),
    );
    navigator.currentState!
        .push(MaterialPageRoute<void>(builder: (_) => screen));
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    // In the middle: at the top it would lie under the page's bar.
    await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
    await tester.pumpAndSettle();
    // Backups are made and read on another isolate, which needs real time.
    await tester.runAsync(() async {
      await tester.tap(finder);
      await Future<void>.delayed(const Duration(milliseconds: 600));
    });
    await tester.pumpAndSettle();
  }

  Future<void> seed({int logs = 20}) async {
    final repository =
        CycleRepository(await SharedPreferences.getInstance());
    await repository.saveLogs([
      for (var i = 0; i < logs; i++)
        DailyLog(date: DateTime(2026, 11, i + 1), notes: 'day $i'),
    ]);
    await repository.savePeriods([
      CycleEvent(id: 'p', startDate: DateTime(2026, 11, 2)),
    ]);
  }

  testWidgets('a backup made here comes back after a replace', (tester) async {
    await seed();
    await pump(tester, const DataBackupScreen());
    await tap(tester, find.byKey(const ValueKey('backup-protect')));
    await tap(tester, find.byKey(const ValueKey('backup-save')));
    expect(transport.name, matches(r'^cyclecare-\d{4}-\d\d-\d\d\.cyclecare$'));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('cc.backup.last_at'), isNotNull);

    await prefs.remove(dailyLogsKey);
    await pump(tester, const DataRestoreScreen());
    await tap(tester, find.byKey(const ValueKey('restore-pick')));
    expect(find.text('20'), findsOneWidget);
    expect(prefs.getString(dailyLogsKey), isNull, reason: 'only a preview');
    await tap(tester, find.text('Replace all'));
    await tap(tester, find.byKey(const ValueKey('restore-run')));
    await tap(tester, find.text('Replace'));
    expect(decodeLogs(prefs.get(dailyLogsKey)).rows, hasLength(20));
    expect(starts, greaterThan(2), reason: 'the app restarts on the new data');
  });

  testWidgets('a passphrase has to be long enough and typed twice',
      (tester) async {
    await seed();
    await pump(tester, const DataBackupScreen());
    Finder input(String key) => find.descendant(
          of: find.byKey(ValueKey(key)),
          matching: find.byType(TextField),
        );
    await tester.enterText(input('backup-passphrase'), 'short');
    await tester.enterText(input('backup-passphrase-repeat'), 'other');
    await tap(tester, find.byKey(const ValueKey('backup-save')));
    expect(find.text('Use at least 8 characters'), findsOneWidget);
    expect(find.text('This does not match the one above'), findsOneWidget);
    expect(transport.file, isNull);
  });

  testWidgets('closing the save dialog is not a backup', (tester) async {
    await seed();
    transport.accept = false;
    await pump(tester, const DataBackupScreen());
    await tap(tester, find.byKey(const ValueKey('backup-protect')));
    await tap(tester, find.byKey(const ValueKey('backup-save')));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('cc.backup.last_at'), isNull);
    expect(find.byType(DataBackupScreen), findsOneWidget);
  });

  testWidgets('a file that is not a backup says so', (tester) async {
    transport.file = Uint8List.fromList([1, 2, 3]);
    await pump(tester, const DataRestoreScreen());
    await tap(tester, find.byKey(const ValueKey('restore-pick')));
    expect(find.textContaining('not a CycleCare backup'), findsOneWidget);
  });

  testWidgets('the reminder shows once there is something to lose',
      (tester) async {
    await pump(tester, const DataSettingsScreen());
    expect(find.text('Remind me later'), findsNothing);
    await seed();
    await pump(tester, const DataSettingsScreen());
    expect(find.text('Remind me later'), findsOneWidget);
    await tap(tester, find.text('Remind me later'));
    expect(find.text('Remind me later'), findsNothing);
  });

  Future<Finder> typeWord(WidgetTester tester, String word) async {
    final field = find.byKey(const ValueKey('erase-word'));
    await tester.scrollUntilVisible(
      field,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(field, word);
    await tester.pumpAndSettle();
    return find.widgetWithText(PrimaryButton, 'Erase everything');
  }

  testWidgets('erasing needs the word', (tester) async {
    await pump(tester, const DataEraseScreen());
    final button = await typeWord(tester, 'erases');
    await tap(tester, button);
    expect(erase.calls, 0);
    await typeWord(tester, 'erase');
    final before = starts;
    await tap(tester, button);
    expect(erase.calls, 1);
    expect(starts, before + 1);
  });

  testWidgets('says when partners could not be reached', (tester) async {
    erase.report = const EraseReport(notReached: ['Partner connections']);
    await pump(tester, const DataEraseScreen());
    await tap(tester, await typeWord(tester, 'ERASE'));
    expect(find.textContaining('Partner connections.'), findsOneWidget);
    expect(find.text('Start over'), findsOneWidget);
  });

  testWidgets('the lock is turned on, and off only with its PIN',
      (tester) async {
    Future<void> type(String pin) async {
      for (final digit in pin.split('')) {
        await tester.tap(find.bySemanticsLabel(digit));
        await tester.pump();
      }
      await tester.tap(find.bySemanticsLabel('Continue'));
      await tester.pumpAndSettle();
    }

    await pump(tester, const SecuritySettingsScreen());
    expect(find.text('Change PIN'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('lock-toggle')));
    await tester.pumpAndSettle();
    await type('2580');
    await type('2580');
    expect(await security.isLockEnabled, isTrue);
    expect(find.text('Change PIN'), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tester.tap(find.text('5 min'));
    await tester.pumpAndSettle();
    expect(await security.gracePeriod, const Duration(minutes: 5));

    await tester.tap(find.byKey(const ValueKey('lock-toggle')));
    await tester.pumpAndSettle();
    await type('1111');
    expect(await security.isLockEnabled, isTrue);
    await type('2580');
    expect(await security.isLockEnabled, isFalse);
  });

  for (final brightness in Brightness.values) {
    testWidgets('every screen fits 320 px at 200% (${brightness.name})',
        (tester) async {
      await seed();
      await security.setPin('2580');
      transport.file = Uint8List.fromList([1]);
      for (final screen in <Widget>[
        const SecuritySettingsScreen(),
        const DataSettingsScreen(),
        const DataBackupScreen(),
        const DataRestoreScreen(),
        const DataEraseScreen(),
        StorageRecoveryScreen(
          problem: const StoreBlocked(
            StoreProblem.damaged,
            damaged: 1,
            readable: 20,
          ),
          onOpened: (_) {},
        ),
      ]) {
        await pump(
          tester,
          KeyedSubtree(key: UniqueKey(), child: screen),
          textScale: 2,
          size: const Size(320, 640),
          brightness: brightness,
        );
        expect(tester.takeException(), isNull, reason: '$screen');
        final scroll = find.byType(Scrollable).first;
        await tester.drag(scroll, const Offset(0, -3000));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '$screen, end');
      }
    });
  }
}
