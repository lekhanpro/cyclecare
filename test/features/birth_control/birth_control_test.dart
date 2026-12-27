import 'dart:convert';

import 'package:cyclecare/core/utils/calendar_day.dart';
import 'package:cyclecare/features/birth_control/application/birth_control_controller.dart';
import 'package:cyclecare/features/birth_control/application/method_schedule_controller.dart';
import 'package:cyclecare/features/birth_control/birth_control_screen.dart';
import 'package:cyclecare/features/birth_control/domain/birth_control_method.dart';
import 'package:cyclecare/features/birth_control/domain/method_schedule.dart';
import 'package:cyclecare/features/birth_control/domain/pharmacist_facts.dart';
import 'package:cyclecare/core/providers/today_provider.dart';
import 'package:cyclecare/widgets/widgets.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../pregnancy/fakes.dart';

void main() {
  group('pack', () {
    test('position survives every clock change', () {
      final start = DateTime(2026, 1, 5);
      final pack = PillPackSettings(packStart: start);
      for (var i = 0; i < 400; i++) {
        final day = addCalendarDays(start, i);
        expect(pack.dayOfPack(day), i % 28 + 1, reason: '$day');
        expect(pack.packStartFor(day), addCalendarDays(start, i ~/ 28 * 28));
        expect(pack.weekOfPack(day), i % 28 ~/ 7 + 1);
      }
      expect(pack.isBreakDay(21), isFalse);
      expect(pack.isBreakDay(22), isTrue);
    });

    test('runs of taken days are not cut by a clock change', () {
      final checkIns = {
        for (var i = 0; i < 40; i++)
          bcDateKey(addCalendarDays(DateTime(2026, 3, 1), i)): true,
      };
      final stats = AdherenceStats.from(checkIns, today: DateTime(2026, 4, 9));
      expect(stats.longestStreak, 40);
      expect(stats.currentStreak, 40);
    });

    test('a break day is neither kept nor missed', () {
      final today = DateTime(2026, 6, 28);
      final stats = AdherenceStats.from(
        {bcDateKey(today): false, bcDateKey(DateTime(2026, 6, 27)): true},
        today: today,
        isBreakDay: (d) => d == today,
      );
      expect(stats.missedInWindow, 0);
      expect(stats.takenInWindow, 1);
    });
  });

  group('schedule', () {
    MethodSchedule make(
      BirthControlMethod method,
      MethodInterval interval, {
      bool withBreak = true,
    }) => MethodSchedule(
      method: method,
      start: DateTime(2026, 3, 2),
      interval: interval,
      withBreak: withBreak,
    );

    test('a patch cycle is change, change, off, new', () {
      var s = make(BirthControlMethod.patch, const MethodInterval.weeks(1));
      final seen = <(DateTime, MethodAction)>[];
      for (var i = 0; i < 4; i++) {
        final next = s.next;
        seen.add((next.date, next.action));
        s = s.markDone(next.date);
      }
      expect(seen, [
        (DateTime(2026, 3, 9), MethodAction.change),
        (DateTime(2026, 3, 16), MethodAction.change),
        (DateTime(2026, 3, 23), MethodAction.remove),
        (DateTime(2026, 3, 30), MethodAction.apply),
      ]);
      expect(s.start, DateTime(2026, 3, 30));
      expect(s.next.date, DateTime(2026, 4, 6));
      expect(s.history, hasLength(4));
    });

    test('ring, injection and long-acting dates', () {
      final ring = make(BirthControlMethod.ring, const MethodInterval.weeks(3));
      expect(ring.next.date, DateTime(2026, 3, 23));
      expect(
        ring.markDone(DateTime(2026, 3, 23)).next.date,
        DateTime(2026, 3, 30),
      );
      final injection = make(
        BirthControlMethod.injection,
        const MethodInterval.weeks(13),
      );
      expect(injection.next.date, DateTime(2026, 6, 1));
      // A late injection moves everything after it.
      expect(
        injection.markDone(DateTime(2026, 6, 5)).next.date,
        DateTime(2026, 9, 4),
      );
      expect(
        make(
          BirthControlMethod.copperIud,
          const MethodInterval.years(10),
        ).next.date,
        DateTime(2036, 3, 2),
      );
      expect(
        const MethodInterval.years(3).after(DateTime(2028, 2, 29)),
        DateTime(2031, 2, 28),
      );
    });

    test('a past date stays due until it is marked done', () {
      final s = make(BirthControlMethod.patch, const MethodInterval.weeks(1));
      expect(s.next.date, DateTime(2026, 3, 9));
      final caught = s.caughtUpTo(DateTime(2026, 4, 10));
      expect(caught.start, DateTime(2026, 3, 30));
      expect(caught.next.date, DateTime(2026, 4, 13));
    });

    test('saves per method, reminds ahead, and undoes', () async {
      seed(extra: {'cc.bc.method': 'implant'});
      final world = TestWorld(DateTime(2026, 3, 2, 12));
      final c = world.container();
      final notifier = c.read(methodSchedulesProvider.notifier);
      final implant = make(
        BirthControlMethod.implant,
        const MethodInterval.years(3),
      ).copyWith(remind: true);
      expect(await notifier.save(implant), isTrue);
      expect(world.reminders.scheduled.values, [
        DateTime(2029, 1, 31, 9),
        DateTime(2029, 3, 2, 9),
      ]);
      world.now = DateTime(2029, 3, 1, 12);
      c.read(todayProvider.notifier).refresh();
      final before = await notifier.markDone(BirthControlMethod.implant);
      expect(
        c
            .read(methodSchedulesProvider)
            .requireValue[BirthControlMethod.implant]!
            .next
            .date,
        DateTime(2032, 3, 1),
      );
      await notifier.save(before!);
      final reopened = await world.container().read(
        methodSchedulesProvider.future,
      );
      expect(
        jsonEncode(reopened[BirthControlMethod.implant]!.toJson()),
        jsonEncode(implant.toJson()),
      );
      // Another method must not keep this one's alarms.
      await c
          .read(birthControlProvider.notifier)
          .setMethod(BirthControlMethod.condom);
      expect(world.reminders.scheduled, isEmpty);
    });
  });

  test('taken today clears at midnight without reopening the app', () async {
    seed(extra: {'cc.bc.method': 'pill'});
    final world = TestWorld(DateTime(2026, 6, 10, 21));
    final c = world.container()..listen(birthControlProvider, (_, __) {});
    await c.read(birthControlProvider.future);
    await c
        .read(birthControlProvider.notifier)
        .recordDay(DateTime(2026, 6, 10), CheckInStatus.taken);
    expect(c.read(birthControlProvider).requireValue.takenToday, isTrue);

    world.now = DateTime(2026, 6, 11, 0, 1);
    c.read(todayProvider.notifier).refresh();
    expect((await c.read(birthControlProvider.future)).takenToday, isFalse);
  });

  test('pharmacist facts state the record and no instruction', () {
    final today = DateTime(2026, 6, 10);
    final facts = pharmacistFacts(
      method: BirthControlMethod.pill,
      pack: PillPackSettings(packStart: DateTime(2026, 6, 1)),
      checkIns: {
        bcDateKey(DateTime(2026, 6, 7)): true,
        bcDateKey(DateTime(2026, 6, 8)): false,
      },
      today: today,
      formatDate: bcDateKey,
    );
    final text = facts.map((f) => '${f.$1}: ${f.$2}').join('\n');
    expect(text, contains('Day 10 of 28, week 2 of the pack'));
    expect(text, contains('2026-06-07 (3 days ago)'));
    expect(text, contains('1 marked missed, 5 not recorded'));
    expect(text.toLowerCase(), isNot(contains('take ')));
  });

  for (final (method, key) in [('pill', 'today'), ('patch', 'schedule')]) {
    testWidgets('$method screen fits 320 px at 200% text ($key)', (
      tester,
    ) async {
      seed(
        extra: {
          'cc.bc.method': method,
          PillPackNotifier.startKey: '2026-06-01T00:00:00.000',
          MethodSchedulesNotifier.storageKey: jsonEncode({
            'version': 1,
            'methods': {
              'patch': MethodSchedule(
                method: BirthControlMethod.patch,
                start: DateTime(2026, 6, 1),
                interval: const MethodInterval.weeks(1),
                history: [DateTime(2026, 6, 1)],
              ).toJson(),
            },
          }),
        },
      );
      final c = TestWorld(DateTime(2026, 6, 10, 9)).container();
      await pumpScreen(
        tester,
        c,
        const BirthControlScreen(),
        scale: 2,
        size: const Size(320, 900),
      );
      await scrollThrough(tester);
    });
  }

  testWidgets('taken today, then undo; a day is edited from the pack', (
    tester,
  ) async {
    seed(
      extra: {
        'cc.bc.method': 'pill',
        PillPackNotifier.startKey: '2026-06-01T00:00:00.000',
      },
    );
    final c = TestWorld(DateTime(2026, 6, 10, 9)).container();
    await pumpScreen(tester, c, const BirthControlScreen());
    expect(find.text('Today’s pill'), findsOneWidget);
    await tapOn(tester, find.text('Taken today'));
    expect(find.text('Undo'), findsOneWidget);
    await tapOn(tester, find.text('Undo'));
    expect(find.text('Today’s pill'), findsOneWidget);

    // The month is open; a day is changed on the same card.
    bool? on(int day) =>
        c.read(birthControlCheckInsProvider)[bcDateKey(DateTime(2026, 6, day))];
    await tapOn(
      tester,
      find.bySemanticsLabel(RegExp('Jun 9, day 9 of the pack, not recorded')),
    );
    await tapOn(tester, find.text('Missed').last);
    expect(on(9), isFalse);
    expect(find.text('Undo'), findsNothing, reason: 'today is untouched');
    await tapOn(tester, find.text('Taken').last);
    expect(on(9), isTrue);
    // The same tap again takes it back.
    await tapOn(tester, find.text('Taken').last);
    expect(on(9), isNull);
    await tapOn(tester, find.text('Missed').last);
    // Days to come cannot be marked.
    await tapOn(tester, find.bySemanticsLabel(RegExp('Jun 11.*to come')));
    expect(find.text('Tue, Jun 9'), findsOneWidget);

    await tapOn(tester, find.byKey(const ValueKey('missed-dose')));
    expect(find.textContaining('Read the leaflet'), findsOneWidget);
    expect(find.textContaining('week 2 of the pack'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an earlier month is a swipe or an arrow away', (tester) async {
    seed(
      extra: {
        'cc.bc.method': 'pill',
        BirthControlCheckInsNotifier.storageKey: jsonEncode({
          '2026-05-20': true,
        }),
      },
    );
    final c = TestWorld(DateTime(2026, 6, 10, 9)).container();
    await pumpScreen(tester, c, const BirthControlScreen());
    expect(find.text('June 2026'), findsOneWidget);
    await tapOn(tester, find.byTooltip('Previous month'));
    expect(find.text('May 2026'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('May 20, taken')), findsOneWidget);
    // Nothing is chosen in this month yet, so nothing can be recorded.
    expect(find.text('Tap a day to change it'), findsOneWidget);
    expect(find.widgetWithText(ItemPill, 'Missed').hitTestable(), findsNothing);
    await tapOn(tester, find.bySemanticsLabel(RegExp('May 20, taken')));
    await tapOn(tester, find.text('Missed').last);
    expect(c.read(birthControlCheckInsProvider), {'2026-05-20': false});
    await tester.fling(
      find.bySemanticsLabel(RegExp('May 13')),
      const Offset(-250, 0),
      1200,
    );
    await tester.pumpAndSettle();
    expect(find.text('June 2026'), findsOneWidget);
    expect(find.byTooltip('Next month'), findsOneWidget);
  });

  testWidgets('with no method the methods are the page', (tester) async {
    seed();
    final c = TestWorld(DateTime(2026, 6, 10, 9)).container();
    await pumpScreen(tester, c, const BirthControlScreen());
    for (final method in BirthControlMethod.values) {
      if (method == BirthControlMethod.none) continue;
      expect(find.text(method.label), findsOneWidget);
    }
    await tapOn(tester, find.byKey(const ValueKey('method-progestinPill')));
    expect(
      c.read(birthControlProvider).requireValue.method,
      BirthControlMethod.progestinPill,
    );
    expect(c.read(pillPackProvider).layout, PillPackLayout.continuous);
    // What it is, without opening anything.
    expect(find.text(BirthControlMethod.progestinPill.summary), findsOneWidget);
    await tapOn(tester, find.text('Change method'));
    await tapOn(tester, find.text('Stop tracking a method'));
    expect(find.text('What do you use?'), findsOneWidget);
  });
}
