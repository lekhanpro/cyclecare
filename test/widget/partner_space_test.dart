import 'package:cyclecare/features/partner/application/partner_space_controller.dart';
import 'package:cyclecare/features/partner/domain/partner_help.dart';
import 'package:cyclecare/features/partner/domain/shared_space.dart';
import 'package:cyclecare/features/partner/domain/space_catalog.dart';
import 'package:cyclecare/features/partner/space/space_section.dart';
import 'package:cyclecare/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_partner_server.dart';
import '../support/partner_app.dart';
import '../support/space_phones.dart';

Finder key(String value) => find.byKey(ValueKey(value));

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await settle(tester);
}

/// Every word on the screen and every word a screen reader would say.
String everythingOn(WidgetTester tester) {
  String said(Semantics s) {
    final p = s.properties;
    return [p.label, p.value, p.hint, p.liveRegion].join(' ');
  }

  final words = [
    for (final e in find.byType(Text, skipOffstage: false).evaluate())
      (e.widget as Text).data ?? '',
    for (final e in find.byType(Semantics, skipOffstage: false).evaluate())
      said(e.widget as Semantics),
  ];
  return words.join('\n');
}

void main() {
  late FakePartnerServer server;
  late SpacePhone owner;
  late SpacePhone partner;
  late String id;

  Future<void> pair(WidgetTester tester, {bool on = true}) =>
      tester.runAsync(() async {
        SharedPreferences.setMockInitialValues({});
        server = FakePartnerServer();
        owner = SpacePhone(server);
        partner = SpacePhone(server);
        await owner.start();
        await partner.start();
        id = await pairPhones(owner, partner);
        if (on) await openSpace(owner, partner, id);
      });

  Future<void> show(
    WidgetTester tester,
    SpacePhone phone, {
    String name = 'Sam',
    String? link,
  }) async {
    tester.view.physicalSize = const Size(400, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(
      PartnerTestApp(
        server: server,
        storage: phone.storage,
        home: GlassPageScaffold(
          title: 'Partner',
          children: [SpaceSection(linkId: link ?? id, name: name)],
        ),
      ),
    );
    await settle(tester);
  }

  SpaceView shown(WidgetTester tester) => ProviderScope.containerOf(
    tester.element(find.byType(MaterialApp)),
  ).read(partnerSpaceProvider(id))!;

  testWidgets('without a server, or without such a link, there is nothing', (
    tester,
  ) async {
    await tester.pumpWidget(
      const PartnerTestApp(
        home: Scaffold(
          body: SpaceSection(linkId: 'x', name: 'Sam'),
        ),
      ),
    );
    await settle(tester);
    expect(find.byType(Text), findsNothing);
    expect(tester.getSize(find.byType(SpaceSection)).height, 0);

    await pair(tester);
    await show(tester, owner, link: 'other');
    expect(key('space-section'), findsNothing);
  });

  testWidgets('off at first; looking at it does not turn it on', (
    tester,
  ) async {
    await pair(tester, on: false);
    await show(tester, owner);
    expect(key('space-question'), findsNothing);
    await tap(tester, key('space-look'));
    expect(find.textContaining('goes to Sam’s phone'), findsOneWidget);
    expect(shown(tester).gate, SpaceGate.off);
    await tap(tester, key('space-turn-on'));
    expect(shown(tester).gate, SpaceGate.closed);
    expect(key('space-closed'), findsOneWidget);
    expect(key('space-question'), findsNothing);
  });

  testWidgets('their answer is nowhere on the page before mine is given', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pair(tester);
    final question = partner.view(id)!.question!;
    await show(tester, partner, name: 'Asha');
    final before = everythingOn(tester);

    await tester.runAsync(() async {
      await owner.act(id).answer(question.id, question.picks[3], 'zanzibar');
      await syncBoth(owner, partner);
    });
    // The answer is on this phone now.
    expect(partner.everything, contains('zanzibar'));
    await show(tester, partner, name: 'Asha');
    expect(everythingOn(tester), before);
    await tap(tester, key('space-question'));
    final open = everythingOn(tester);
    for (final hint in ['zanzibar', 'answered', 'waiting', 'reply']) {
      expect(open.toLowerCase(), isNot(contains(hint.toLowerCase())));
    }

    await tap(tester, key('space-pick-${question.picks[0]}'));
    await tester.enterText(key('space-line'), 'mine');
    await tap(tester, key('space-save'));
    expect(find.text('zanzibar'), findsOneWidget);
    expect(find.text('Asha'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('answering first says one thing, and can be taken back', (
    tester,
  ) async {
    await pair(tester);
    await show(tester, owner);
    final question = shown(tester).question!;
    await tap(tester, key('space-question'));
    // Skip is there from the start; Save needs a pick.
    expect(tester.widget<GlassButton>(key('space-skip')).onPressed, isNotNull);
    expect(tester.widget<GlassButton>(key('space-save')).onPressed, isNull);
    await tap(tester, key('space-pick-${question.picks[1]}'));
    await tap(tester, key('space-save'));
    expect(
      find.text('Saved. You see both when there are two.'),
      findsOneWidget,
    );
    await tap(tester, find.text('Take mine back'));
    expect(find.text('Saved. You see both when there are two.'), findsNothing);
    expect(shown(tester).saved, isEmpty);
    expect(find.textContaining('may already have seen it'), findsOneWidget);
    // Skipping asks nothing and leaves nothing.
    final next = shown(tester).question!;
    await tap(tester, key('space-skip'));
    expect(find.text(next.text), findsNothing);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('a wish for tonight, and its two answers', (tester) async {
    await pair(tester);
    await show(tester, owner);
    await tap(tester, key('space-tonight'));
    await tap(tester, key('space-wish-rest'));
    expect(shown(tester).asks.single.wish, HelpIdea.rest);
    await tap(tester, key('space-wish-rest'));
    expect(shown(tester).asks, isEmpty);

    await tester.runAsync(() async {
      await owner.act(id).ask(HelpIdea.food);
      await syncBoth(owner, partner);
    });
    await show(tester, partner, name: 'Asha');
    expect(key('space-tonight'), findsNothing, reason: 'one way only');
    expect(find.text('Tonight Asha would like'), findsOneWidget);
    await tap(tester, key('space-reply-food-not_today'));
    expect(shown(tester).asks.single.reply, AskReply.notToday);
    await tap(tester, key('space-reply-food-on_it'));
    expect(shown(tester).asks.single.reply, AskReply.onIt);
  });

  testWidgets('a plan: add, answer, take away the other person’s', (
    tester,
  ) async {
    await pair(tester);
    await tester.runAsync(() async {
      await owner.act(id).addPlan('picnic');
      await syncBoth(owner, partner);
    });
    await show(tester, partner, name: 'Asha');
    await tap(tester, key('space-plans'));
    expect(find.text('Asha’s idea'), findsOneWidget);
    await tap(tester, key('space-plan-yes'));
    expect(find.text('Yes from both of you'), findsOneWidget);
    await tap(tester, find.bySemanticsLabel('Take A picnic away'));
    expect(shown(tester).plans, isEmpty);

    await tap(tester, key('space-add-plan'));
    await tap(tester, key('space-idea-$ownPlanIdea'));
    expect(
      tester.widget<GlassButton>(key('space-save-plan')).onPressed,
      isNull,
    );
    await tester.enterText(key('space-plan-words'), 'Fix the bike');
    await tester.pump();
    await tap(tester, key('space-save-plan'));
    expect(shown(tester).plans.single.title, 'Fix the bike');
    // Nothing stands there for an answer that was not given.
    expect(find.text('Some day'), findsOneWidget);
    expect(find.textContaining('Asha'), findsNothing);
  });

  testWidgets('picks only takes the line away; off takes everything', (
    tester,
  ) async {
    await pair(tester);
    await show(tester, owner);
    await tap(tester, find.text('Options'));
    await tap(tester, key('space-picks-only'));
    expect(shown(tester).picksOnly, isTrue);
    await tap(tester, key('space-turn-off'));
    expect(find.textContaining('They may notice.'), findsOneWidget);
    await tap(tester, find.text('Turn off').last);
    expect(shown(tester).gate, SpaceGate.off);
    expect(key('space-look'), findsOneWidget);
  });

  testWidgets('a pause closes a page that is open over there', (tester) async {
    await pair(tester);
    await tester.runAsync(() async {
      await owner.act(id).addPlan('picnic');
      await owner.settings.setPaused(true);
      await syncBoth(owner, partner);
    });
    await show(tester, partner, name: 'Asha');
    expect(
      find.text(
        'This opens when you both have the newest CycleCare and have turned '
        'it on.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('picnic'), findsNothing);
    expect(everythingOn(tester).toLowerCase(), isNot(contains('pause')));
  });
}
