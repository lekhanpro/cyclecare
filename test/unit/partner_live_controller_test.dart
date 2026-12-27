import 'package:cyclecare/core/providers/today_provider.dart';
import 'package:cyclecare/features/partner/application/partner_erase.dart';
import 'package:cyclecare/features/partner/application/partner_live_controller.dart';
import 'package:cyclecare/features/partner/application/partner_policy.dart';
import 'package:cyclecare/features/partner/application/partner_providers.dart';
import 'package:cyclecare/features/partner/application/partner_reminder.dart';
import 'package:cyclecare/features/partner/application/partner_share_settings_controller.dart';
import 'package:cyclecare/features/partner/data/partner_config.dart';
import 'package:cyclecare/features/partner/data/partner_repository.dart';
import 'package:cyclecare/features/partner/data/partner_storage.dart';
import 'package:cyclecare/features/partner/domain/partner_help.dart';
import 'package:cyclecare/features/partner/domain/partner_link.dart';
import 'package:cyclecare/features/partner/domain/partner_share_code.dart';
import 'package:cyclecare/features/partner/domain/partner_share_settings.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/cycle_prediction_service.dart';
import 'package:cyclecare/features/tracking/domain/life_stage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/fake_partner_server.dart';
import '../support/memory_partner_storage.dart';

const _cycling = EstimatePolicy(stage: LifeStage.cycling);
const _pregnant = EstimatePolicy(
  stage: LifeStage.pregnant,
  pause: EstimatePause.pregnancy,
  period: false,
  fertility: false,
  late: false,
);
const _afterPregnancy = EstimatePolicy(
  stage: LifeStage.postpartum,
  pause: EstimatePause.postpartum,
  period: false,
  fertility: false,
  late: false,
);

final _policy = StateProvider<EstimatePolicy?>((_) => _cycling);
final _now = StateProvider<DateTime>((_) => DateTime.now());

class _Tracker extends CycleTrackerController {
  @override
  Future<CycleTrackerState> build() async {
    final today = ref.watch(todayProvider);
    final start = DateTime(today.year, today.month, today.day - 9);
    final periods = [
      for (var i = 0; i < 5; i++)
        CycleEvent(
          id: 'p$i',
          startDate: DateTime(start.year, start.month, start.day - 28 * i),
          endDate: DateTime(start.year, start.month, start.day - 28 * i + 4),
        ),
    ];
    const preferences = CyclePreferences(
      profileName: 'Asha',
      onboardingCompleted: true,
    );
    return CycleTrackerState(
      periods: periods,
      logs: [DailyLog(date: today, mood: 'Calm', painLevel: 2)],
      preferences: preferences,
      prediction: const CyclePredictionService().buildPrediction(
        periods: periods,
        preferences: preferences,
        referenceDate: today,
      ),
      selectedDate: today,
    );
  }
}

class _NoReminders extends PartnerReminders {
  List<DateTime>? last;
  @override
  Future<bool> apply(List<DateTime> times) async {
    last = times;
    return true;
  }
}

/// One phone: its own storage and providers, the same server.
class _Phone {
  _Phone(this.server, {MemoryPartnerStorage? storage})
    : storage = storage ?? MemoryPartnerStorage() {
    container = ProviderContainer(
      overrides: [
        partnerConfigProvider.overrideWithValue(fakePartnerConfig),
        partnerStorageProvider.overrideWithValue(this.storage),
        partnerRepositoryProvider.overrideWith((ref) {
          rebuildAfterErase(ref);
          final repository = open();
          ref.onDispose(repository.close);
          return repository;
        }),
        partnerRemindersProvider.overrideWithValue(reminders),
        cycleTrackerControllerProvider.overrideWith(_Tracker.new),
        partnerPolicyProvider.overrideWith((ref) => ref.watch(_policy)),
        clockProvider.overrideWith(
          (ref) => () => ref.read(_now),
        ),
      ],
    );
  }

  final FakePartnerServer server;
  final MemoryPartnerStorage storage;
  final reminders = _NoReminders();
  late final ProviderContainer container;

  PartnerRepository open() => PartnerRepository(
    config: fakePartnerConfig,
    storage: storage,
    client: server.client(),
  );

