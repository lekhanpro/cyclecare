import 'package:cyclecare/core/services/notification_access.dart';
import 'package:cyclecare/core/services/notification_service.dart';
import 'package:cyclecare/core/theme/app_theme.dart';
import 'package:cyclecare/features/reminders/application/reminders_controller.dart';
import 'package:cyclecare/features/reminders/reminders_screen.dart';
import 'package:cyclecare/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../unit/reminder_scheduling_test.dart' show FakeNotificationGateway;

class _FailingSaveService extends NotificationService {
  _FailingSaveService(FakeNotificationGateway gateway)
    : super(gateway: gateway);
  bool failNext = true;
  @override
  Future<ReminderScheduleReport> saveReminders(
    List<Reminder> reminders, {
    ReminderFacts facts = const ReminderFacts(),
  }) async {
    if (failNext) {
      failNext = false;
      throw StateError('disk unavailable');
    }
    return super.saveReminders(reminders, facts: facts);
  }
}

Widget _app(NotificationService service, {double scale = 1}) => ProviderScope(
  overrides: [notificationServiceProvider.overrideWithValue(service)],
  child: MaterialApp(
    theme: AppTheme.light(const Color(0xff79516a)),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(scale), disableAnimations: true),
      child: child!,
    ),
    home: const RemindersScreen(),
  ),
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets(
    'permission recovery is contextual and fits narrow large-text screens',
    (tester) async {
      tester.view.physicalSize = const Size(320, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final gateway = FakeNotificationGateway()..enabled = false;
      await tester.pumpWidget(
        _app(NotificationService(gateway: gateway), scale: 2),
      );
      await tester.pumpAndSettle();
      expect(gateway.permissionRequests, 0);
      await tester.scrollUntilVisible(
        find.text('Allow notifications'),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Allow notifications'));
      await tester.pumpAndSettle();
      expect(gateway.permissionRequests, 1);
      expect(find.text('Notifications are blocked'), findsOneWidget);
      expect(find.text('Open phone settings'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('failed toggle preserves state and offers retry', (tester) async {
    tester.view.physicalSize = const Size(700, 2500);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final service = _FailingSaveService(FakeNotificationGateway());
    await tester.pumpWidget(_app(service));
    await tester.pumpAndSettle();
    expect(
      tester.widget<AppToggle>(find.byType(AppToggle).first).value,
      isTrue,
    );
    await tester.tap(find.byType(AppToggle).first);
    await tester.pumpAndSettle();
    expect(
      tester.widget<AppToggle>(find.byType(AppToggle).first).value,
      isTrue,
    );
    expect(find.text('Change not saved'), findsOneWidget);
    await tester.tap(find.text('Retry change'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<AppToggle>(find.byType(AppToggle).first).value,
      isFalse,
    );
    expect(find.text('Change not saved'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(text).first);
    await tester.pumpAndSettle();
  }

  void tall(WidgetTester tester) {
    tester.view.physicalSize = const Size(700, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  AppToggle toggle(WidgetTester tester, String name) =>
      tester.widget<AppToggle>(
        find.byWidgetPredicate(
          (w) => w is AppToggle && w.semanticLabel == name,
        ),
      );

  Finder toggleOf(String name) =>
      find.byWidgetPredicate((w) => w is AppToggle && w.semanticLabel == name);

  Finder offer(String name) =>
      find.byWidgetPredicate((w) => w is ItemPill && w.label == name);

  /// Off is a pill, on is a row with a switch.
  Future<void> flip(WidgetTester tester, String name) async {
    final target = toggleOf(name).evaluate().isEmpty
        ? offer(name)
        : toggleOf(name);
    await tester.ensureVisible(target);
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<Reminder> saved(NotificationService service, String id) async =>
      (await service.loadReminders()).firstWhere((r) => r.id == id);

  testWidgets('switching a reminder on asks the phone first', (tester) async {
    tall(tester);
    final gateway = FakeNotificationGateway()
      ..enabled = false
      ..grantOnRequest = true;
    final service = NotificationService(gateway: gateway);
    await tester.pumpWidget(_app(service));
    await tester.pumpAndSettle();
    expect(
      toggle(tester, 'Period coming up').value,
      isFalse,
      reason: 'on by default, but the phone has not agreed yet',
    );
    expect(gateway.permissionRequests, 0);
    await flip(tester, 'Daily check-in');
    expect(gateway.permissionRequests, 1);
    expect(toggle(tester, 'Daily check-in').value, isTrue);
    expect(gateway.scheduled, isNotEmpty);
  });

  testWidgets('a refusal never leaves a reminder looking on', (tester) async {
    tall(tester);
    final gateway = FakeNotificationGateway()..enabled = false;
    final service = NotificationService(gateway: gateway);
    await tester.pumpWidget(_app(service));
    await tester.pumpAndSettle();
    await flip(tester, 'Daily check-in');
    expect(find.text('Notifications are blocked'), findsWidgets);
    await tapText(tester, 'Not now');
    expect(toggleOf('Daily check-in'), findsNothing);
    expect(offer('Daily check-in'), findsOneWidget);
    expect(
      (await saved(service, 'daily_log_reminder_default')).enabled,
      isFalse,
    );
    expect(gateway.scheduled, isEmpty);
  });

  testWidgets('exact timing is offered for the pill only', (tester) async {
    tall(tester);
    final gateway = FakeNotificationGateway()..exact = false;
    await tester.pumpWidget(_app(NotificationService(gateway: gateway)));
    await tester.pumpAndSettle();
    await flip(tester, 'Daily check-in');
    expect(find.text('Allow exact time'), findsNothing);
    await flip(tester, 'Pill');
    await tapText(tester, 'Allow exact time');
    expect(gateway.exactRequests, 1);
  });

  testWidgets('a patch asks for its first day before it turns on', (
    tester,
  ) async {
    tall(tester);
    final service = NotificationService(gateway: FakeNotificationGateway());
    await tester.pumpWidget(_app(service));
    await tester.pumpAndSettle();
    await flip(tester, 'Patch change');
    await tapText(tester, 'Turn on');
    expect(find.text('Choose a date first.'), findsOneWidget);
    await tapText(tester, 'First patch of this set');
    await tapText(tester, 'OK');
    await tapText(tester, 'Turn on');
    expect(toggle(tester, 'Patch change').value, isTrue);
    expect((await saved(service, 'patch_default')).startDate, isNotNull);
  });

  testWidgets('a medicine can be added, edited and removed', (tester) async {
    tall(tester);
    final gateway = FakeNotificationGateway();
    final service = NotificationService(gateway: gateway);
    await tester.pumpWidget(_app(service));
    await tester.pumpAndSettle();
    await tapText(tester, 'Add a medicine');
    await tapText(tester, 'Add medicine');
    expect(find.text('Give the medicine a name.'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Iron');
    await tapText(tester, 'Add medicine');
    expect(toggle(tester, 'Iron').value, isTrue);
    final request = gateway.scheduled.lastWhere((r) => r.doneLabel != null);
    expect(request.title, isNot(contains('Iron')), reason: 'lock screen');

    await tapText(tester, 'Iron');
    await tester.enterText(find.byType(TextField).first, 'Iron, half');
    await tapText(tester, 'Save');
    expect(find.text('Iron, half'), findsOneWidget);
    await tapText(tester, 'Iron, half');
    await tapText(tester, 'Remove medicine');
    expect(toggleOf('Iron, half'), findsNothing);
    await tapText(tester, 'Undo');
    expect(toggle(tester, 'Iron, half').value, isTrue);
  });

  testWidgets('your own reminder is a title and a message', (tester) async {
    tall(tester);
    final gateway = FakeNotificationGateway();
    await tester.pumpWidget(_app(NotificationService(gateway: gateway)));
    await tester.pumpAndSettle();
    await tapText(tester, 'Add your own');
    await tapText(tester, 'Add reminder');
    expect(find.text('Give the reminder a name.'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Stretch');
    await tapText(tester, 'Add reminder');
    expect(toggle(tester, 'Stretch').value, isTrue);
    expect(gateway.scheduled.last.title, 'Stretch');
    // Off again it is still theirs, so it stays a row.
    await flip(tester, 'Stretch');
    expect(toggle(tester, 'Stretch').value, isFalse);
    await tapText(tester, 'Stretch');
    await tapText(tester, 'Delete reminder');
    await tapText(tester, 'Delete');
    expect(find.text('Stretch'), findsNothing);
  });

  testWidgets('the time on a row opens the picker and is saved', (
    tester,
  ) async {
    tall(tester);
    final gateway = FakeNotificationGateway();
    final service = NotificationService(gateway: gateway);
    await tester.pumpWidget(_app(service));
    await tester.pumpAndSettle();
    final pill = find.byKey(const ValueKey('time-daily_log_reminder_default'));
    expect(pill, findsNothing, reason: 'off has no time to change');
    await flip(tester, 'Daily check-in');
    expect(find.descendant(of: pill, matching: find.text('8:00 PM')), findsOne);
    await tester.ensureVisible(pill);
    await tester.tap(pill);
    await tester.pumpAndSettle();
    expect(find.byType(TimePickerDialog), findsOneWidget);
    await tapText(tester, 'AM');
    await tapText(tester, 'OK');
    expect(find.descendant(of: pill, matching: find.text('8:00 AM')), findsOne);
    expect((await saved(service, 'daily_log_reminder_default')).hour, 8);
    expect(gateway.scheduled.last.when.hour, 8);
  });

  testWidgets('what is off is offered in pills, not as a list of switches', (
    tester,
  ) async {
    tall(tester);
    await tester.pumpWidget(
      _app(NotificationService(gateway: FakeNotificationGateway())),
    );
    await tester.pumpAndSettle();
    // Only the period reminder is on; quiet hours have the other switch.
    expect(toggleOf('Period coming up'), findsOneWidget);
    for (final r in builtInReminders) {
      if (r.enabled) continue;
      expect(offer(r.name), findsOneWidget, reason: r.name);
      expect(toggleOf(r.name), findsNothing, reason: r.name);
    }
  });

  testWidgets('built-in text can be replaced with your own', (tester) async {
    tall(tester);
    final gateway = FakeNotificationGateway();
    await tester.pumpWidget(_app(NotificationService(gateway: gateway)));
    await tester.pumpAndSettle();
    await flip(tester, 'Pill');
    await tapText(tester, 'Pill');
    await tapText(tester, 'Use my own words');
    await tester.enterText(find.byType(TextField).first, 'Vitamins');
    await tapText(tester, 'Save');
    expect(gateway.scheduled.last.title, 'Vitamins');
  });

  testWidgets('lock-screen wording and quiet hours take effect', (
    tester,
  ) async {
    tall(tester);
    final gateway = FakeNotificationGateway();
    final service = NotificationService(gateway: gateway);
    await tester.pumpWidget(_app(service));
    await tester.pumpAndSettle();
    await flip(tester, 'Pill');
    expect(gateway.scheduled.last.title, discreetTitle);
    await tapText(tester, 'Full text');
    expect(gateway.scheduled.last.title, 'Pill time');
    expect(gateway.scheduled.last.privacy, ReminderPrivacy.full);
    await tapText(tester, 'Hidden');
    expect(gateway.scheduled.last.privacy, ReminderPrivacy.hidden);
    expect(gateway.scheduled.last.title, discreetTitle);
    await tapText(tester, 'Quiet hours');
    expect((await service.loadSettings()).quietHours, isTrue);
    expect(find.text('Until'), findsOneWidget);
  });

  testWidgets('a paused life stage says why, next to every cycle reminder', (
    tester,
  ) async {
    tall(tester);
    SharedPreferences.setMockInitialValues({'cc.predict_periods': false});
    await tester.pumpWidget(
      _app(NotificationService(gateway: FakeNotificationGateway())),
    );
    await tester.pumpAndSettle();
    // Once as the notice, once under the one cycle reminder that is on.
    expect(find.text('You turned period predictions off.'), findsNWidgets(2));
  });

  testWidgets('the screen and its editor fit a small phone at 200% text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _app(NotificationService(gateway: FakeNotificationGateway()), scale: 2),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    Future<void> tapMiddle(Finder finder) async {
      await tester.scrollUntilVisible(
        finder,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      // Clear of the glass bar at the top.
      await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    await tapMiddle(offer('Water'));
    expect(toggle(tester, 'Water').value, isTrue);
    expect(tester.takeException(), isNull);
    await tapMiddle(find.text('Water'));
    expect(find.text('How often'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('test feedback reports system acceptance', (tester) async {
    tall(tester);
    final gateway = FakeNotificationGateway();
    await tester.pumpWidget(_app(NotificationService(gateway: gateway)));
    await tester.pumpAndSettle();
    await tapText(tester, 'Send a test');
    expect(find.textContaining('Test sent.'), findsOneWidget);
    expect(gateway.testRequests, 1);
    expect(tester.takeException(), isNull);
  });
}
