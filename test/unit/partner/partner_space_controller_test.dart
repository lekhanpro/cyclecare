// The shared space between two whole apps, over a server in memory: who sends
// what and when, and what is left when it ends.
import 'dart:convert';

import 'package:cyclecare/features/partner/application/partner_closed.dart';
import 'package:cyclecare/features/partner/application/partner_erase.dart';
import 'package:cyclecare/features/partner/application/partner_live_controller.dart';
import 'package:cyclecare/features/partner/application/partner_policy.dart';
import 'package:cyclecare/features/partner/application/partner_share_settings_controller.dart';
import 'package:cyclecare/features/partner/application/partner_space_controller.dart';
import 'package:cyclecare/features/partner/data/partner_crypto.dart';
import 'package:cyclecare/features/partner/data/partner_storage.dart';
import 'package:cyclecare/features/partner/domain/partner_help.dart';
import 'package:cyclecare/features/partner/domain/partner_link.dart';
import 'package:cyclecare/features/partner/domain/partner_share_code.dart';
import 'package:cyclecare/features/partner/domain/partner_share_settings.dart';
import 'package:cyclecare/features/partner/domain/shared_space.dart';
import 'package:cyclecare/features/partner/domain/space_catalog.dart';
import 'package:cyclecare/features/tracking/domain/life_stage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/fake_partner_server.dart';
import '../../support/memory_partner_storage.dart';
import '../../support/partner_app.dart';
import '../../support/space_phones.dart';

const _pregnant = EstimatePolicy(
  stage: LifeStage.pregnant,
  pause: EstimatePause.pregnancy,
  period: false,
  fertility: false,
  late: false,
);

