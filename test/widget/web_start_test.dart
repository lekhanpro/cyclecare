import 'package:cyclecare/core/platform/web_place.dart';
import 'package:cyclecare/core/services/secret_hasher.dart';
import 'package:cyclecare/core/storage/secure_preferences.dart';
import 'package:cyclecare/core/storage/web/web_records.dart';
import 'package:cyclecare/core/storage/web/web_vault.dart';
import 'package:cyclecare/core/theme/cyclecare_theme.dart';
import 'package:cyclecare/features/app/web/web_start.dart';
import 'package:cyclecare/features/settings/presentation/web_keeping.dart';
import 'package:cyclecare/features/settings/presentation/web_lock_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../unit/storage/fakes.dart';
import '../unit/storage/web_fakes.dart';

const phrase = 'purple tram sings';

void main() {
  late FakeHost host;

  WebRecords boot() {
    SecurePreferences.instance = null;
    return WebRecords(
      host,
      plain: PlainStore({}),
      oldSecrets: OldSecrets(),
      vault: WebVault(
        host.table,
        host.deviceKeys,
        passkeys: host.passkeys,
        phraseCost: const Argon2Cost(memory: 64, iterations: 1),
      ),
    )..install();
  }

  setUp(() => host = FakeHost());

  tearDown(() {
    WebRecords.instance = null;
    SecurePreferences.instance = null;
    SecurePreferences.forWeb = null;
  });

  /// The vault and the store do real work outside the test's clock.
  Future<void> wait(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 100 && finder.evaluate().isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(finder, findsWidgets);
  }

  Future<void> pumpStart(WidgetTester tester, {double textScale = 1}) async {
    tester.view
      ..physicalSize = const Size(320, 568)
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(
      WebStart(
        key: UniqueKey(),
        records: boot(),
        settle: ({required brandNew}) async {},
        app: (_) => const Text('The app', textDirection: TextDirection.ltr),
      ),
    );
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pump();
    await tester.tap(finder);
    await tester.pump();
  }

  testWidgets('says once where records are, then opens the app', (
    tester,
  ) async {
    await pumpStart(tester, textScale: 2);
    await wait(tester, find.text('Before you start'));
    await tap(tester, find.text('Start'));
    expect(find.text('The app'), findsOneWidget);

    // A start of its own: futures of the widget's zone never finish in here.
    await tester.runAsync(() async {
      await boot().start();
      await (await SharedPreferences.getInstance()).setString('a', 'b');
    });
    await pumpStart(tester);
    await wait(tester, find.text('The app'));
    expect(find.text('Before you start'), findsNothing);
  });

  testWidgets('an iPhone tab offers the home screen and examples only', (
    tester,
  ) async {
    host.place = const WebPlace(device: WebDevice.iphone, safari: true);
    await pumpStart(tester, textScale: 2);
    await wait(tester, find.text('Put CycleCare on your home screen'));
    expect(find.textContaining('Open the records'), findsNothing);
    await tap(tester, find.text('Just look around'));
    await wait(tester, find.text('The app'));
    expect(host.table.rows, isEmpty);
  });

  testWidgets('a second tab can take over', (tester) async {
    host.taken = true;
    await pumpStart(tester);
    await wait(tester, find.text('Open in another tab'));
    await tap(tester, find.text('Use it here'));
    await wait(tester, find.text('Before you start'));
    host.onLost();
    await wait(tester, find.text('Open in another tab'));
  });

  testWidgets('locked records open with the passphrase or the passkey', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final records = boot();
      await records.start();
      await (await SharedPreferences.getInstance()).setString('a', 'one');
      await records.protect(phrase, passkey: await records.vault.newPasskey());
    });
    await pumpStart(tester, textScale: 2);
    await wait(tester, find.text('Your records are locked'));
    expect(find.text('The app'), findsNothing);

    host.passkeys.cancels = true;
    await tap(tester, find.text('Use Face ID or Touch ID'));
    await wait(tester, find.text('That was not confirmed. Try again.'));

    await tester.enterText(find.byType(TextField), 'something else');
    await tap(tester, find.text('Open'));
    await wait(tester, find.text('That is not your passphrase'));
    await tester.enterText(find.byType(TextField), phrase);
    await tap(tester, find.text('Open'));
    await wait(tester, find.text('The app'));

    host.passkeys.cancels = false;
    await pumpStart(tester);
    await wait(tester, find.text('Your records are locked'));
    await tap(tester, find.text('Use Face ID or Touch ID'));
    await wait(tester, find.text('The app'));
  });

  testWidgets('lost records are not passed off as a new start', (tester) async {
    host.keptBefore = true;
    await pumpStart(tester, textScale: 2);
    await wait(tester, find.text('Your records are gone from this browser'));
    expect(find.text('Nothing has been deleted.'), findsNothing);
    await tap(tester, find.text('Start with an empty app'));
    await tester.pump(const Duration(seconds: 1));
    await tap(tester, find.text('Start empty'));
    await wait(tester, find.text('Before you start'));
  });

  Widget page(Widget child) => ProviderScope(
    child: MaterialApp(
      theme: AppTheme.light(AppPalette.values.first.seed),
      home: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  );

  testWidgets('sets a passphrase, and refuses an easy one', (tester) async {
    late WebRecords records;
    await tester.runAsync(() async {
      records = boot();
      await records.start();
    });
    await tester.pumpWidget(page(WebLockSection(records: records)));
    await tester.pump();
    expect(find.text('Face ID or Touch ID'), findsNothing);
    await tap(tester, find.text('Passphrase'));
    await tester.pumpAndSettle();

    Future<void> enter(String first, String second) async {
      await tester.enterText(find.byKey(const ValueKey('phrase-new')), first);
      await tester.enterText(
        find.byKey(const ValueKey('phrase-repeat')),
        second,
      );
      await tap(tester, find.byKey(const ValueKey('phrase-save')));
    }

    await enter('123456789012', '123456789012');
    await wait(tester, find.text('Too easy to guess. Use a few words.'));
    await enter(phrase, 'purple tram');
    await wait(tester, find.text('This does not match the one above'));
    await enter(phrase, phrase);
    await wait(tester, find.text('On. Needed each time CycleCare starts.'));
    expect(records.vault.protected, isTrue);
    await tester.pumpAndSettle(const Duration(seconds: 5));

    await tester.pump();
    await tap(tester, find.byType(Switch).evaluate().isEmpty
        ? find.bySemanticsLabel('Open the records with Face ID or Touch ID')
        : find.byType(Switch));
    await wait(
      tester,
      find.text('Opens your records. The passphrase still works.'),
    );
    expect(records.vault.hasPasskey, isTrue);
  });

  testWidgets('shows what the browser really promised', (tester) async {
    await tester.runAsync(() => boot().start());
    host.promise = false;
    await tester.pumpWidget(page(const WebKeepingNote()));
    await wait(tester, find.text('This browser may clear your records'));
    host.promise = true;
    await tester.tap(find.text('Ask it to keep them'));
    await wait(tester, find.text('This browser keeps your records'));
  });

  testWidgets('asks for a backup on Today, and can be put off', (tester) async {
    await tester.runAsync(() async {
      await boot().start();
      await (await SharedPreferences.getInstance()).setString(
        'cyclecare.periods.v1',
        '[{"id":"1","startDate":"2026-12-20T00:00:00.000"}]',
      );
    });
    await tester.pumpWidget(page(const WebBackupCard()));
    await wait(tester, find.text('Your records are only in this browser'));
    expect(find.text('Save a backup'), findsOneWidget);
    await tester.tap(find.byTooltip('Remind me in a few days'));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.text('Your records are only in this browser'), findsNothing);
  });
}
