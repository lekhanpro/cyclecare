import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'partner_config.dart';
import 'partner_storage.dart';

/// A failure in words a person can act on.
class PartnerSyncException implements Exception {
  const PartnerSyncException(
    this.message, {
    this.offline = false,
    this.identityLost = false,
  });
  final String message;

  /// The server could not be reached, so trying again later makes sense.
  final bool offline;

  /// The server no longer knows this phone. Its links cannot be recovered.
  final bool identityLost;

  @override
  String toString() => message;
}

/// The authenticated transport to the partner server.
///
/// Creating one contacts nobody. An anonymous identity is made only by
/// [signIn], which only making or using a code calls.
class PartnerApi {
  PartnerApi({
    required this.config,
    required PartnerStorage storage,
    http.Client? client,
    Duration timeout = const Duration(seconds: 20),
    this.sessionKey = PartnerKeys.session,
  }) : _storage = storage,
       _client = client ?? http.Client(),
       _timeout = timeout;

  final PartnerServerConfig config;

  /// Where the identity is kept.
  final String sessionKey;
  final PartnerStorage _storage;
  final http.Client _client;
  final Duration _timeout;

  Map<String, dynamic>? _session;
  Future<void>? _refreshing;
  bool _closed = false;

  bool get signedIn => _session != null;

  /// Reads the saved identity. One made on another server is ignored: this
  /// build cannot use it.
  Future<void> load() async {
    final raw = await _storage.readSecret(sessionKey);
    if (raw == null) return;
    try {
      final saved = (jsonDecode(raw) as Map).cast<String, dynamic>();
      if (saved['server'] == config.origin) _session = saved;
    } catch (_) {
      _session = null;
    }
  }

  Map<String, dynamic>? get session => _session;

  Future<void> signIn() async {
    if (_session != null) return;
    await _store(await _send('/auth/v1/signup', const {}, token: null));
  }

  Future<void> signOut() async {
    _session = null;
    if (!_closed) await _storage.deleteSecret(sessionKey);
  }

  /// Calls one server function and returns its JSON, or null for an empty
  /// reply: PostgREST answers 204 with no body when there is nothing to return.
  Future<Object?> call(
    String name, [
    Map<String, Object?> args = const {},
  ]) async {
    if (_session == null) {
      throw const PartnerSyncException('Connect to a partner first.');
    }
    final path = '/rest/v1/rpc/cc_partner_$name';
    final expires = (_session!['expires_at'] as num? ?? 0).toInt();
    if (expires < DateTime.now().millisecondsSinceEpoch ~/ 1000 + 60) {
      await _refresh();
    }
    try {
      return await _send(path, args, token: _token);
    } on _Unauthorised {
      // The clock may be wrong or the token revoked early: refresh once.
      await _refresh();
      try {
        return await _send(path, args, token: _token);
      } on _Unauthorised {
        throw const PartnerSyncException(
          'The partner service did not accept this phone. Try again later.',
        );
      }
    }
  }

  String? get _token => _session?['access_token'] as String?;

  /// One refresh at a time: refresh tokens work once.
  Future<void> _refresh() =>
      _refreshing ??= _doRefresh().whenComplete(() => _refreshing = null);

  Future<void> _doRefresh() async {
    final token = _session?['refresh_token'] as String?;
    Object? reply;
    try {
      reply = await _send('/auth/v1/token?grant_type=refresh_token', {
        'refresh_token': token,
      }, token: null);
    } on _Rejected {
      throw const PartnerSyncException(
        'This phone is no longer connected. Pair again with a new code.',
        identityLost: true,
      );
    }
    await _store(reply);
  }

  Future<void> _store(Object? reply) async {
    if (reply is! Map ||
        reply['access_token'] is! String ||
        reply['refresh_token'] is! String) {
      throw const PartnerSyncException(
        'The partner service is not available right now.',
      );
    }
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final session = {
      'server': config.origin,
      'access_token': reply['access_token'],
      'refresh_token': reply['refresh_token'],
      'expires_at':
          reply['expires_at'] ??
          now + (reply['expires_in'] as num? ?? 3600).toInt(),
    };
    if (_closed) return;
    // Saved before use: a refresh token that is spent but not stored would lock
    // this phone out of its own links.
    await _storage.writeSecret(sessionKey, jsonEncode(session));
    _session = session.cast<String, dynamic>();
  }

  Future<Object?> _send(
    String path,
    Map<String, Object?> body, {
    required String? token,
  }) async {
    if (!config.valid) {
      throw const PartnerSyncException(
        'Live sharing is not available in this version.',
      );
    }
    final request = http.Request('POST', Uri.parse('${config.origin}$path'))
      ..followRedirects = false
      ..headers.addAll({
        'apikey': config.publicKey,
        'Content-Type': 'application/json',
        'Accept': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      })
      ..body = jsonEncode(body);
    final http.Response response;
    try {
      response = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(_timeout);
    } catch (_) {
      throw const PartnerSyncException(
        'You seem to be offline. Nothing is lost; try again when connected.',
        offline: true,
      );
    }
    final status = response.statusCode;
    if (status == 401 && token != null) throw const _Unauthorised();
    Object? parsed;
    try {
      final text = utf8.decode(response.bodyBytes);
      if (text.trim().isNotEmpty) parsed = jsonDecode(text);
    } on FormatException {
      throw const PartnerSyncException(
        'The partner service sent an unreadable reply. Try again.',
      );
    }
    if (status >= 200 && status < 300) return parsed;
    // Only a refused refresh means the identity is gone; a wrong key does not.
    if (path.startsWith('/auth/v1/token') &&
        (status == 400 || status == 403 || status == 404)) {
      throw const _Rejected();
    }
    if (status == 429) {
      throw const PartnerSyncException(
        'Too many tries. Wait a while, then try again.',
      );
    }
    // Messages raised on purpose by the server's own functions are plain text.
    if (parsed is Map && parsed['code'] == 'P0001') {
      throw PartnerSyncException('${parsed['message']}.');
    }
    throw const PartnerSyncException(
      'The partner service is not available right now.',
    );
  }

  void close() {
    _closed = true;
    _client.close();
  }
}

class _Unauthorised implements Exception {
  const _Unauthorised();
}

class _Rejected implements Exception {
  const _Rejected();
}
