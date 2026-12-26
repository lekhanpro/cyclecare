import 'package:cyclecare/core/providers/today_provider.dart';
import 'package:cyclecare/core/services/notification_service.dart';
import 'package:cyclecare/features/health/domain/urgent_advice.dart';
import 'package:cyclecare/features/period_care/application/period_products_controller.dart';
import 'package:cyclecare/features/period_care/domain/heaviness.dart';
import 'package:cyclecare/features/reminders/application/reminders_controller.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../unit/reminder_scheduling_test.dart' show FakeNotificationGateway;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final noon = DateTime(2026, 11, 2, 12);
  var next = 0;

  ProductWear wear(
    DateTime on, {
    int minutes = 60,
    PeriodProduct product = PeriodProduct.pad,
    Fullness? fullness = Fullness.full,
    bool leaked = false,
    ClotSize? clots,
    bool faint = false,
    int? ml,
  }) => ProductWear(
    id: '${next++}',
    product: product,
    on: on,
    off: on.add(Duration(minutes: minutes)),
    fullness: fullness,
    leaked: leaked,
    clots: clots,
    faint: faint,
    ml: ml,
  );

  test('no reminder can be chosen past the limit of a product', () {
    expect(PeriodProduct.tampon.limit, 8);
    for (final product in PeriodProduct.values) {
      expect(product.hours, contains(product.usual));
      expect(
        product.hours.every((h) => h <= (product.limit ?? 24)),
        isTrue,
        reason: product.name,
      );
    }
  });

  group('what is worn', () {
    test('a tampon counts until it is out, a pad does not', () {
      ProductWear worn(PeriodProduct product) => ProductWear(
        id: 'a',
        product: product,
        on: noon.subtract(const Duration(days: 3)),
      );
      expect(wornNow([worn(PeriodProduct.tampon)], noon), isNotNull);
      expect(worn(PeriodProduct.tampon).isOverdue(noon), isTrue);
      expect(wornNow([worn(PeriodProduct.pad)], noon), isNull);
      expect(
        wornNow([worn(PeriodProduct.tampon).copyWith(gone: true)], noon),
        isNull,
      );
    });

    test('survives storage, and a row without a product is refused', () {
      final full = wear(
        noon,
        product: PeriodProduct.cup,
        leaked: true,
        clots: ClotSize.large,
        faint: true,
        ml: 25,
      );
      expect(ProductWear.fromJson(full.toJson())!.toJson(), full.toJson());
      expect(ProductWear.fromJson({'id': 'x', 'product': 'sponge'}), isNull);
    });
  });

  group('urgent advice', () {
    test('two soaked in a row, an hour each', () {
      final first = wear(noon.subtract(const Duration(hours: 2)));
      final second = wear(noon.subtract(const Duration(hours: 1)));
      expect(
        urgentAdviceForWears([second, first], noon)?.reason,
        UrgentReason.heavyBleeding,
      );
      expect(urgentAdviceForWears([second], noon), isNull);
      expect(
        urgentAdviceForWears([second, first], noon, pregnant: true)?.reason,
        UrgentReason.pregnancy,
      );
      // Two days later it is history, not an alarm.
      expect(
        urgentAdviceForWears([
          second,
          first,
        ], noon.add(const Duration(days: 2))),
        isNull,
      );
    });

    test('soaked over three hours each, or not said, is none', () {
      final slow = [
        wear(noon.subtract(const Duration(hours: 3)), minutes: 180),
        wear(noon.subtract(const Duration(hours: 6)), minutes: 180),
      ];
      expect(urgentAdviceForWears(slow, noon), isNull);
      final unsaid = [
        wear(noon.subtract(const Duration(hours: 1)), fullness: null),
        wear(noon.subtract(const Duration(hours: 2)), fullness: null),
      ];
      expect(urgentAdviceForWears(unsaid, noon), isNull);
    });

    test('feeling faint is enough by itself', () {
      final light = wear(
        noon.subtract(const Duration(hours: 1)),
        fullness: Fullness.light,
        faint: true,
      );
      expect(
        urgentAdviceForWears([light], noon)?.reason,
        UrgentReason.heavyBleeding,
      );
    });
  });

  group('how heavy', () {
    test('adds up by the published points', () {
      final sum = Heaviness.of([
        wear(noon, minutes: 240), // 20
        wear(noon, minutes: 240, product: PeriodProduct.tampon), // 10
        wear(noon, fullness: Fullness.half), // 5
        wear(noon, fullness: Fullness.light, clots: ClotSize.small), // 1 + 1
        wear(
          noon,
          fullness: Fullness.light,
          leaked: true,
          clots: ClotSize.large,
        ), // 1 + 5 + 5
      ]);
      expect(sum.points, 48);
      expect(sum.tellDoctor, isFalse);
    });

    test('says so at 100, and lists the other signs', () {
      final sum = Heaviness.of([
        for (var i = 0; i < 5; i++) wear(noon, minutes: 240),
        wear(noon, fullness: null, leaked: true),
      ], days: 9);
      expect(sum.points, 105);
      expect(sum.tellDoctor, isTrue);
      expect(sum.otherSigns, hasLength(2));
      expect(sum.gaps, contains('1 of 6'));
    });

    test('soaking through within two hours is enough without the number', () {
      final sum = Heaviness.of([wear(noon), wear(noon, minutes: 110)]);
      expect(sum.points, lessThan(chartLine));
      expect(sum.reasons.single, contains('within 2 hours'));
    });

    test('a cup is read in millilitres and never on the chart', () {
      final cups = [
        for (var i = 0; i < 4; i++)
          wear(noon, minutes: 480, product: PeriodProduct.cup, ml: 20),
      ];
      final sum = Heaviness.of(cups);
      expect(sum.points, isNull);
      expect(sum.ml, 80);
      expect(sum.tellDoctor, isTrue);
    });

    test('nothing judged is no number, not zero', () {
      expect(Heaviness.of([wear(noon, fullness: null)]).points, isNull);
    });

    test('only finished periods, with the morning after', () {
      final start = DateTime(2026, 11, 2);
      CycleEvent period({DateTime? end}) =>
          CycleEvent(id: 'p', startDate: start, endDate: end);
      final wears = [
        wear(DateTime(2026, 11, 6, 23), minutes: 480),
        wear(DateTime(2026, 11, 20, 12)),
      ];
      final today = DateTime(2026, 11, 25);
      final done = finishedPeriods(
        [period(end: DateTime(2026, 11, 6))],
        wears,
        today: today,
      );
      expect(done.single.heaviness.changes, 1);
      expect(done.single.heaviness.days, 5);
      expect(finishedPeriods([period()], wears, today: today), isEmpty);
    });
  });

  group('the store', () {
    late DateTime now;
    late FakeNotificationGateway gateway;
    late ProviderContainer container;

    ProviderContainer open() {
      final made = ProviderContainer(
        overrides: [
          clockProvider.overrideWithValue(() => now),
          notificationServiceProvider.overrideWithValue(
            NotificationService(gateway: gateway, clock: () => now),
          ),
        ],
      );
      addTearDown(made.dispose);
      return made;
    }

    PeriodProductsNotifier notifier() =>
        container.read(periodProductsProvider.notifier);
    Future<PeriodProductsState> state() =>
        container.read(periodProductsProvider.future);

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      now = noon;
      gateway = FakeNotificationGateway();
      container = open();
    });

    test('one tap ends one and begins the next', () async {
      await notifier().choose(PeriodProduct.tampon, 'Super');
      await notifier().change();
      now = now.add(const Duration(hours: 3));
      await notifier().change();
      var data = await state();
      expect(data.wears, hasLength(2));
      expect(data.wears.first.isWorn, isTrue);
      expect(data.wears.last.off, now);
      expect(data.wears.first.size, 'Super');

      await notifier().takeOff();
      container = open();
      data = await state();
      expect(wornNow(data.wears, now), isNull);
      expect(data.lastEnded, isNotNull);
    });

    test('two quick taps are both kept', () async {
      await Future.wait([
        notifier().change((product: PeriodProduct.pad, size: null)),
        notifier().change((product: PeriodProduct.tampon, size: null)),
      ]);
      expect((await state()).wears, hasLength(2));
    });

    test('a row from a newer version is kept as it was', () async {
      SharedPreferences.setMockInitialValues({
        PeriodProductsNotifier.storageKey:
            '{"version":1,"wears":[{"id":"n","product":"sponge","on":"2026-11-01"}]}',
      });
      container = open();
      await notifier().change((product: PeriodProduct.pad, size: null));
      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getString(PeriodProductsNotifier.storageKey),
        contains('sponge'),
      );
    });

    test('the reminder is private, follows each change and stops', () async {
      expect(await notifier().setRemind(true), isTrue);
      expect(gateway.scheduled, isEmpty);
      await notifier().change((product: PeriodProduct.tampon, size: null));
      final notice = gateway.scheduled.last;
      expect(notice.when, now.add(const Duration(hours: 6)));
      expect(notice.title, discreetTitle);
      expect(notice.body, discreetBody);
      expect(notice.payload?.launchUri, 'cyclecare://period-products');

      await notifier().setHours(PeriodProduct.tampon, 8);
      expect(gateway.scheduled.last.when, now.add(const Duration(hours: 8)));

      await notifier().takeOff();
      expect(gateway.cancelled, contains(notice.id));
    });

    test('the product is named only with full text', () async {
      final service = container.read(notificationServiceProvider);
      await service.saveSettings(
        const ReminderSettings(privacy: ReminderPrivacy.full),
      );
      await notifier().setRemind(true);
      await notifier().change((product: PeriodProduct.cup, size: null));
      expect(gateway.scheduled.last.title, 'Time to change your cup');
    });

    test('switched off after a restart, the waiting notice goes', () async {
      await notifier().setRemind(true);
      await notifier().change((product: PeriodProduct.pad, size: null));
      container = open();
      gateway.cancelled.clear();
      await notifier().setRemind(false);
      expect(gateway.cancelled, isNotEmpty);
    });

    test('it stays off when the phone does not allow notices', () async {
      gateway.enabled = false;
      expect(await notifier().setRemind(true), isFalse);
      expect((await state()).remind, isFalse);
    });

    test('a phone that refuses the notice still keeps the record', () async {
      await notifier().setRemind(true);
      gateway.rejectSchedule = true;
      await notifier().change((product: PeriodProduct.pad, size: null));
      expect((await state()).wears, hasLength(1));
    });
  });
}
