// Two simulated phones, the app's real partner code, and the real SQL, over
// HTTP on this computer. Needs Node and the test server's one package:
//
//   npm ci --prefix test/backend/partner-db
//
// Skipped where those are missing, so a plain `flutter test` still works.
@Timeout(Duration(minutes: 4))
library;

import 'dart:convert';
import 'dart:io';

import 'package:cyclecare/features/partner/data/partner_api.dart';
import 'package:cyclecare/features/partner/data/partner_config.dart';
import 'package:cyclecare/features/partner/data/partner_repository.dart';
import 'package:cyclecare/features/partner/domain/partner_help.dart';
import 'package:cyclecare/features/partner/domain/partner_link.dart';
import 'package:cyclecare/features/partner/domain/partner_share_code.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import '../support/memory_partner_storage.dart';

/// Keeps every body that crosses the wire, to check none of it is readable.
class _Recorder extends http.BaseClient {
  _Recorder(this.wire);
  final StringBuffer wire;
  final _inner = http.Client();

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    if (request is http.Request) wire.write(request.body);
    final response = await http.Response.fromStream(await _inner.send(request));
    wire.write(response.body);
    return http.StreamedResponse(
      Stream.value(response.bodyBytes),
      response.statusCode,
      headers: response.headers,
    );
  }

  @override
  void close() => _inner.close();
}

void main() {
  const folder = 'test/backend/partner-db';
  final ready =
      Directory('$folder/node_modules/@electric-sql/pglite').existsSync() &&
      Process.runSync('sh', ['-c', 'command -v node']).exitCode == 0;

  group('two phones and the real server', () {
    late Process server;
    late PartnerServerConfig config;
    final wire = StringBuffer();
    final open = <PartnerRepository>[];

    setUpAll(() async {
      server = await Process.start(
        'node',
        ['$folder/dev-server.mjs', '0'],
        // Tokens already past the refresh margin, so every call also exercises
        // refreshing.
        environment: {'TOKEN_SECONDS': '30'},
      );
      final first = await server.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .firstWhere((l) => l.startsWith('READY'));
      final [_, url, key] = first.split(' ');
      config = PartnerServerConfig(url, key);
    });

    tearDownAll(() async {
      for (final repository in open) {
        repository.close();
      }
      server.kill();
      await server.exitCode;
    });

    Future<PartnerRepository> phone(MemoryPartnerStorage storage) async {
      final repository = PartnerRepository(
        config: config,
        storage: storage,
        client: _Recorder(wire),
      );
      open.add(repository);
      await repository.load();
      return repository;
    }

    PartnerSnapshot snapshot({String mood = 'Calm'}) {
      final now = DateTime.now();
      return PartnerSnapshot(
        createdAt: now,
        expiresAt: now.add(const Duration(days: 30)),
        ownerName: 'Asha',
        phase: 'Luteal',
        cycleDay: 20,
        mood: mood,
        note: 'Pizza tonight?',
        helps: const [HelpIdea.heat],
      );
    }

    test('pair, share, answer, pause, share both ways, stop, erase', () async {
      final ashaStorage = MemoryPartnerStorage();
      final samStorage = MemoryPartnerStorage();
      var asha = await phone(ashaStorage);
      final sam = await phone(samStorage);

      // Making and using a code.
      final invite = await asha.createCode();
      expect(invite.code, hasLength(8));
      await expectLater(
        asha.redeem(invite.code!, ''),
        throwsA(isA<PartnerSyncException>()),
        reason: 'her own code',
      );
      await expectLater(
        sam.redeem('ZZZZZZZZ', ''),
        throwsA(isA<PartnerSyncException>()),
      );
      final request = await sam.redeem(invite.code!, 'Sam');
      expect(request.id, invite.id);
      await asha.refresh();
      await sam.refresh();
      expect(asha.links.single.name, 'Sam');
      expect(asha.links.single.safetyNumber, isNotNull);
      expect(asha.links.single.safetyNumber, sam.links.single.safetyNumber);
      expect(sam.links.single.state, PartnerLinkState.requested);

      // Approval, and the first update.
      await asha.respond(invite.id, approve: true);
      await asha.publish(invite.id, snapshot());
      await sam.refresh();
      final first = sam.links.single;
      expect(first.isActive, isTrue);
      expect(first.snapshot!.toJson(), snapshot().toJson()
        ..['c'] = first.snapshot!.createdAt.toUtc().millisecondsSinceEpoch
        ..['x'] = first.snapshot!.expiresAt.toUtc().millisecondsSinceEpoch);

      // Asha's app is restarted between updates.
      asha = await phone(ashaStorage);
      await asha.publish(invite.id, snapshot(mood: 'Tired'));
      await sam.refresh();
      expect(sam.links.single.snapshot!.mood, 'Tired');

      // A thought goes back.
      expect(await sam.react(invite.id, PartnerReaction.thinking), isTrue);
      await asha.refresh();
      expect(asha.links.single.reaction, PartnerReaction.thinking);
      await asha.allowReactions(invite.id, allowed: false);
      expect(await sam.react(invite.id, PartnerReaction.proud), isFalse);

      // Pause withdraws; sharing again resumes on the same pairing.
      await asha.pause(invite.id);
      await sam.refresh();
      expect(sam.links.single.isActive, isTrue);
      expect(sam.links.single.snapshot, isNull);
      await asha.publish(invite.id, snapshot());
      await sam.refresh();
      expect(sam.links.single.snapshot!.mood, 'Calm');

      // Sam also tracks, and shares back.
      final back = await sam.createCode();
      await asha.redeem(back.code!, 'Asha');
      await sam.refresh();
      await sam.respond(back.id, approve: true);
      await sam.publish(back.id, snapshot(mood: 'Energetic'));
      await asha.refresh();
      expect(
        asha.links.firstWhere((l) => !l.isOwner).snapshot!.mood,
        'Energetic',
      );

      // Asha stops hers; Sam's own stays.
      await asha.unlink(invite.id);
      await asha.forget(invite.id);
      await sam.refresh();
      PartnerLink of(PartnerRepository r, String id) =>
          r.links.firstWhere((l) => l.id == id);
      expect(of(sam, invite.id).state, PartnerLinkState.ended);
      expect(of(sam, invite.id).snapshot, isNull);
      expect(of(sam, back.id).isActive, isTrue);

      // Erase.
      await sam.deleteIdentity();
      await asha.refresh();
      expect(of(asha, back.id).state, PartnerLinkState.ended);
      await expectLater(
        sam.refresh(),
        throwsA(
          isA<PartnerSyncException>().having(
            (e) => e.identityLost,
            'lost',
            true,
          ),
        ),
      );

      // Only the first name Sam typed ever crossed in the clear.
      final everything = wire.toString();
      for (final private in [
        'Luteal', 'Calm', 'Tired', 'Energetic', 'Pizza', 'heat', 'thinking',
      ]) {
        expect(everything, isNot(contains(private)), reason: private);
      }
    });
  }, skip: ready ? false : 'needs Node and npm ci --prefix $folder');
}
