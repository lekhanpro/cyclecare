import 'dart:convert';

import 'package:cyclecare/core/providers/today_provider.dart';
import 'package:cyclecare/features/partner/application/partner_closed.dart';
import 'package:cyclecare/features/partner/application/partner_erase.dart';
import 'package:cyclecare/features/partner/application/partner_live_controller.dart';
import 'package:cyclecare/features/partner/application/partner_policy.dart';
import 'package:cyclecare/features/partner/application/partner_providers.dart';
import 'package:cyclecare/features/partner/application/partner_reminder.dart';
import 'package:cyclecare/features/partner/application/partner_share_settings_controller.dart';
import 'package:cyclecare/features/partner/application/partner_space_controller.dart';
import 'package:cyclecare/features/partner/data/partner_config.dart';
import 'package:cyclecare/features/partner/data/partner_crypto.dart';
import 'package:cyclecare/features/partner/data/partner_repository.dart';
import 'package:cyclecare/features/partner/data/partner_storage.dart';
import 'package:cyclecare/features/partner/domain/partner_link.dart';
import 'package:cyclecare/features/partner/domain/partner_share_settings.dart';
import 'package:cyclecare/features/partner/domain/shared_space.dart';
import 'package:cyclecare/features/tracking/application/cycle_tracker_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'fake_partner_server.dart';
import 'memory_partner_storage.dart';
import 'partner_app.dart';

/// Ten in the morning, so that a test which adds hours does not depend on when
/// it runs.
final phoneClock = StateProvider<DateTime>((_) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day, 10);
});

/// Why partner features are closed on this phone, if they are.
final phoneClosed = StateProvider<PartnerClosed?>((_) => null);

class _NoReminders extends PartnerReminders {
  @override
  Future<bool> apply(List<DateTime> times) async => true;
}

/// One phone with the app's own controllers, its own storage, and a server it
/// shares with other phones.
class SpacePhone {
  SpacePhone(
    this.server, {
    MemoryPartnerStorage? storage,
    this.config = fakePartnerConfig,
    this.client,
  }) : storage = storage ?? MemoryPartnerStorage() {
    container = ProviderContainer(
      overrides: [
        partnerConfigProvider.overrideWithValue(config),
        partnerStorageProvider.overrideWithValue(this.storage),
        partnerRepositoryProvider.overrideWith((ref) {
          rebuildAfterErase(ref);
          final repository = open(() => ref.read(phoneClock));
          ref.onDispose(repository.close);
          return repository;
        }),
        partnerRemindersProvider.overrideWithValue(_NoReminders()),
        cycleTrackerControllerProvider.overrideWith(SeededTracker.new),
        partnerPolicyProvider.overrideWith(
          (ref) => ref.watch(testPolicyProvider),
        ),
        partnerClosedProvider.overrideWith((ref) => ref.watch(phoneClosed)),
        clockProvider.overrideWith((ref) => () => ref.read(phoneClock)),
      ],
    );
    addTearDown(container.dispose);
  }

  final FakePartnerServer server;
  final MemoryPartnerStorage storage;

  /// Set together to talk to another server than [server].
  final PartnerServerConfig config;
  final http.Client Function()? client;
  late final ProviderContainer container;

  PartnerRepository open([DateTime Function() clock = DateTime.now]) =>
      PartnerRepository(
        config: config,
        storage: storage,
        client: client?.call() ?? server.client(),
        clock: clock,
      );

  PartnerLiveController get live =>
      container.read(partnerLiveProvider.notifier);
  PartnerShareSettingsController get settings =>
      container.read(partnerShareSettingsProvider.notifier);
  List<PartnerLink> get links =>
      container.read(partnerLiveProvider).requireValue.links;
  PartnerLink get link => links.single;

  SpaceView? view([String? id]) =>
      container.read(partnerSpaceProvider(id ?? link.id));
  SpaceActions act([String? id]) =>
      container.read(partnerSpaceActionsProvider(id ?? link.id));

  Future<void> start() async {
    await container.read(cycleTrackerControllerProvider.future);
    await container.read(partnerShareSettingsProvider.future);
    await container.read(partnerLiveProvider.future);
    await container.read(partnerSpacesProvider.future);
  }

  /// The app closed and opened again on the same phone.
  Future<SpacePhone> restarted() async {
    final again = SpacePhone(
      server,
      storage: storage,
      config: config,
      client: client,
    );
    again.container.read(phoneClock.notifier).state = container.read(
      phoneClock,
    );
    await again.start();
    return again;
  }

  void later(Duration time) {
    container.read(phoneClock.notifier).state = container
        .read(phoneClock)
        .add(time);
    container.read(todayProvider.notifier).refresh();
  }

  Future<void> share(Set<PartnerCategory> categories) => settings.agree(
    PartnerShareSettings(categories: categories),
    stage: container.read(testPolicyProvider)!,
  );

  /// Opens what the server holds for [id], as this phone's app could.
  Future<Map<String, dynamic>> read(String id, PartnerMessageKind kind) async {
    final row = server.links[id]!;
    final snapshot = kind == PartnerMessageKind.snapshot;
    final keys = jsonDecode(storage.secrets[PartnerKeys.secrets]!)[id] as Map;
    return PartnerCrypto().open(
      row[snapshot ? 'ciphertext' : 'reaction'] as String,
      key: base64.decode(keys[kind.name] as String),
      kind: kind,
      linkId: id,
      revision: row[snapshot ? 'revision' : 'reaction_seq'] as int,
    );
  }

  /// Everything this phone has written down, for finding words that should be
  /// gone.
  String get everything => jsonEncode([storage.values, storage.secrets]);
}

/// [partner] uses a code of [owner] and is approved. Returns the link's id.
Future<String> pairPhones(
  SpacePhone owner,
  SpacePhone partner, {
  Set<PartnerCategory> share = const {PartnerCategory.mood},
}) async {
  await owner.share(share);
  final invite = (await owner.live.createCode())!;
  await partner.live.redeem(invite.code!, 'Sam');
  await owner.live.sync();
  await owner.live.answer(invite.id, approve: true);
  await partner.live.sync();
  return invite.id;
}

/// Turned on by both and known to both.
Future<void> openSpace(SpacePhone owner, SpacePhone partner, String id) async {
  expect(await owner.act(id).turnOn(), isNull);
  expect(await partner.act(id).turnOn(), isNull);
  await syncBoth(owner, partner);
  expect(owner.view(id)!.gate, SpaceGate.open);
  expect(partner.view(id)!.gate, SpaceGate.open);
}

Future<void> syncBoth(SpacePhone a, SpacePhone b) async {
  for (var i = 0; i < 2; i++) {
    await a.live.sync();
    await b.live.sync();
  }
}