  PartnerLiveController get live =>
      container.read(partnerLiveProvider.notifier);
  PartnerShareSettingsController get settings =>
      container.read(partnerShareSettingsProvider.notifier);
  Future<PartnerLiveState> get state =>
      container.read(partnerLiveProvider.future);
  PartnerLink get link =>
      container.read(partnerLiveProvider).requireValue.links.single;

  Future<void> start() async {
    await container.read(cycleTrackerControllerProvider.future);
    await container.read(partnerShareSettingsProvider.future);
    await state;
  }

  Future<void> share(Set<PartnerCategory> categories) => settings.agree(
    PartnerShareSettings(categories: categories),
    stage: container.read(_policy)!,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakePartnerServer server;
  late _Phone owner;
  late _Phone partner;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    server = FakePartnerServer();
    owner = _Phone(server);
    partner = _Phone(server);
    addTearDown(() {
      owner.container.dispose();
      partner.container.dispose();
    });
    await owner.start();
    await partner.start();
  });

  Future<void> pair({
    Set<PartnerCategory> share = const {
      PartnerCategory.phase,
      PartnerCategory.periodEstimate,
      PartnerCategory.mood,
      PartnerCategory.name,
    },
  }) async {
    await owner.share(share);
    final code = (await owner.live.createCode())!.code!;
    expect(await partner.live.redeem(code, 'Sam'), isNotNull);
    await owner.live.sync();
    expect(await owner.live.answer(owner.link.id, approve: true), isTrue);
    await partner.live.sync();
  }

  Map<String, dynamic> stored() => server.links.values.single;

  test('a code, a request, an approval, and the dashboard fills', () async {
    await owner.share({PartnerCategory.phase, PartnerCategory.mood});
    final invited = (await owner.live.createCode())!;
    expect(invited.state, PartnerLinkState.invited);
    expect(owner.live.pollInterval, PartnerLiveController.pairingInterval);

    await partner.live.redeem(invited.code!, 'Sam');
    await partner.live.sync();
    expect(partner.link.state, PartnerLinkState.requested);
    expect(partner.link.snapshot, isNull);

    await owner.live.sync();
    expect(owner.link.state, PartnerLinkState.requested);
    expect(owner.link.name, 'Sam');
    await partner.live.sync();
    expect(owner.link.safetyNumber, partner.link.safetyNumber);
    expect(server.count('publish'), 0, reason: 'nothing before approval');

    await owner.live.answer(owner.link.id, approve: true);
    await partner.live.sync();
    expect(partner.link.snapshot!.mood, 'Calm');
    expect(partner.link.snapshot!.cycleDay, 10);
    expect(partner.link.snapshot!.ownerName, isNull, reason: 'not shared');
    expect(owner.live.pollInterval, PartnerLiveController.steadyInterval);
    expect(server.everything, isNot(contains('Calm')));
    expect(server.everything, isNot(contains('Follicular')));
    expect(owner.storage.values.values.join(), isNot(contains('"seed"')));
  });

  test('declining leaves nothing on either phone or the server', () async {
    await owner.share({PartnerCategory.mood});
    final code = (await owner.live.createCode())!.code!;
    await partner.live.redeem(code, '');
    await owner.live.sync();
    await owner.live.answer(owner.link.id, approve: false);
    expect((await owner.state).links, isEmpty);
    await partner.live.sync();
    expect(partner.link.state, PartnerLinkState.ended);
    expect(partner.storage.secrets[PartnerKeys.secrets], '{}');
  });

  test('regression B2: pausing withdraws what was already sent', () async {
    await pair();
    expect(stored()['ciphertext'], isNotNull);
    final sent = server.count('publish');
    await owner.settings.setPaused(true);
    await owner.live.sync();
    await owner.live.sync();
    expect(stored()['ciphertext'], isNull);
    expect(server.count('publish'), sent);
    expect(server.count('pause'), 1);
    await partner.live.sync();
    expect(partner.link.isActive, isTrue);
    expect(partner.link.snapshot, isNull);

    await owner.settings.setPaused(false);
    await owner.live.sync();
    await partner.live.sync();
    expect(partner.link.snapshot, isNotNull);
  });

  test('regression B3: stopping offline never resumes, and finishes later', () async {
    await pair();
    final sent = server.count('publish');
    server.offline = true;
    expect(await owner.live.stopSharing(), isFalse);
    final after = await owner.state;
    expect(after.sharing, isEmpty);
    expect(after.stopping, isTrue);
    expect(
      owner.container.read(partnerShareSettingsProvider).requireValue.isSetUp,
      isFalse,
    );

    // The app is closed and opened again before the phone is back online.
    final again = _Phone(server, storage: owner.storage);
    addTearDown(again.container.dispose);
    await again.start();
    server.offline = false;
    await again.live.sync();
    expect(stored()['state'], 'ended');
    expect(stored()['ciphertext'], isNull);
    expect(server.count('publish'), sent);
    expect((await again.state).stopping, isFalse);
    await partner.live.sync();
    expect(partner.link.state, PartnerLinkState.ended);
    expect(partner.link.snapshot, isNull);
  });

  test('a stop is not lost because something else was running', () async {
    await pair();
    final background = owner.live.sync();
    final stop = owner.live.stopSharing();
    await background;
    expect(await stop, isTrue);
    expect(stored()['state'], 'ended');
  });

  test('regression B4: one consent record controls every link', () async {
    await pair();
    expect(partner.link.snapshot!.mood, 'Calm');
    await owner.share({PartnerCategory.phase});
    await owner.live.sync();
    await partner.live.sync();
    expect(partner.link.snapshot!.mood, isNull);
    expect(partner.link.snapshot!.nextPeriod, isNull);
    expect(partner.link.snapshot!.phase, isNull, reason: 'no fertility');
    expect(partner.link.snapshot!.part, PartnerPart.between);
  });

  test('regression B5: records can always be deleted', () async {
    expect(await owner.live.prepareForTrackingDeletion(), isTrue);
    expect(server.calls, isEmpty, reason: 'never shared, so nobody is asked');

    await pair();
    server.offline = true;
    expect(await owner.live.prepareForTrackingDeletion(), isTrue);
    server.offline = false;
    await owner.live.sync();
    expect(stored()['state'], 'ended');
  });

  test('regression B12: a background sync is silent, on and offline', () async {
    await pair();
    final seen = <PartnerLiveState>[];
    partner.container.listen(
      partnerLiveProvider,
      (_, s) => seen.add(s.requireValue),
    );
    await partner.live.sync();
    server.offline = true;
    await partner.live.sync();
    expect(seen, isNotEmpty);
    expect(seen.any((s) => s.busy || s.error != null), isFalse);
    expect(seen.last.offline, isTrue);
    expect(partner.link.snapshot, isNotNull, reason: 'the last update stays');
  });

  test('nobody is contacted before a code is made or used', () async {
    await owner.live.sync();
    await owner.live.refresh();
    expect(server.calls, isEmpty);
  });

  test('regression B20: an unchanged day is sent once, across restarts', () async {
    await pair();
    final sent = server.count('publish');
    await owner.live.sync();
    final again = _Phone(server, storage: owner.storage);
    addTearDown(again.container.dispose);
    await again.start();
    await again.live.sync();
    expect(server.count('publish'), sent);
  });

  test('regression B22: a new day is sent as a new day', () async {
    await pair();
    final before = partner.link.snapshot!;
    final tomorrow = DateTime.now().add(const Duration(days: 1));
    owner.container.read(_now.notifier).state = tomorrow;
    owner.container.read(todayProvider.notifier).refresh();
    await owner.container.read(cycleTrackerControllerProvider.future);
    await owner.live.sync();
    await partner.live.sync();
    expect(partner.link.snapshot!.day.isAfter(before.day), isTrue);
  });

  group('changes of life stage', () {
    Future<void> become(EstimatePolicy? policy) async {
      owner.container.read(_policy.notifier).state = policy;
      await owner.live.sync();
      await partner.live.sync();
    }

    test('a pregnancy pauses sharing until the owner decides', () async {
      await pair();
      final sent = server.count('publish');
      await become(_pregnant);
      expect(owner.container.read(partnerHeldProvider), isTrue);
      expect(stored()['ciphertext'], isNull);
      expect(server.count('publish'), sent);
      expect(partner.link.isActive, isTrue);
      expect(partner.link.snapshot, isNull);

      await owner.settings.confirmStage(_pregnant);
      await owner.live.sync();
      await partner.live.sync();
      final shared = partner.link.snapshot!;
      expect(shared.mood, 'Calm');
      for (final cycle in [shared.phase, shared.cycleDay, shared.nextPeriod]) {
        expect(cycle, isNull);
      }

      // The pregnancy ends. That is not announced either.
      await become(_afterPregnancy);
      expect(partner.link.snapshot, isNull);
      expect(owner.container.read(partnerHeldProvider), isTrue);
    });

    test('review: cycles returning after a pregnancy do not resume sharing '
        'by themselves', () async {
      await pair();
      await become(_pregnant);
      await become(_afterPregnancy);
      final sent = server.count('publish');
      // A period is recorded, or estimates are started again in Settings.
      await become(_cycling);
      expect(owner.container.read(partnerHeldProvider), isTrue);
      expect(server.count('publish'), sent);
      expect(stored()['ciphertext'], isNull);
      expect(partner.link.snapshot, isNull);

      // A restart does not forget it either.
      final again = _Phone(server, storage: owner.storage);
      addTearDown(again.container.dispose);
      await again.start();
      await again.live.sync();
      expect(server.count('publish'), sent);

      await owner.settings.confirmStage(_cycling);
      await owner.live.sync();
      await partner.live.sync();
      expect(partner.link.snapshot, isNotNull);
    });

    test('while records are loading nothing is sent or withdrawn', () async {
      await pair();
      final calls = server.count('publish') + server.count('pause');
      await become(null);
      expect(server.count('publish') + server.count('pause'), calls);
      expect(partner.link.snapshot, isNotNull);
    });
  });

  group('a dishonest server', () {
    test('cannot replace the owner’s key', () async {
      await owner.share({PartnerCategory.mood});
      final code = (await owner.live.createCode())!.code!;
      await partner.live.redeem(code, '');
      await owner.live.sync();
      // Any other well-formed key: the partner’s own will do.
      stored()['owner_key'] = stored()['partner_key'];
      await partner.live.sync();
      expect(partner.link.state, PartnerLinkState.ended);
      expect(partner.link.safetyNumber, isNull);
    });

    test('cannot change the partner’s key after it was seen', () async {
      await owner.share({PartnerCategory.mood});
      final code = (await owner.live.createCode())!.code!;
      await partner.live.redeem(code, '');
      await owner.live.sync();
      stored()['partner_key'] = stored()['owner_key'];
      await owner.live.sync();
      expect((await owner.state).sharing, isEmpty);
      expect(server.count('publish'), 0);
    });

    test('cannot claim an approval the owner never gave', () async {
      await owner.share({PartnerCategory.mood});
      final code = (await owner.live.createCode())!.code!;
      await partner.live.redeem(code, '');
      await owner.live.sync();
      stored()['state'] = 'active';
      await owner.live.sync();
      expect(server.count('publish'), 0);
      expect((await owner.state).sharing, isEmpty);
    });

    test('cannot bring back an older update', () async {
      await pair();
      final old = {...stored()};
      await owner.share({PartnerCategory.phase});
      await owner.live.sync();
      await partner.live.sync();
      expect(partner.link.snapshot!.mood, isNull);
      stored()
        ..['ciphertext'] = old['ciphertext']
        ..['revision'] = old['revision'];
      await partner.live.sync();
      expect(partner.link.snapshot!.mood, isNull);
      // Nor pass it off under a new number.
      stored()['revision'] = 99;
      await partner.live.sync();
      expect(partner.link.snapshot!.mood, isNull);
    });
  });

  group('thoughts', () {
    test('a fixed phrase arrives, unreadable on the way', () async {
      await pair();
      final id = partner.link.id;
      expect(
        await partner.live.react(id, PartnerReaction.thinking),
        ReactionResult.sent,
      );
      expect(server.everything, isNot(contains('thinking')));
      await owner.live.sync();
      expect(owner.link.reaction, PartnerReaction.thinking);
    });

    test('the owner can switch them off', () async {
      await pair();
      await owner.settings.setReactions(false);
      await owner.live.sync();
      expect(owner.link.reactionsAllowed, isFalse);
      expect(
        await partner.live.react(partner.link.id, PartnerReaction.proud),
        ReactionResult.refused,
      );
      expect(partner.link.reactionsAllowed, isFalse);
    });

    test('one written offline goes out later, unless it is stale', () async {
      await pair();
      Future<void> writeOffline() async {
        server.offline = true;
        expect(
          await partner.live.react(partner.link.id, PartnerReaction.help),
          ReactionResult.queued,
        );
        server.offline = false;
      }

      await writeOffline();
      await partner.live.sync();
      await owner.live.sync();
      expect(owner.link.reaction, PartnerReaction.help);
      final sent = server.count('react');
      await writeOffline();
      partner.container.read(_now.notifier).state = DateTime.now().add(
        const Duration(hours: 13),
      );
      await partner.live.sync();
      expect(server.count('react'), sent);
    });
  });

  test('the reminder follows the shared dates and goes with them', () async {
    await pair();
    await partner.container.read(partnerReminderProvider.future);
    await partner.container
        .read(partnerReminderProvider.notifier)
        .save(const PartnerReminderSettings(enabled: true, daysBefore: 2));
    await partner.live.rescheduleReminders();
    // Day 10: the reminder is more than two weeks away, and by then nobody knows
    // whether today's dates still hold.
    expect(partner.reminders.last, isEmpty);

    // One reminder, and only the next.
    await partner.container
        .read(partnerReminderProvider.notifier)
        .save(const PartnerReminderSettings(enabled: true, daysBefore: 5));
    await partner.live.rescheduleReminders();
    final first = partner.link.snapshot!.nextPeriodEarliest!;
    expect(partner.reminders.last, [
      DateTime(first.year, first.month, first.day - 5, 9),
    ]);
    await owner.settings.setPaused(true);
    await owner.live.sync();
    await partner.live.sync();
    expect(partner.reminders.last, isEmpty);
  });

  test('a server that forgot this phone ends its links and allows a new start', () async {
    await pair();
    server.forgetsPeople = true;
    await owner.live.sync();
    expect((await owner.state).sharing.every((l) => !l.isActive), isTrue);
    server.forgetsPeople = false;
    final fresh = await owner.live.createCode();
    expect(fresh?.code, isNotNull);
    expect(server.count('signup'), 3);
  });

  group('erase', () {
    test('removes everything here and on the server', () async {
      await pair();
      await erasePartnerData(
        repository: owner.open(),
        storage: owner.storage,
      );
      expect(server.links, isEmpty);
      expect(owner.storage.values, isEmpty);
      expect(owner.storage.secrets, isEmpty);
      expect((await owner.state).links, isEmpty);
      await partner.live.sync();
      expect(partner.link.state, PartnerLinkState.ended);
    });

    test('offline it wipes the phone now and the server later', () async {
      await pair();
      server.offline = true;
      await erasePartnerData(
        repository: owner.open(),
        storage: owner.storage,
      );
      expect(owner.storage.values, isEmpty);
      expect(owner.storage.secrets.keys, [PartnerKeys.eraseLater]);
      expect(server.links, isNotEmpty);
      server.offline = false;
      await finishPartnerErase(
        repository: PartnerRepository(
          config: fakePartnerConfig,
          storage: owner.storage,
          client: server.client(),
          sessionKey: PartnerKeys.eraseLater,
        ),
        storage: owner.storage,
      );
      expect(server.links, isEmpty);
      expect(owner.storage.secrets, isEmpty);
    });

    test('leaves no old switches behind that would read as consent', () async {
      SharedPreferences.setMockInitialValues({LegacyPartnerKeys.mood: true});
      await erasePartnerData();
      expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
    });
  });

  test('a build without a server offers nothing live and calls nobody', () async {
    final plain = PartnerRepository(
      config: const PartnerServerConfig('', ''),
      storage: MemoryPartnerStorage(),
      client: server.client(),
    );
    await plain.load();
    expect(plain.available, isFalse);
    await expectLater(plain.createCode(), throwsException);
    expect(server.calls, isEmpty);
  });
}