/// Dies in the middle: the next write of [failOn] never happens.
class _CrashingStorage extends MemoryPartnerStorage {
  String? failOn;
  @override
  Future<void> write(String key, String value) {
    if (key == failOn) throw StateError('the phone went off');
    return super.write(key, value);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakePartnerServer server;
  late SpacePhone owner;
  late SpacePhone partner;
  late String id;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    server = FakePartnerServer();
    owner = SpacePhone(server);
    partner = SpacePhone(server);
    await owner.start();
    await partner.start();
  });

  Future<void> pairAndOpen({
    Set<PartnerCategory> share = const {PartnerCategory.mood},
  }) async {
    id = await pairPhones(owner, partner, share: share);
    await openSpace(owner, partner, id);
  }

  /// Both answer the same question, and there is a plan of each.
  Future<void> fill() async {
    final q = owner.view()!.question!;
    expect(await owner.act().answer(q.id, q.picks[0], 'ownerline'), isNull);
    expect(await partner.act().answer(q.id, q.picks[1], 'partnerline'), isNull);
    await owner.act().addPlan(ownPlanIdea, words: 'ownerplan');
    await partner.act().addPlan(ownPlanIdea, words: 'partnerplan');
    await syncBoth(owner, partner);
    expect(owner.view()!.opened.single.theirs.line, 'partnerline');
    expect(partner.view()!.opened.single.theirs.line, 'ownerline');
    expect(owner.view()!.plans, hasLength(2));
    expect(partner.view()!.plans, hasLength(2));
  }

  test(
    'off until both choose it, and until then nothing about it is sent',
    () async {
      id = await pairPhones(owner, partner);
      expect(owner.view()!.gate, SpaceGate.off);
      expect(partner.view()!.gate, SpaceGate.off);
      final before = await partner.read(id, PartnerMessageKind.snapshot);
      expect(before.keys, isNot(contains('us')));

      // The partner alone: kept on this phone, because the owner's app may be an
      // older one that would take it for a new phrase.
      await partner.act().turnOn();
      await syncBoth(owner, partner);
      expect(server.count('react'), 0);
      expect(partner.view()!.gate, SpaceGate.closed);
      expect(await partner.act().addPlan('walk'), isNotNull, reason: 'closed');

      await owner.act().turnOn();
      await syncBoth(owner, partner);
      expect(owner.view()!.gate, SpaceGate.open);
      expect(partner.view()!.gate, SpaceGate.open);
    },
  );

  test(
    'answers, plans, requests and replies cross, unreadable on the way',
    () async {
      await pairAndOpen();
      await fill();
      await owner.act().ask(HelpIdea.rest);
      await syncBoth(owner, partner);
      final ask = partner.view()!.asks.single;
      expect(ask.wish, HelpIdea.rest);
      await partner.act().reply(ask.id, AskReply.onIt);
      final plan = partner.view()!.plans.firstWhere((p) => !p.ownIdea);
      await partner.act().removePlan(plan.id);
      await syncBoth(owner, partner);
      expect(owner.view()!.asks.single.reply, AskReply.onIt);
      expect(owner.view()!.plans.single.title, 'partnerplan');
      for (final word in [
        'ownerline',
        'partnerline',
        'ownerplan',
        'on_it',
        'rest"',
      ]) {
        expect(server.everything, isNot(contains(word)));
      }
      // Asking is one way.
      expect(await partner.act().ask(HelpIdea.hug), isNull);
      await syncBoth(owner, partner);
      expect(owner.view()!.asks, hasLength(1));
    },
  );

  test('two quiet phones stay quiet', () async {
    await pairAndOpen();
    await fill();
    final sent = server.count('publish') + server.count('react');
    for (var i = 0; i < 3; i++) {
      await syncBoth(owner, partner);
    }
    owner = await owner.restarted();
    partner = await partner.restarted();
    await syncBoth(owner, partner);
    expect(server.count('publish') + server.count('react'), sent);
    expect(owner.view()!.opened, hasLength(1));
  });

  test(
    'size says nothing: a line more is the same length on the server',
    () async {
      await pairAndOpen();
      Object length(String key) => (server.links[id]![key] as String).length;
      final (one, two) = (length('ciphertext'), length('reaction'));
      expect(one, two);
      await fill();
      expect((length('ciphertext'), length('reaction')), (one, two));
    },
  );

  group('sharing about the cycle and the space', () {
    test('neither needs the other: with nothing chosen the space still works, '
        'and Today says there is no update', () async {
      await pairAndOpen();
      await owner.share(const {});
      await syncBoth(owner, partner);
      expect(partner.link.snapshot, isNull);
      expect(partner.view()!.gate, SpaceGate.open);
      await fill();
      final message = await partner.read(id, PartnerMessageKind.snapshot);
      expect(message.keys.toSet(), {'c', 'x', 'd', 'us'});
      // And without the space, nothing chosen is a pause, as before.
      await owner.act().turnOff();
      await syncBoth(owner, partner);
      expect(partner.view()!.gate, SpaceGate.closed);
      expect(partner.everything, isNot(contains('ownerline')));
    });

    test('a pause stops both, and nothing leaves', () async {
      await pairAndOpen();
      await owner.settings.setPaused(true);
      await syncBoth(owner, partner);
      expect(server.links[id]!['ciphertext'], isNull);
      expect(owner.view()!.gate, SpaceGate.paused);
      expect(partner.view()!.gate, SpaceGate.closed);
      expect(partner.link.snapshot, isNull);
      expect(await owner.act().addPlan('walk'), isNotNull);
      final sent = server.count('publish');
      await owner.live.sync();
      expect(server.count('publish'), sent);

      await owner.settings.setPaused(false);
      await syncBoth(owner, partner);
      expect(partner.view()!.gate, SpaceGate.open);
      expect(partner.link.snapshot, isNotNull);
    });

    test('a change of life holds both until the owner decides', () async {
      await pairAndOpen();
      await fill();
      final sent = server.count('publish');
      owner.container.read(testPolicyProvider.notifier).state = _pregnant;
      await syncBoth(owner, partner);
      expect(owner.container.read(partnerHeldProvider), isTrue);
      expect(server.count('publish'), sent);
      expect(server.links[id]!['ciphertext'], isNull);
      expect(owner.view()!.gate, SpaceGate.held);
      expect(owner.view()!.opened, isEmpty);
      expect(partner.view()!.gate, SpaceGate.closed);
      // Also when nothing but the space was on.
      await owner.settings.confirmStage(_pregnant);
      await syncBoth(owner, partner);
      expect(partner.view()!.gate, SpaceGate.open);
      expect(partner.view()!.opened, hasLength(1));
    });

    test(
      'first period mode or an age under 18 closes it on either phone',
      () async {
        await pairAndOpen();
        await partner.act().addPlan('walk');
        partner.container.read(phoneClosed.notifier).state =
            PartnerClosed.under18;
        final replies = server.count('react');
        await syncBoth(owner, partner);
        expect(partner.view(id), isNull);
        expect(await partner.act(id).addPlan('film'), isNotNull);
        expect(server.count('react'), replies);

        owner.container.read(phoneClosed.notifier).state =
            PartnerClosed.firstPeriods;
        await owner.live.sync();
        expect(owner.view(id), isNull);
        expect(server.links[id]!['ciphertext'], isNull);
      },
    );

    test(
      'it is in no code and no preview, with everything switched on',
      () async {
        await pairAndOpen(share: {...PartnerCategory.values});
        await owner.settings.agree(
          PartnerShareSettings(
            categories: PartnerCategory.values.toSet(),
            note: 'hello',
            helps: const {HelpIdea.hug},
          ),
          stage: owner.container.read(testPolicyProvider)!,
        );
        await fill();
        final code = owner.container.read(ownerSnapshotProvider)!;
        final settings = owner.container
            .read(partnerShareSettingsProvider)
            .requireValue;
        final preview = owner.container.read(partnerPreviewProvider(settings))!;
        for (final snapshot in [code, preview, partner.link.snapshot!]) {
          expect(snapshot.toJson().keys, isNot(contains('us')));
          expect(snapshot.toJson().keys, isNot(contains('rx')));
          final payload = encodeShareCode(snapshot).split('-')[1];
          final text = utf8.decode(
            base64Url.decode(base64Url.normalize(payload)),
            allowMalformed: true,
          );
          expect(text, isNot(matches('ownerline|partnerline|ownerplan|"us"')));
        }
      },
    );

    test('a full space never holds up an update', () async {
      await pairAndOpen();
      for (var i = 0; i < SpaceLimits.plans; i++) {
        expect(await owner.act().addPlan(ownPlanIdea, words: '本' * 60), isNull);
      }
      await owner.live.sync();
      final repository = owner.container.read(partnerRepositoryProvider);
      // A space at its limit, with the largest snapshot there could be.
      final now = DateTime.now();
      PartnerSnapshot snapshot(int letters) => PartnerSnapshot(
        createdAt: now,
        expiresAt: now.add(const Duration(days: 30)),
        mood: 'Tired',
        note: '本' * letters,
      );
      final space = {'v': 1, 's': 9999, 'x': 'x' * (SpaceLimits.bytes - 40)};
      expect(
        await repository.publish(id, snapshot(280), space: space),
        isTrue,
        reason: 'fits together in ordinary use',
      );
      expect(
        await repository.publish(id, snapshot(1600), space: space),
        isFalse,
      );
      await partner.live.sync();
      expect(partner.link.snapshot!.note, '本' * 1600);
      expect(partner.view()!.gate, SpaceGate.open, reason: 'left as it was');
    });
  });

  group('phrases and the space share one slot', () {
    test('a phrase keeps its own time when something else goes out', () async {
      await pairAndOpen();
      final sentAt = partner.container.read(phoneClock);
      await partner.live.react(id, PartnerReaction.proud);
      await owner.live.sync();
      partner.later(const Duration(hours: 5));
      owner.later(const Duration(hours: 5));
      await partner.act().addPlan('walk');
      await syncBoth(owner, partner);
      expect(owner.view()!.plans, hasLength(1));
      expect(owner.link.reaction, PartnerReaction.proud);
      expect(
        owner.link.reactionAt!.difference(sentAt).inMinutes.abs(),
        lessThan(2),
      );
    });

    test('phrases off, space on: the panel goes and the space stays', () async {
      await pairAndOpen();
      await owner.settings.setReactions(false);
      await syncBoth(owner, partner);
      expect(server.links[id]!['reactions_allowed'], isTrue);
      expect(partner.link.reactionsAllowed, isFalse);
      expect(
        await partner.container
            .read(partnerRepositoryProvider)
            .react(id, PartnerReaction.dinner),
        isFalse,
      );
      await partner.act().addPlan('walk');
      await syncBoth(owner, partner);
      expect(owner.view()!.plans, hasLength(1));
      expect(owner.link.reaction, isNull);
      // And the other way round.
      await owner.settings.setReactions(true);
      await owner.act().turnOff();
      await syncBoth(owner, partner);
      expect(partner.link.reactionsAllowed, isTrue);
      expect(partner.view()!.gate, SpaceGate.closed);
    });

    test('five phrases a day, now that the server allows more', () async {
      id = await pairPhones(owner, partner);
      final repository = partner.container.read(partnerRepositoryProvider);
      for (var i = 0; i < 5; i++) {
        expect(await repository.react(id, PartnerReaction.proud), isTrue);
      }
      expect(await repository.react(id, PartnerReaction.proud), isFalse);
      partner = await partner.restarted();
      partner.later(const Duration(hours: 1));
      expect(
        await partner.container
            .read(partnerRepositoryProvider)
            .react(id, PartnerReaction.proud),
        isFalse,
      );
      partner.later(const Duration(days: 1));
      expect(
        await partner.container
            .read(partnerRepositoryProvider)
            .react(id, PartnerReaction.proud),
        isTrue,
      );
    });
  });

  group('older versions', () {
    test(
      '3.1 on the partner’s side reads the update and ignores the rest',
      () async {
        await pairAndOpen(share: {PartnerCategory.mood, PartnerCategory.name});
        await fill();
        final message = await partner.read(id, PartnerMessageKind.snapshot);
        expect(message, contains('us'));
        final old = _read31(message);
        expect(old['mood'], 'Calm');
        expect(old['ownerName'], 'Asha');
      },
    );

    test(
      '3.1 on the owner’s side reads the phrase and ignores the rest',
      () async {
        await pairAndOpen();
        await partner.live.react(id, PartnerReaction.dinner);
        await partner.act().addPlan('walk');
        await partner.live.sync();
        final message = await owner.read(id, PartnerMessageKind.reaction);
        expect(message, contains('us'));
        // What 3.1 does with it: PartnerReaction.fromId(message['r']).
        expect(message['r'], 'dinner');
      },
    );

    test('a server without migration 005: phrases work, the space stays '
        'closed and is tried again after a day', () async {
      server.shortReplies = true;
      id = await pairPhones(owner, partner);
      await owner.act().turnOn();
      await partner.act().turnOn();
      await syncBoth(owner, partner);
      expect(partner.view()!.gate, SpaceGate.closed);
      expect(owner.view()!.gate, SpaceGate.closed);
      expect(server.links[id]!['reaction'], isNull);
      expect(
        await partner.container
            .read(partnerRepositoryProvider)
            .react(id, PartnerReaction.proud),
        isTrue,
      );
      await owner.live.sync();
      expect(owner.link.reaction, PartnerReaction.proud);
      final tries = server.count('react');
      await partner.live.sync();
      expect(server.count('react'), tries);

      server.shortReplies = false;
      partner.later(const Duration(hours: 25));
      owner.later(const Duration(hours: 25));
      await syncBoth(owner, partner);
      expect(owner.view()!.gate, SpaceGate.open);
      expect(partner.view()!.gate, SpaceGate.open);
      expect(owner.link.reaction, PartnerReaction.proud);
    });

    test('a phrase first said on such a server still goes out', () async {
      id = await pairPhones(owner, partner);
      await owner.act().turnOn();
      await owner.live.sync();
      await partner.live.sync();
      server.shortReplies = true;
      await partner.act().turnOn();
      expect((await partner.live.react(id, PartnerReaction.help)).name, 'sent');
      await owner.live.sync();
      expect(owner.link.reaction, PartnerReaction.help);
    });

    test(
      'after an update from 3.1 the message it had opened is read again',
      () async {
        await pairAndOpen();
        await fill();
        for (final phone in [owner, partner]) {
          // As 3.1 left it: the number is known, the space was never seen.
          final links =
              jsonDecode(phone.storage.values[PartnerKeys.links]!) as List;
          for (final l in links) {
            (l as Map).remove('rv');
          }
          phone.storage.values[PartnerKeys.links] = jsonEncode(links);
          final spaces =
              jsonDecode(phone.storage.values[PartnerKeys.space]!) as Map;
          (spaces[id] as Map).remove('theirs');
          phone.storage.values[PartnerKeys.space] = jsonEncode(spaces);
        }
        owner = await owner.restarted();
        partner = await partner.restarted();
        expect(owner.view()!.gate, SpaceGate.closed);
        final sent = server.count('publish') + server.count('react');
        await syncBoth(owner, partner);
        expect(owner.view()!.opened, hasLength(1));
        expect(partner.view()!.opened, hasLength(1));
        expect(server.count('publish') + server.count('react'), sent);
      },
    );
  });

  group('a crash', () {
    test(
      'between saving the space and saving the number loses nothing',
      () async {
        final frail = _CrashingStorage();
        partner = SpacePhone(server, storage: frail);
        await partner.start();
        await pairAndOpen();
        await owner.act().addPlan(ownPlanIdea, words: 'ownerplan');
        await owner.live.sync();
        frail.failOn = PartnerKeys.links;
        await partner.live.sync();
        frail.failOn = null;
        partner = await partner.restarted();
        expect(partner.view()!.plans.single.title, 'ownerplan');
        await partner.live.sync();
        expect(partner.view()!.plans, hasLength(1));
      },
    );

    test('before the space is saved leaves the number for next time', () async {
      final frail = _CrashingStorage();
      partner = SpacePhone(server, storage: frail);
      await partner.start();
      await pairAndOpen();
      await owner.act().addPlan(ownPlanIdea, words: 'ownerplan');
      await owner.live.sync();
      frail.failOn = PartnerKeys.space;
      await partner.live.sync();
      frail.failOn = null;
      partner = await partner.restarted();
      expect(partner.view()!.plans, isEmpty);
      await partner.live.sync();
      expect(partner.view()!.plans.single.title, 'ownerplan');
    });

    test('while a link is being removed leaves no words', () async {
      final frail = _CrashingStorage();
      owner = SpacePhone(server, storage: frail);
      await owner.start();
      await pairAndOpen();
      await fill();
      frail.failOn = PartnerKeys.links;
      await owner.live.disconnect(id);
      expect(owner.everything, isNot(contains('partnerline')));
      frail.failOn = null;
      owner = await owner.restarted();
      expect(owner.everything, isNot(contains('partnerline')));
    });

    test('something that cannot be saved says so and is not there', () async {
      final frail = _CrashingStorage();
      owner = SpacePhone(server, storage: frail);
      await owner.start();
      await pairAndOpen();
      frail.failOn = PartnerKeys.space;
      expect(await owner.act().addPlan('walk'), contains('could not be saved'));
      expect(owner.view()!.plans, isEmpty);
      frail.failOn = null;
      expect(await owner.act().addPlan('walk'), isNull);
      expect(owner.view()!.plans, hasLength(1));
    });

    test(
      'links that cannot be read are no reason to clear the spaces',
      () async {
        await pairAndOpen();
        await fill();
        final links = owner.storage.values[PartnerKeys.links]!;
        owner.storage.values[PartnerKeys.links] = '{broken';
        await owner.restarted();
        expect(
          owner.storage.values[PartnerKeys.space],
          contains('partnerline'),
        );
        owner.storage.values[PartnerKeys.links] = links;
        final again = await owner.restarted();
        expect(again.view(id)!.opened, hasLength(1));
      },
    );
  });

  group('the end', () {
    void expectNoWords(SpacePhone phone) => expect(
      phone.everything,
      isNot(matches('ownerline|partnerline|ownerplan|partnerplan')),
    );

    for (final (name, byOwner, offline) in [
      ('the owner stops', true, false),
      ('the owner stops offline', true, true),
      ('the partner disconnects', false, false),
      ('the partner disconnects offline', false, true),
    ]) {
      test('$name: every word goes from both phones', () async {
        await pairAndOpen();
        await fill();
        final (by, other) = byOwner ? (owner, partner) : (partner, owner);
        server.offline = offline;
        byOwner ? await by.live.stopSharing() : await by.live.disconnect(id);
        expectNoWords(by);
        expect(by.view(id), isNull);
        server.offline = false;
        await by.live.sync();
        expect(server.links[id]!['state'], 'ended');
        await other.live.sync();
        expectNoWords(other);
        expectNoWords(await other.restarted());
      });
    }

    test('to the partner, stopped looks as a pause did', () async {
      await pairAndOpen();
      await fill();
      await owner.settings.setPaused(true);
      await syncBoth(owner, partner);
      final paused = partner.view(id);
      await owner.live.stopSharing();
      await partner.live.sync();
      expect(partner.link.state, PartnerLinkState.ended);
      expect(partner.view(id), paused);
      expect(await partner.act(id).addPlan('walk'), isNotNull);
    });

    test(
      'a link that ran out is gone from the server, and so are the words',
      () async {
        await pairAndOpen();
        await fill();
        server.links.remove(id);
        await syncBoth(owner, partner);
        expectNoWords(owner);
        expectNoWords(partner);
      },
    );

    test('deleting the records ends it like stopping', () async {
      await pairAndOpen();
      await fill();
      expect(await owner.live.prepareForTrackingDeletion(), isTrue);
      expectNoWords(owner);
    });

    test('erase leaves nothing here, and nothing readable there', () async {
      await pairAndOpen();
      await fill();
      await erasePartnerData(repository: owner.open(), storage: owner.storage);
      expect(owner.storage.values, isEmpty);
      expect(server.links, isEmpty);
      expect(await owner.container.read(partnerSpacesProvider.future), isEmpty);
      await partner.live.sync();
      expectNoWords(partner);
    });

    test('pairing again starts with an empty space, off', () async {
      await pairAndOpen();
      await fill();
      await owner.live.stopSharing();
      await partner.live.disconnect(id);
      final next = await pairPhones(owner, partner);
      expect(next, isNot(id));
      expect(owner.view(next)!.gate, SpaceGate.off);
      expect(partner.view(next)!.gate, SpaceGate.off);
    });
  });

  test('two partners of one owner never get each other’s space', () async {
    await pairAndOpen();
    final kim = SpacePhone(server);
    await kim.start();
    final other = await pairPhones(owner, kim);
    expect(owner.view(other)!.gate, SpaceGate.off, reason: 'per link');
    await openSpace(owner, kim, other);
    await owner.act(id).addPlan(ownPlanIdea, words: 'forsam');
    await owner.act(other).addPlan(ownPlanIdea, words: 'forkim');
    await partner.act(id).addPlan(ownPlanIdea, words: 'fromsam');
    await syncBoth(owner, partner);
    await syncBoth(owner, kim);
    expect(partner.everything, isNot(contains('forkim')));
    expect(kim.everything, isNot(matches('forsam|fromsam')));
    expect(kim.view(other)!.plans.single.title, 'forkim');
    expect(owner.view(id)!.plans, hasLength(2));
    expect(owner.view(other)!.plans, hasLength(1));
  });
}

/// How 3.1.0 reads a snapshot, copied from
/// `partner_share_code.dart` at v3.1.0: unknown keys are never looked at.
Map<String, Object?> _read31(Map<String, dynamic> j) {
  T? read<T>(String k) => j[k] is T ? j[k] as T : null;
  DateTime? d(String k) => DateTime.tryParse(read<String>(k) ?? '');
  DateTime ms(String k) {
    final v = read<num>(k);
    if (v == null) throw FormatException('Missing time', k);
    return DateTime.fromMillisecondsSinceEpoch(v.toInt(), isUtc: true);
  }

  return {
    'createdAt': ms('c'),
    'expiresAt': ms('x'),
    'ownerName': read<String>('n'),
    'phase': read<String>('ph'),
    'cycleDay': read<num>('cd')?.toInt(),
    'nextPeriod': d('np'),
    'mood': read<String>('m'),
    'symptoms': j['s'] is List
        ? [...(j['s'] as List).whereType<String>()]
        : null,
    'painLevel': read<num>('p')?.toInt(),
    'note': read<String>('no'),
    'day': d('d'),
  };
}
