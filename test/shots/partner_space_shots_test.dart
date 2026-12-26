// The space for two, both sides, every state. Pictures show layout only;
// behaviour is in partner_space_test and partner_space_controller_test.
import 'package:cyclecare/features/partner/domain/partner_help.dart';
import 'package:cyclecare/features/partner/domain/shared_space.dart';
import 'package:cyclecare/features/partner/domain/space_catalog.dart';
import 'package:cyclecare/features/partner/space/space_plans_screen.dart';
import 'package:cyclecare/features/partner/space/space_question_screen.dart';
import 'package:cyclecare/features/partner/space/space_section.dart';
import 'package:cyclecare/features/partner/space/space_start_screen.dart';
import 'package:cyclecare/features/partner/space/space_tonight_screen.dart';
import 'package:cyclecare/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_partner_server.dart';
import '../support/partner_app.dart';
import '../support/space_phones.dart';
import 'shot_harness.dart';

class _Couple {
  _Couple(this.server, this.owner, this.partner, this.id);
  final FakePartnerServer server;
  final SpacePhone owner;
  final SpacePhone partner;
  final String id;
}

Future<_Couple> _couple({bool filled = false, bool on = true}) async {
  final server = FakePartnerServer();
  final owner = SpacePhone(server);
  final partner = SpacePhone(server);
  await owner.start();
  await partner.start();
  final id = await pairPhones(owner, partner);
  if (on) await openSpace(owner, partner, id);
  if (filled) {
    final today = DateTime.now();
    DateTime day(int n) => DateTime(today.year, today.month, today.day + n);
    for (final (i, line) in ['With honey, and nobody in a hurry.', ''].indexed) {
      final q = owner.view(id)!.question!;
      await owner.act(id).answer(q.id, q.picks[i], line);
      await partner.act(id).answer(q.id, q.picks[2], i == 0 ? '' : 'Obviously.');
    }
    final q = owner.view(id)!.question!;
    await owner.act(id).answer(q.id, q.picks[1]);
    await owner.act(id).addPlan('picnic', day: day(6));
    await partner.act(id).addPlan('stars', day: day(12));
    await partner.act(id).addPlan(ownPlanIdea, words: 'Finally fix the blue bike');
    await owner.act(id).ask(HelpIdea.rest);
    await owner.act(id).ask(HelpIdea.food);
    await syncBoth(owner, partner);
    final asks = partner.view(id)!.asks;
    await partner.act(id).reply(asks.first.id, AskReply.onIt);
    final picnic = partner.view(id)!.plans.firstWhere((p) => !p.ownIdea);
    await partner.act(id).answerPlan(picnic.id, PlanAnswer.yes);
    await syncBoth(owner, partner);
  }
  return _Couple(server, owner, partner, id);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';

    Future<void> shoot(
      WidgetTester tester,
      String name,
      _Couple c,
      Widget Function(String id) page, {
      bool owner = true,
      double? height,
      double width = 390,
      double textScale = 1,
      Future<void> Function()? before,
    }) async {
      // The phone before this one goes first, with its providers.
      await tester.pumpWidget(const SizedBox.shrink());
      await pumpShotScreen(
        tester,
        page(c.id),
        dark: dark,
        width: width,
        height: height,
        textScale: textScale,
        overrides: partnerOverrides(
          server: c.server,
          storage: (owner ? c.owner : c.partner).storage,
        ),
      );
      await before?.call();
      await captureShot(tester, 'space-$name-$mode');
      expect(tester.takeException(), isNull);
    }

    Widget section(String id, [String name = 'Sam']) => GlassPageScaffold(
      title: 'Partner',
      children: [SpaceSection(linkId: id, name: name)],
    );

    testShot('space section $mode', (tester) async {
      final off = (await tester.runAsync(() => _couple(on: false)))!;
      await shoot(tester, 'section-off', off, section);
      final empty = (await tester.runAsync(_couple))!;
      await shoot(tester, 'section-empty', empty, section);
      final full = (await tester.runAsync(() => _couple(filled: true)))!;
      await shoot(tester, 'section-owner', full, section);
      await shoot(
        tester,
        'section-partner',
        full,
        (id) => section(id, 'Asha'),
        owner: false,
        height: 1000,
      );
      await tester.runAsync(() async {
        await full.owner.settings.setPaused(true);
        await syncBoth(full.owner, full.partner);
      });
      await shoot(
        tester,
        'section-closed',
        full,
        (id) => section(id, 'Asha'),
        owner: false,
        height: 500,
      );
    });

    testShot('space start $mode', (tester) async {
      final off = (await tester.runAsync(() => _couple(on: false)))!;
      await shoot(
        tester,
        'start',
        off,
        (id) => SpaceStartScreen(linkId: id, who: 'Sam', isOwner: true),
        height: 1000,
      );
    });

    testShot('space question $mode', (tester) async {
      final c = (await tester.runAsync(_couple))!;
      await shoot(
        tester,
        'question',
        c,
        (id) => SpaceQuestionScreen(linkId: id, who: 'Sam'),
        before: () async {
          await tester.tap(find.byType(PictureChoice).at(1));
          await settleShot(tester);
        },
      );
      await tester.tap(find.byKey(const ValueKey('space-save')));
      await settleShot(tester);
      await captureShot(tester, 'space-question-saved-$mode');
      final full = (await tester.runAsync(() => _couple(filled: true)))!;
      await shoot(
        tester,
        'question-opened',
        full,
        (id) => SpaceQuestionScreen(linkId: id, who: 'Sam'),
        height: 2000,
      );
    });

    testShot('space plans $mode', (tester) async {
      final c = (await tester.runAsync(_couple))!;
      await shoot(
        tester,
        'plans-empty',
        c,
        (id) => SpacePlansScreen(linkId: id, who: 'Sam'),
      );
      await tester.tap(find.byKey(const ValueKey('space-add-plan')));
      await settleShot(tester);
      await tester.tap(find.byKey(const ValueKey('space-idea-walk')));
      await settleShot(tester);
      await captureShot(tester, 'space-plans-add-$mode');
      final full = (await tester.runAsync(() => _couple(filled: true)))!;
      await shoot(
        tester,
        'plans',
        full,
        (id) => SpacePlansScreen(linkId: id, who: 'Sam'),
      );
    });

    testShot('space tonight $mode', (tester) async {
      final full = (await tester.runAsync(() => _couple(filled: true)))!;
      await shoot(
        tester,
        'tonight',
        full,
        (id) => SpaceTonightScreen(linkId: id, who: 'Sam'),
        height: 1300,
      );
    });

    testShot('space options $mode', (tester) async {
      final c = (await tester.runAsync(_couple))!;
      await shoot(tester, 'section-small', c, section);
      await tester.tap(find.text('Options'));
      await settleShot(tester);
      await captureShot(tester, 'space-options-$mode');
    });

    testShot('space large text $mode', (tester) async {
      final full = (await tester.runAsync(() => _couple(filled: true)))!;
      for (final (name, page) in <(String, Widget Function(String))>[
        ('section', section),
        ('question', (id) => SpaceQuestionScreen(linkId: id, who: 'Sam')),
        ('plans', (id) => SpacePlansScreen(linkId: id, who: 'Sam')),
        ('tonight', (id) => SpaceTonightScreen(linkId: id, who: 'Sam')),
      ]) {
        await shoot(
          tester,
          '320-large-$name',
          full,
          page,
          width: 320,
          height: 1500,
          textScale: 2,
        );
      }
    });
  }
}
