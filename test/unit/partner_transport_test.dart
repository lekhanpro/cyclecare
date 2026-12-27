import 'dart:convert';

import 'package:cyclecare/features/partner/data/partner_api.dart';
import 'package:cyclecare/features/partner/data/partner_config.dart';
import 'package:cyclecare/features/partner/data/partner_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../support/memory_partner_storage.dart';

void main() {
  const config = PartnerServerConfig('https://partner.test/', 'publishable');

  Future<PartnerApi> signedIn(
    MockClientHandler reply, {
    MemoryPartnerStorage? storage,
    int expiresIn = 3600,
  }) async {
    final api = PartnerApi(
      config: config,
      storage: storage ?? MemoryPartnerStorage(),
      client: MockClient((request) async {
        if (request.url.path == '/auth/v1/signup') {
          return http.Response(
            jsonEncode({
              'access_token': 'a1',
              'refresh_token': 'r1',
              'expires_in': expiresIn,
            }),
            200,
          );
        }
        return reply(request);
      }),
    );
    await api.signIn();
    return api;
  }

  Matcher fails(String text) => throwsA(
    isA<PartnerSyncException>().having(
      (e) => e.message,
      'message',
      contains(text),
    ),
  );

  test('regression B1: an empty 204 reply is a success, not an error', () async {
    final api = await signedIn((_) async => http.Response('', 204));
    expect(await api.call('pause', {'p_link_id': 'x'}), isNull);
    final spaces = await signedIn((_) async => http.Response(' \n', 200));
    expect(await spaces.call('links'), isNull);
  });

  test('server refusals keep their words; everything else stays plain', () async {
    final raised = await signedIn(
      (_) async => http.Response(
        jsonEncode({'code': 'P0001', 'message': 'This request is no longer open'}),
        400,
      ),
    );
    await expectLater(
      raised.call('respond'),
      fails('This request is no longer open.'),
    );
    for (final response in [
      http.Response('{"code":"42883","message":"SECRET INTERNALS"}', 404),
      http.Response('{}', 500),
      http.Response('', 302),
    ]) {
      final api = await signedIn((_) async => response);
      await expectLater(api.call('links'), fails('not available right now'));
    }
    final portal = await signedIn((_) async => http.Response('<html>', 200));
    await expectLater(portal.call('links'), fails('unreadable'));
  });

  test('an old token is refreshed once and stored before use', () async {
    final storage = MemoryPartnerStorage();
    final seen = <String>[];
    var refreshes = 0;
    final api = await signedIn(
      (request) async {
        if (request.url.path == '/auth/v1/token') {
          refreshes++;
          expect(jsonDecode(request.body), {'refresh_token': 'r1'});
          return http.Response(
            '{"access_token":"a2","refresh_token":"r2","expires_in":3600}',
            200,
          );
        }
        seen.add(request.headers['Authorization']!);
        return http.Response('[]', 200);
      },
      storage: storage,
      expiresIn: 5,
    );
    await Future.wait([api.call('links'), api.call('links')]);
    expect(refreshes, 1, reason: 'a refresh token works once');
    expect(seen, ['Bearer a2', 'Bearer a2']);
    expect(storage.secrets[PartnerKeys.session], contains('"r2"'));
  });

  test('a refused token is retried once, then given up', () async {
    var calls = 0;
    final api = await signedIn((request) async {
      if (request.url.path == '/auth/v1/token') {
        return http.Response(
          '{"access_token":"a2","refresh_token":"r2","expires_in":3600}',
          200,
        );
      }
      calls++;
      return http.Response('{"code":"PGRST301"}', 401);
    });
    await expectLater(api.call('links'), fails('did not accept this phone'));
    expect(calls, 2);
  });

  test('a forgotten identity is told apart from being offline', () async {
    final gone = await signedIn(
      (request) async => http.Response('{}', request.url.path.contains('token') ? 400 : 401),
    );
    await expectLater(
      gone.call('links'),
      throwsA(
        isA<PartnerSyncException>().having((e) => e.identityLost, 'lost', true),
      ),
    );
    final offline = await signedIn((_) => throw http.ClientException('down'));
    await expectLater(
      offline.call('links'),
      throwsA(
        isA<PartnerSyncException>()
            .having((e) => e.offline, 'offline', true)
            .having((e) => e.identityLost, 'lost', false),
      ),
    );
  });

  test('an identity made on another server is not used', () async {
    final storage = MemoryPartnerStorage();
    await signedIn((_) async => http.Response('[]', 200), storage: storage);
    final same = PartnerApi(config: config, storage: storage);
    await same.load();
    expect(same.signedIn, isTrue);
    final other = PartnerApi(
      config: const PartnerServerConfig('https://elsewhere.test', 'k'),
      storage: storage,
    );
    await other.load();
    expect(other.signedIn, isFalse);
  });

  test('only a public key and https are accepted, http for the test server '
      'in debug builds alone', () {
    bool ok(String url, {String key = 'publishable', bool debug = false}) =>
        PartnerServerConfig(url, key).isValid(allowLocalHttp: debug);
    expect(ok('https://partner.test'), isTrue);
    expect(ok('http://partner.test', debug: true), isFalse);
    for (final local in ['10.0.2.2', 'localhost', '127.0.0.1']) {
      expect(ok('http://$local:54399', debug: true), isTrue);
      expect(ok('http://$local:54399'), isFalse);
    }
    for (final bad in ['', 'partner.test', 'https://a@b.test', 'https://b.test/x', 'https://b.test?x=1']) {
      expect(ok(bad, debug: true), isFalse, reason: bad);
    }
    expect(ok('https://partner.test', key: ''), isFalse);
    expect(ok('https://partner.test', key: 'sb_secret_x'), isFalse);
    final serviceRole = base64Url.encode(
      utf8.encode(jsonEncode({'role': 'service_role'})),
    );
    expect(ok('https://partner.test', key: 'x.$serviceRole.y'), isFalse);
    expect(PartnerServerConfig.bundled.valid, isFalse);
  });
}
