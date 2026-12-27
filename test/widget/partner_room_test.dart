// The room as a widget: what runs, what sleeps, and what stands in without art.
import 'package:cyclecare/core/providers/today_provider.dart';
import 'package:cyclecare/core/theme/app_motion.dart';
import 'package:cyclecare/core/theme/glass_quality.dart';
import 'package:cyclecare/features/partner/domain/partner_share_code.dart';
import 'package:cyclecare/features/partner/partner_today.dart';
import 'package:cyclecare/features/partner/room/room_art.dart';
import 'package:cyclecare/features/partner/room/room_life.dart';
import 'package:cyclecare/features/partner/room/room_painters.dart';
import 'package:cyclecare/features/partner/room/room_picture.dart';
import 'package:cyclecare/features/partner/room/room_things.dart';
import 'package:cyclecare/features/partner/room/room_view.dart';
import 'package:cyclecare/features/pet/presentation/baked_scenery.dart';
import 'package:cyclecare/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/partner_app.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    RoomArt.pin();
  });

  Widget room({bool reduced = false, GlassTier tier = GlassTier.refractive}) =>
      MaterialApp(
        home: MotionScope(
          reduced: reduced,
          child: GlassPreferences(
            reduceTransparency: false,
            tier: tier,
            child: const Scaffold(
              body: RoomLife(child: Center(child: RoomFlameView())),
            ),
          ),
        ),
      );

  RoomClock clock(WidgetTester tester) =>
      RoomLife.of(tester.element(find.byType(RoomFlameView)));

  testWidgets('it moves for a few seconds, sleeps, and wakes to a touch', (
    tester,
  ) async {
    await tester.pumpWidget(room());
    await tester.pump(const Duration(milliseconds: 100));
    expect(clock(tester).ticking, isTrue);
    // It ends by itself, so this settles.
    await tester.pumpAndSettle(const Duration(milliseconds: 100));
    expect(clock(tester).ticking, isFalse);
    expect(tester.binding.hasScheduledFrame, isFalse);

    await tester.tapAt(const Offset(40, 40));
    await tester.pump(const Duration(milliseconds: 100));
    expect(clock(tester).ticking, isTrue);

    // Another page on top stops it at once, and the background does too.
    tester
        .state<NavigatorState>(find.byType(Navigator))
        .push(MaterialPageRoute<void>(builder: (_) => const Text('over')));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(
      RoomLife.of(
        tester.element(find.byType(RoomFlameView, skipOffstage: false)),
      ).ticking,
      isFalse,
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('it never moves under reduced motion or on a slow phone', (
    tester,
  ) async {
    for (final app in [room(reduced: true), room(tier: GlassTier.painted)]) {
      await tester.pumpWidget(app);
      await tester.pump(const Duration(milliseconds: 50));
      expect(clock(tester).ticking, isFalse);
      await tester.tapAt(const Offset(40, 40));
      await tester.pump(const Duration(milliseconds: 50));
      expect(clock(tester).ticking, isFalse);
      await tester.pumpWidget(const SizedBox());
    }
  });

  Future<void> today(
    WidgetTester tester, {
    PartnerNews news = PartnerNews.quiet,
    PartnerSnapshot? snapshot,
    Size size = const Size(412, 2600),
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          ...partnerOverrides(),
          clockProvider.overrideWithValue(() => DateTime(2026, 12, 27, 13)),
        ],
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: MotionScope(reduced: true, child: child!),
          ),
          home: Scaffold(
            body: PartnerTodayRoom(
              news: news,
              snapshot: snapshot,
              onTogether: () {},
              onConnection: () {},
              onCode: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('without a single picture it is still a whole page', (
    tester,
  ) async {
    await today(tester);
    expect(find.byType(RoomPicture), findsNothing);
    for (final painted in [RoomViewPainter, RoomWallPainter]) {
      expect(
        find.byWidgetPredicate(
          (w) => w is BakedScenery && w.painter.runtimeType == painted,
        ),
        findsOneWidget,
      );
    }
    expect(find.text('No update right now'), findsOneWidget);
    expect(find.text('Time for two'), findsWidgets);
    expect(find.byType(RoomThingView), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('every state of the page, large and small', (tester) async {
    final now = DateTime(2026, 12, 27, 9);
    PartnerSnapshot update({String? note, bool dates = true}) =>
        PartnerSnapshot(
          createdAt: now,
          expiresAt: DateTime(2027, 1, 20),
          day: DateTime(2026, 12, 27),
          ownerName: 'Maximiliana Alexandrine-Rose',
          cycleDay: dates ? 24 : null,
          nextPeriod: dates ? DateTime(2027, 1, 1) : null,
          noEstimate: !dates,
          mood: 'Calm, Overwhelmed, Irritable',
          painLevel: 10,
          symptoms: const ['Bloating', 'Headache'],
          note: note,
        );
    for (final (size, scale) in const [
      (Size(412, 5200), 1.0),
      (Size(360, 5200), 1.3),
      (Size(320, 9000), 2.0),
      (Size(900, 5200), 1.0),
    ]) {
      for (final news in PartnerNews.values) {
        if (news == PartnerNews.update) continue;
        await today(tester, news: news, size: size, textScale: scale);
        expect(tester.takeException(), isNull, reason: '$news $size');
      }
      for (final note in [null, 'Soup?', 'Long. ${'word ' * 54}'.trim()]) {
        await today(
          tester,
          news: PartnerNews.update,
          snapshot: update(note: note),
          size: size,
          textScale: scale,
        );
        expect(tester.takeException(), isNull, reason: '$note $size');
        if (note != null) {
          expect(find.text(note), findsOneWidget, reason: 'whole, always');
        }
      }
      await today(
        tester,
        news: PartnerNews.update,
        snapshot: update(dates: false),
        size: size,
        textScale: scale,
      );
      expect(find.text('No estimate right now'), findsOneWidget);
      expect(find.textContaining('Day '), findsNothing);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('how somebody is stands apart from every date', (tester) async {
    final now = DateTime(2026, 12, 27, 9);
    await today(
      tester,
      news: PartnerNews.update,
      snapshot: PartnerSnapshot(
        createdAt: now,
        expiresAt: DateTime(2027, 1, 20),
        day: DateTime(2026, 12, 27),
        ownerName: 'Asha',
        cycleDay: 24,
        nextPeriod: DateTime(2027, 1, 1),
        mood: 'Calm',
      ),
      size: const Size(412, 5200),
    );
    double top(Finder f) => tester.getTopLeft(f.first).dy;
    final facts = top(find.byKey(const ValueKey('partner-facts')));
    final lake = top(find.byKey(const ValueKey('partner-open-together')));
    final mood = top(find.text('How Asha is'));
    expect(facts, lessThan(lake));
    expect(lake, lessThan(mood));
    // Nothing on the page names a phase or a clock time.
    for (final text in tester.widgetList<Text>(find.byType(Text))) {
      expect(
        text.data ?? '',
        isNot(matches(r'phase|Luteal|period, day|\d\d:\d\d')),
      );
    }
    expect(find.byType(RoomView), findsOneWidget);
  });
}
