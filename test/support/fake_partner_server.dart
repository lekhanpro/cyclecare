import 'dart:convert';

import 'package:cyclecare/features/partner/data/partner_config.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const fakePartnerConfig = PartnerServerConfig('https://partner.test', 'key');

/// The partner server's behaviour in memory, for tests of the app's own logic.
/// The real SQL is tested by test/backend/partner-db and by the end-to-end test.
class FakePartnerServer {
  final links = <String, Map<String, dynamic>>{};
  final calls = <String>[];
  var _next = 0;

  /// Throws like a phone without a signal.
  bool offline = false;

  /// The server has forgotten every identity.
  bool forgetsPeople = false;

  /// Migration 005 was not applied: the partner's side takes one short phrase.
  bool shortReplies = false;

  int count(String name) => calls.where((c) => c == name).length;

  /// Everything the server holds, as an attacker with the database sees it.
  String get everything => jsonEncode(links);

  http.Client client() => MockClient(handle);

  Future<http.Response> handle(http.Request request) async {
    if (offline) throw http.ClientException('no route');
    http.Response json(Object? body, [int status = 200]) =>
        http.Response.bytes(utf8.encode(jsonEncode(body)), status);
    final args = request.body.isEmpty
        ? <String, dynamic>{}
        : jsonDecode(request.body) as Map<String, dynamic>;
    final path = request.url.path;
    if (path == '/auth/v1/signup') {
      calls.add('signup');
      return json(_session('user${_next++}'));
    }
    if (path == '/auth/v1/token') {
      calls.add('token');
      if (forgetsPeople) return json({'code': 400}, 400);
      return json(_session(args['refresh_token'] as String));
    }
    final user = request.headers['Authorization']!.substring(7);
    if (forgetsPeople) return json({'message': 'JWT expired'}, 401);
    final name = path.split('cc_partner_').last;
    calls.add(name);
    final result = _run(name, user, args);
    return result is http.Response ? result : json(result);
  }

  Map<String, Object?> _session(String user) => {
    'access_token': user,
    'refresh_token': user,
    'expires_in': 3600,
  };

  Object? _run(String name, String user, Map<String, dynamic> a) {
    final link = links[a['p_link_id']];
    final mine = link?['owner'] == user;
    final theirs = link?['partner'] == user;
    switch (name) {
      case 'create_code':
        links.removeWhere(
          (_, l) => l['owner'] == user && l['state'] == 'invited',
        );
        final id = 'link${_next++}';
        links[id] = {
          'id': id,
          'owner': user,
          'state': 'invited',
          'code': 'K7QM4XP${_next % 10}',
          'commitment': a['p_commitment'],
          'revision': 0,
          'paused': false,
          'reactions_allowed': true,
          'reaction_seq': 0,
        };
        final code = links[id]!['code'] as String;
        return {
          'status': 'ok',
          'id': id,
          'code': '${code.substring(0, 4)}-${code.substring(4)}',
          'expires_at': DateTime.now()
              .toUtc()
              .add(const Duration(hours: 24))
              .toIso8601String(),
        };
      case 'redeem_code':
        final found = links.values
            .where((l) => l['code'] == a['p_code'] && l['state'] == 'invited')
            .firstOrNull;
        if (found == null) return {'status': 'invalid'};
        if (found['owner'] == user) return {'status': 'own_code'};
        found
          ..['state'] = 'requested'
          ..['partner'] = user
          ..['partner_name'] = a['p_name'];
        return {
          'status': 'ok',
          'id': found['id'],
          'commitment': found['commitment'],
        };
      case 'offer_key' when theirs:
        link!
          ..['partner_key'] = a['p_key']
          ..['partner_nonce'] = a['p_nonce'];
        return {'status': 'ok'};
      case 'reveal_key' when mine:
        link!
          ..['owner_key'] = a['p_key']
          ..['owner_nonce'] = a['p_nonce'];
        return {'status': 'ok'};
      case 'respond' when mine:
        if (a['p_approve'] == true) {
          link!
            ..['state'] = 'active'
            ..['partner_name'] = null;
          return {'status': 'active'};
        }
        _end(link!);
        return {'status': 'ended'};
      case 'links':
        return [
          for (final l in links.values)
            if (l['owner'] == user)
              {...l, 'role': 'owner', 'revealed': l['owner_key'] != null}
            else if (l['partner'] == user)
              {
                ...l,
                'role': 'partner',
                if (l['state'] != 'active') 'ciphertext': null,
              },
        ];
      case 'publish' when mine:
        if ((a['p_ciphertext'] as String).length > 24000) {
          return _refuse('Invalid partner update');
        }
        if (link!['state'] != 'active') return {'status': 'ended'};
        if ((a['p_revision'] as int) <= (link['revision'] as int)) {
          return {'status': 'stale', 'revision': link['revision']};
        }
        link
          ..['ciphertext'] = a['p_ciphertext']
          ..['revision'] = a['p_revision']
          ..['paused'] = false
          ..['published_at'] = DateTime.now().toUtc().toIso8601String();
        return {'status': 'ok', 'revision': a['p_revision']};
      case 'pause' when mine:
        link!
          ..['ciphertext'] = null
          ..['paused'] = true
          ..['revision'] = (link['revision'] as int) + 1;
        return {'status': 'paused', 'revision': link['revision']};
      case 'unlink':
        if (mine || theirs) _end(link!);
        return {'status': 'ended'};
      case 'react' when theirs:
        final text = a['p_ciphertext'] as String;
        if (text.length < 40 || text.length > (shortReplies ? 400 : 24000)) {
          return _refuse('Invalid message');
        }
        if (link!['state'] != 'active') return {'status': 'ended'};
        if (link['reactions_allowed'] != true) return {'status': 'off'};
        if ((a['p_seq'] as int) <= (link['reaction_seq'] as int)) {
          return {'status': 'stale', 'seq': link['reaction_seq']};
        }
        link
          ..['reaction'] = a['p_ciphertext']
          ..['reaction_seq'] = a['p_seq']
          ..['reaction_at'] = DateTime.now().toUtc().toIso8601String();
        return {'status': 'ok'};
      case 'allow_reactions' when mine:
        link!['reactions_allowed'] = a['p_allowed'];
        if (a['p_allowed'] != true) link['reaction'] = null;
        // As a function returning nothing would answer: 204 and no body.
        return http.Response('', 204);
      case 'delete_me':
        links.removeWhere((_, l) => l['owner'] == user || l['partner'] == user);
        return {'status': 'deleted'};
    }
    return _refuse('Not allowed');
  }

  static http.Response _refuse(String message) => http.Response.bytes(
    utf8.encode(jsonEncode({'code': 'P0001', 'message': message})),
    400,
  );

  void _end(Map<String, dynamic> link) => link
    ..['state'] = 'ended'
    ..['ciphertext'] = null
    ..['owner_key'] = null
    ..['partner_key'] = null
    ..['reaction'] = null
    ..['revision'] = (link['revision'] as int) + 1;
}
