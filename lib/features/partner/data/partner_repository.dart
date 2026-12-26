import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as digest;
import 'package:http/http.dart' as http;

import '../domain/partner_help.dart';
import '../domain/partner_link.dart';
import '../domain/partner_share_code.dart';
import 'partner_api.dart';
import 'partner_config.dart';
import 'partner_crypto.dart';
import 'partner_storage.dart';

/// Links, keys and messages: everything between the screens and the server.
///
/// Calls must not overlap; `PartnerLiveController` queues them.
class PartnerRepository {
  PartnerRepository({
    PartnerServerConfig config = PartnerServerConfig.bundled,
    PartnerStorage storage = const DevicePartnerStorage(),
    http.Client? client,
    PartnerCrypto? crypto,
    DateTime Function() clock = DateTime.now,
    String sessionKey = PartnerKeys.session,
  }) : _storage = storage,
       _crypto = crypto ?? PartnerCrypto(),
       _clock = clock,
       api = PartnerApi(
         config: config,
         storage: storage,
         client: client,
         sessionKey: sessionKey,
       );

  final PartnerApi api;
  final PartnerStorage _storage;
  final PartnerCrypto _crypto;
  final DateTime Function() _clock;

  final _links = <String, PartnerLink>{};
  final _secrets = <String, _Secret>{};
  bool _closed = false;

  /// Told about every shared space half that arrives, before the number of the
  /// message is saved. The other way round a crash in between would lose it:
  /// a number that was seen is never opened again.
  Future<void> Function(String id, Map<String, dynamic> half)? onSpace;

  /// Whether this build can connect two phones at all.
  bool get available => api.config.valid;

  /// Newest first.
  List<PartnerLink> get links => List.unmodifiable(_links.values);

  Future<void> load() async {
    for (final key in PartnerKeys.legacyPreferences) {
      await _storage.delete(key);
    }
    final raw = await _storage.read(PartnerKeys.links);
    if (raw == null && !available) return;
    for (final key in PartnerKeys.legacySecrets) {
      await _storage.deleteSecret(key);
    }
    await api.load();
    final secrets = await _storage.readSecret(PartnerKeys.secrets);
    if (secrets != null) {
      (jsonDecode(secrets) as Map).forEach((id, value) {
        _secrets[id as String] = _Secret.fromJson(
          (value as Map).cast<String, dynamic>(),
        );
      });
    }
    if (raw != null) {
      for (final j in jsonDecode(raw) as List) {
        try {
          final link = PartnerLink.fromJson((j as Map).cast<String, dynamic>());
          _links[link.id] = link;
        } catch (_) {
          // One unreadable link must not hide the others. The server copy is
          // unlinked on the next refresh, because its keys are gone.
        }
      }
    }
  }

  Future<void> _save() async {
    if (_closed) return;
    // Keys first: a link without keys is useless, keys without a link are not.
    await _storage.writeSecret(
      PartnerKeys.secrets,
      jsonEncode({for (final e in _secrets.entries) e.key: e.value.toJson()}),
    );
    if (_closed) return;
    await _storage.write(
      PartnerKeys.links,
      jsonEncode([for (final l in _links.values) l.toJson()]),
    );
  }

  /// Puts [link] first in the list, or in its old place.
  Future<void> _put(PartnerLink link, {bool save = true}) async {
    if (_links.containsKey(link.id)) {
      _links[link.id] = link;
    } else {
      final rest = Map.of(_links);
      _links
        ..clear()
        ..[link.id] = link
        ..addAll(rest);
    }
    if (save) await _save();
  }

  void _end(String id) {
    final link = _links[id];
    if (link != null) _links[id] = link.ended();
    _secrets.remove(id);
  }

  static Map<String, dynamic> _map(Object? reply) {
    if (reply is Map) return reply.cast<String, dynamic>();
    throw const PartnerSyncException(
      'The partner service sent an unreadable reply. Try again.',
    );
  }

  // ── Pairing ───────────────────────────────────────────────────────────────

  /// Asks for a new code. Any unused earlier code stops working.
  Future<PartnerLink> createCode() async {
    await _signIn();
    final offer = await _crypto.newOffer();
    final reply = _map(
      await api.call('create_code', {
        'p_commitment': await _crypto.commitment(offer.publicKey, offer.nonce),
      }),
    );
    switch (reply['status']) {
      case 'ok':
        break;
      case 'rate_limited':
        throw const PartnerSyncException(
          'That is a lot of new codes. Try again in an hour.',
        );
      case 'too_many':
        throw const PartnerSyncException(
          'You are connected to five people already. Stop sharing with '
          'someone first.',
        );
      default:
        throw const PartnerSyncException('Could not make a code. Try again.');
    }
    for (final old in links) {
      if (old.isOwner && old.state == PartnerLinkState.invited) _forget(old.id);
    }
    final id = reply['id'] as String;
    _secrets[id] = _Secret(offer: offer);
    final link = PartnerLink(
      id: id,
      role: PartnerRole.owner,
      state: PartnerLinkState.invited,
      code: (reply['code'] as String).replaceAll('-', ''),
      codeExpiresAt: parsePartnerTime(reply['expires_at']),
    );
    await _put(link);
    return link;
  }

  /// Uses a code. The keys are sent only after the owner's commitment arrived;
  /// sending them together would let a dishonest server fake the safety number.
  Future<PartnerLink> redeem(String code, String name) async {
    await _signIn();
    final reply = _map(
      await api.call('redeem_code', {'p_code': code, 'p_name': name.trim()}),
    );
    switch (reply['status']) {
      case 'ok':
        break;
      case 'own_code':
        throw const PartnerSyncException(
          'That is your own code. It is for your partner to enter.',
        );
      case 'rate_limited':
        throw const PartnerSyncException(
          'Too many tries. Wait an hour, then try again.',
        );
      default:
        throw const PartnerSyncException(
          'That code did not work. It may have a typo, have been used, or be '
          'over 24 hours old. Ask for a new one.',
        );
    }
    final offer = await _crypto.newOffer();
    final id = reply['id'] as String;
    _secrets[id] = _Secret(
      offer: offer,
      commitment: reply['commitment'] as String,
    );
    final link = PartnerLink(
      id: id,
      role: PartnerRole.partner,
      state: PartnerLinkState.requested,
    );
    await _put(link);
    await _sendOffer(id);
    return _links[id]!;
  }

  Future<void> _sendOffer(String id) async {
    final secret = _secrets[id]!;
    await api.call('offer_key', {
      'p_link_id': id,
      'p_key': base64.encode(secret.offer.publicKey),
      'p_nonce': base64.encode(secret.offer.nonce),
    });
    _secrets[id] = secret.copyWith(offerSent: true);
    await _save();
  }

  Future<void> respond(String id, {required bool approve}) async {
    final link = _links[id];
    if (link == null) return;
    // Recorded before asking, so a lost reply cannot leave the server active
    // and this phone unsure whether the owner agreed.
    if (approve) await _put(link.copyWith(approved: true));
    final reply = _map(
      await api.call('respond', {'p_link_id': id, 'p_approve': approve}),
    );
    if (reply['status'] == 'active') {
      await _put(_links[id]!.copyWith(state: PartnerLinkState.active));
    } else {
      _forget(id);
      await _save();
    }
  }

  // ── Keeping up ────────────────────────────────────────────────────────────

  /// Fetches every link, finishes key exchanges and opens new messages.
  ///
  /// With [phrases] off, a fixed phrase that comes along with a shared space is
  /// left out.
  Future<void> refresh({bool phrases = true}) async {
    if (!api.signedIn) return;
    final List<Map<String, dynamic>> rows;
    try {
      final reply = await api.call('links');
      if (reply is! List) throw const FormatException();
      rows = [for (final r in reply) (r as Map).cast<String, dynamic>()];
    } on PartnerSyncException catch (e) {
      if (e.identityLost) await _identityLost();
      rethrow;
    } on Exception {
      throw const PartnerSyncException(
        'The partner service sent an unreadable reply. Try again.',
      );
    }
    final seen = <String>{};
    for (final row in rows) {
      final id = row['id'] as String;
      seen.add(id);
      final link = _links[id];
      final secret = _secrets[id];
      final state = PartnerLinkState.values.asNameMap()[row['state']];
      if (state == PartnerLinkState.ended || state == null) {
        if (link != null && link.state != PartnerLinkState.ended) _finish(link);
        continue;
      }
      if (link == null || secret == null || link.role.name != row['role']) {
        // No keys on this phone, so this link can never work. Close it rather
        // than leave a stranger's request open.
        await _unlinkQuietly(id);
        continue;
      }
      if (link.state == PartnerLinkState.ended) {
        await _unlinkQuietly(id);
        continue;
      }
      try {
        _links[id] = link.isOwner
            ? await _ownerRow(link, state, row, phrases: phrases)
            : await _partnerRow(link, state, row);
      } on PartnerCryptoException {
        // A key that changed or does not match what was promised. Never carry
        // on with it.
        await _unlinkQuietly(id);
        _end(id);
      } on PartnerSyncException catch (e) {
        // One link that changed under us must not hold up the others.
        if (e.offline || e.identityLost) rethrow;
      }
    }
    for (final link in links) {
      if (!seen.contains(link.id) && link.state != PartnerLinkState.ended) {
        _finish(link);
      }
    }
    await _save();
  }

  /// A link that ended elsewhere. An unused code simply disappears.
  void _finish(PartnerLink link) =>
      link.isOwner && link.isPairing ? _forget(link.id) : _end(link.id);

  void _forget(String id) {
    _links.remove(id);
    _secrets.remove(id);
  }

  Future<void> _unlinkQuietly(String id) async {
    try {
      await api.call('unlink', {'p_link_id': id});
    } on PartnerSyncException {
      // Seen again, and tried again, on the next refresh.
    }
  }

  Future<PartnerLink> _ownerRow(
    PartnerLink link,
    PartnerLinkState state,
    Map<String, dynamic> row, {
    required bool phrases,
  }) async {
    var next = link.copyWith(
      expiresAt: parsePartnerTime(row['expires_at']),
      paused: row['paused'] == true,
      repliesAllowed: row['reactions_allowed'] != false,
      revision: _max(link.revision, row['revision']),
    );
    if (state == PartnerLinkState.invited) return next;
    final name = row['partner_name'];
    next = next.copyWith(
      code: null,
      codeExpiresAt: null,
      name: name is String && name.isNotEmpty ? name : null,
    );
    final key = _bytes(row['partner_key']);
    final nonce = _bytes(row['partner_nonce']);
    if (key == null || nonce == null) {
      // The code was used a moment ago; the other phone's key is on its way.
      return next;
    }
    next = await _agree(next, key, nonce);
    if (row['revealed'] != true) {
      final offer = _secrets[link.id]!.offer;
      await api.call('reveal_key', {
        'p_link_id': link.id,
        'p_key': base64.encode(offer.publicKey),
        'p_nonce': base64.encode(offer.nonce),
      });
    }
    if (state == PartnerLinkState.requested) {
      return next.copyWith(state: PartnerLinkState.requested);
    }
    if (!link.approved) throw const PartnerCryptoException('not approved here');
    next = next.copyWith(state: PartnerLinkState.active);
    final seq = (row['reaction_seq'] as num? ?? 0).toInt();
    final sealed = row['reaction'];
    if (sealed is! String || !_isNews(next, seq, next.reactionSeq)) return next;
    final Map<String, dynamic> message;
    try {
      message = await _crypto.open(
        sealed,
        key: _secrets[link.id]!.keys!.reaction,
        kind: PartnerMessageKind.reaction,
        linkId: link.id,
        revision: seq,
      );
    } on PartnerCryptoException {
      return next.copyWith(
        reactionSeq: seq,
        reaction: null,
        reactionAt: null,
        readAs: PartnerLink.reader,
      );
    }
    final half = _half(message);
    if (half != null) await onSpace?.call(link.id, half);
    next = next.copyWith(reactionSeq: seq, readAs: PartnerLink.reader);
    // Without a phrase in it, or without wanting one, the last one stays.
    if (half != null && (!phrases || message['r'] == null)) return next;
    final reaction = PartnerReaction.fromId(message['r']);
    // A phrase that comes along again says when it was really sent.
    final said = message['ra'];
    return next.copyWith(
      reaction: reaction,
      reactionAt: reaction == null
          ? null
          : said is num
          ? _past(said.toInt())
          : parsePartnerTime(row['reaction_at']),
    );
  }

  /// A message with a higher number, or one that an older app has read without
  /// knowing about the shared space.
  static bool _isNews(PartnerLink link, int number, int seen) =>
      number > seen || (number == seen && link.readAs < PartnerLink.reader);

  static Map<String, dynamic>? _half(Map<String, dynamic> message) =>
      message['us'] is Map
      ? (message['us'] as Map).cast<String, dynamic>()
      : null;

  /// A time from another phone's clock. One in the future is shown as now.
  DateTime _past(int milliseconds) {
    final now = _clock();
    final latest = now.millisecondsSinceEpoch;
    return milliseconds < 0 || milliseconds > latest
        ? now
        : DateTime.fromMillisecondsSinceEpoch(milliseconds);
  }

  Future<PartnerLink> _partnerRow(
    PartnerLink link,
    PartnerLinkState state,
    Map<String, dynamic> row,
  ) async {
    var next = link.copyWith(
      expiresAt: parsePartnerTime(row['expires_at']),
      repliesAllowed: row['reactions_allowed'] != false,
    );
    // The reply to the first attempt was lost.
    if (!_secrets[link.id]!.offerSent) await _sendOffer(link.id);
    final key = _bytes(row['owner_key']);
    final nonce = _bytes(row['owner_nonce']);
    if (key == null || nonce == null) return next;
    next = await _agree(next, key, nonce);
    if (state != PartnerLinkState.active) return next;
    next = next.copyWith(state: PartnerLinkState.active);
    final sealed = row['ciphertext'];
    if (sealed is! String) {
      return next.copyWith(snapshot: null, updatedAt: null);
    }
    final revision = (row['revision'] as num? ?? 0).toInt();
    // An older message than one already opened is a replay, not news.
    if (revision < link.revision) return next;
    if (!_isNews(link, revision, link.revision) && link.updatedAt != null) {
      return next;
    }
    try {
      final message = await _crypto.open(
        sealed,
        key: _secrets[link.id]!.keys!.snapshot,
        kind: PartnerMessageKind.snapshot,
        linkId: link.id,
        revision: revision,
      );
      final snapshot = PartnerSnapshot.fromJson(message);
      if (_half(message) case final half?) await onSpace?.call(link.id, half);
      return next.copyWith(
        // Only the shared space: to the dashboard that is no update.
        snapshot: snapshot.isBare ? null : snapshot,
        phrasesOff: message['rx'] == 0,
        updatedAt: parsePartnerTime(row['published_at']),
        revision: revision,
        readAs: PartnerLink.reader,
      );
    } on PartnerCryptoException {
      return next;
    } on FormatException {
      return next;
    }
  }

  /// Fixes the other phone's key on first sight and derives the shared keys.
  /// A different key later means somebody is in between.
  Future<PartnerLink> _agree(
    PartnerLink link,
    Uint8List key,
    Uint8List nonce,
  ) async {
    final secret = _secrets[link.id]!;
    if (secret.keys != null) {
      if (!_equal(secret.peerKey, key) || !_equal(secret.peerNonce, nonce)) {
        throw const PartnerCryptoException('key changed');
      }
      return link.copyWith(
        keysReady: true,
        safetyNumber: secret.keys!.safetyNumber,
      );
    }
    if (!link.isOwner &&
        await _crypto.commitment(key, nonce) != secret.commitment) {
      throw const PartnerCryptoException('commitment does not match');
    }
    final offer = secret.offer;
    final keys = await _crypto.agree(
      linkId: link.id,
      ownSeed: offer.seed,
      ownerKey: link.isOwner ? offer.publicKey : key,
      ownerNonce: link.isOwner ? offer.nonce : nonce,
      partnerKey: link.isOwner ? key : offer.publicKey,
      partnerNonce: link.isOwner ? nonce : offer.nonce,
    );
    _secrets[link.id] = secret.copyWith(
      peerKey: key,
      peerNonce: nonce,
      keys: keys,
    );
    // Saved before the owner's key is shown, so a restart cannot be offered a
    // second, different key for the same request.
    await _save();
    return link.copyWith(keysReady: true, safetyNumber: keys.safetyNumber);
  }

  // ── Sending ───────────────────────────────────────────────────────────────

  /// What [snapshot] says, without when it was made. Equal prints need no
  /// second upload.
  static String fingerprint(PartnerSnapshot snapshot, {bool phrases = true}) =>
      digest.sha256
          .convert(
            utf8.encode(
              jsonEncode({
                ...snapshot.toJson()
                  ..remove('c')
                  ..remove('x'),
                if (!phrases) 'rx': 0,
              }),
            ),
          )
          .toString();

  /// Sends [snapshot], and the owner's half of the shared [space] with it. The
  /// space is added here and nowhere else, so it cannot reach a one-off code or
  /// the preview.
  ///
  /// True when the space went along. If both together are too large the
  /// snapshot goes alone: what two people wrote must never hold up an update.
  Future<bool> publish(
    String id,
    PartnerSnapshot snapshot, {
    Map<String, Object?>? space,
    bool phrases = true,
  }) async {
    final alone = snapshot.toJson();
    final both = {
      ...alone,
      if (space != null) 'us': space,
      if (!phrases) 'rx': 0,
    };
    final carries =
        space != null &&
        utf8.encode(jsonEncode(both)).length <= PartnerCrypto.largest;
    // A stale answer means the server's number moved on; the second try uses it.
    for (var attempt = 0; attempt < 2; attempt++) {
      final link = _links[id];
      if (link == null || !link.isActive || !link.approved) return false;
      final revision = link.revision + 1;
      final reply = _map(
        await api.call('publish', {
          'p_link_id': id,
          'p_revision': revision,
          'p_ciphertext': await _crypto.seal(
            carries ? both : alone,
            pad: carries ? PartnerCrypto.spacePadding : null,
            key: _secrets[id]!.keys!.snapshot,
            kind: PartnerMessageKind.snapshot,
            linkId: id,
            revision: revision,
          ),
        }),
      );
      switch (reply['status']) {
        case 'ok':
          await _put(
            link.copyWith(
              revision: revision,
              paused: false,
              publishedHash: fingerprint(snapshot, phrases: phrases),
              lastSentAt: _clock(),
            ),
          );
          return carries;
        case 'stale':
          await _put(
            link.copyWith(revision: _max(revision, reply['revision'])),
          );
        case 'ended':
          _end(id);
          await _save();
          return false;
        default:
          throw const PartnerSyncException(
            'Too many updates at once. The next one will go out shortly.',
          );
      }
    }
    return false;
  }

  /// Removes what is stored for [id] and keeps the pairing.
  Future<void> pause(String id) async {
    final reply = _map(await api.call('pause', {'p_link_id': id}));
    final link = _links[id];
    if (link == null) return;
    if (reply['status'] == 'ended') {
      _end(id);
      await _save();
      return;
    }
    await _put(
      link.copyWith(
        paused: true,
        publishedHash: null,
        revision: _max(link.revision, reply['revision']),
      ),
    );
  }

  /// Ends [id] on the server. Safe to repeat.
  Future<void> unlink(String id) async {
    if (api.signedIn) await api.call('unlink', {'p_link_id': id});
  }

  /// Removes [id] and its keys from this phone at once.
  Future<void> forget(String id) async {
    _forget(id);
    await _save();
  }

  /// The fixed phrases one person may send in a day. The server allows far
  /// more messages, because the shared space uses the same way.
  static const phrasesPerDay = 5;

  /// False when the owner has switched phrases off or the day's limit is used.
  Future<bool> react(
    String id,
    PartnerReaction reaction, {
    Map<String, Object?>? space,
  }) async {
    final link = _links[id];
    if (link == null || !link.isActive || !link.reactionsAllowed) return false;
    final now = _clock();
    final today =
        link.phrasesOn != null &&
        link.phrasesOn!.year == now.year &&
        link.phrasesOn!.month == now.month &&
        link.phrasesOn!.day == now.day;
    final sent = today ? link.phrases : 0;
    if (sent >= phrasesPerDay) return false;
    final status = await reply(id, phrase: (reaction, now), space: space);
    if (status != ReplyStatus.sent && status != ReplyStatus.sentWithoutSpace) {
      return false;
    }
    await _put(_links[id]!.copyWith(phrasesOn: now, phrases: sent + 1));
    return true;
  }

  /// Sends the partner's one message: a [phrase], the partner's half of the
  /// shared [space], or both.
  ///
  /// The last phrase always goes along again with the time it was sent. There
  /// is one slot, so leaving it out would take it back.
  Future<ReplyStatus> reply(
    String id, {
    (PartnerReaction, DateTime)? phrase,
    Map<String, Object?>? space,
  }) async {
    for (var attempt = 0; attempt < 2; attempt++) {
      final link = _links[id];
      if (link == null || !link.isActive) return ReplyStatus.ended;
      final (reaction, at) =
          phrase ?? (link.reaction, link.reactionAt ?? _clock());
      final now = _clock().toUtc().millisecondsSinceEpoch;
      final seq = now > link.reactionSeq ? now : link.reactionSeq + 1;
      final Map<String, dynamic> answer;
      try {
        answer = _map(
          await api.call('react', {
            'p_link_id': id,
            'p_seq': seq,
            'p_ciphertext': await _crypto.seal(
              {
                if (reaction != null) 'r': reaction.name,
                if (space != null) ...{
                  if (reaction != null)
                    'ra': at.toUtc().millisecondsSinceEpoch,
                  'us': space,
                },
              },
              pad: space == null ? null : PartnerCrypto.spacePadding,
              key: _secrets[id]!.keys!.reaction,
              kind: PartnerMessageKind.reaction,
              linkId: id,
              revision: seq,
            ),
          }),
        );
      } on PartnerSyncException catch (e) {
        // A server from before migration 005 takes only the fixed phrases.
        if (space == null || e.message != 'Invalid message.') rethrow;
        await _put(link.copyWith(spaceRefusedAt: _clock()));
        if (phrase == null) return ReplyStatus.tooLarge;
        final alone = await reply(id, phrase: phrase);
        return alone == ReplyStatus.sent ? ReplyStatus.sentWithoutSpace : alone;
      }
      switch (answer['status']) {
        case 'ok':
          await _put(
            link.copyWith(
              reaction: reaction,
              reactionAt: reaction == null ? null : at,
              reactionSeq: seq,
              repliesAllowed: true,
              spaceRefusedAt: space == null ? link.spaceRefusedAt : null,
            ),
          );
          return ReplyStatus.sent;
        case 'stale':
          // This phone's clock went back. The server's number is ahead.
          await _put(link.copyWith(reactionSeq: _max(seq, answer['seq'])));
        case 'off':
          await _put(link.copyWith(repliesAllowed: false));
          return ReplyStatus.off;
        case 'ended':
          return ReplyStatus.ended;
        default:
          return ReplyStatus.limited;
      }
    }
    return ReplyStatus.limited;
  }

  /// Whether the server may take messages from the partner's side at all.
  Future<void> allowReactions(String id, {required bool allowed}) async {
    await api.call('allow_reactions', {'p_link_id': id, 'p_allowed': allowed});
    final link = _links[id];
    if (link != null) await _put(link.copyWith(repliesAllowed: allowed));
  }

  // ── Identity ──────────────────────────────────────────────────────────────

  Future<void> _signIn() async {
    if (!available) {
      throw const PartnerSyncException(
        'Live sharing is not available in this version.',
      );
    }
    await api.signIn();
  }

  /// The server does not know this phone any more, so no link can continue. A
  /// new code makes a new identity.
  Future<void> _identityLost() async {
    for (final link in links) {
      _finish(link);
    }
    await api.signOut();
    await _save();
  }

  /// Deletes this phone's identity and every link of it on the server.
  Future<void> deleteIdentity() => api.call('delete_me');

  void close() {
    _closed = true;
    api.close();
  }

  static int _max(int a, Object? b) =>
      b is num && b.toInt() > a ? b.toInt() : a;

  static Uint8List? _bytes(Object? value) {
    if (value is! String) return null;
    try {
      return base64.decode(value);
    } on FormatException {
      return null;
    }
  }

  static bool _equal(List<int>? a, List<int> b) {
    if (a == null || a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

/// How sending the partner's message went.
enum ReplyStatus {
  sent,

  /// The phrase went out; the server is too old for the shared space.
  sentWithoutSpace,
  tooLarge,

  /// The owner takes no messages.
  off,

  /// Too many this hour. Tried again with the next sync.
  limited,
  ended,
}

/// The private side of one link. Lives in secure storage only.
class _Secret {
  const _Secret({
    required this.offer,
    this.commitment,
    this.offerSent = false,
    this.peerKey,
    this.peerNonce,
    this.keys,
  });

  final PartnerKeyOffer offer;

  /// Partner: what the owner's key must hash to.
  final String? commitment;
  final bool offerSent;
  final Uint8List? peerKey;
  final Uint8List? peerNonce;
  final PartnerSessionKeys? keys;

  _Secret copyWith({
    bool? offerSent,
    Uint8List? peerKey,
    Uint8List? peerNonce,
    PartnerSessionKeys? keys,
  }) => _Secret(
    offer: offer,
    commitment: commitment,
    offerSent: offerSent ?? this.offerSent,
    peerKey: peerKey ?? this.peerKey,
    peerNonce: peerNonce ?? this.peerNonce,
    keys: keys ?? this.keys,
  );

  Map<String, Object?> toJson() => {
    'seed': base64.encode(offer.seed),
    'key': base64.encode(offer.publicKey),
    'nonce': base64.encode(offer.nonce),
    'commitment': commitment,
    'sent': offerSent,
    if (peerKey != null) 'peer_key': base64.encode(peerKey!),
    if (peerNonce != null) 'peer_nonce': base64.encode(peerNonce!),
    if (keys != null) ...{
      'snapshot': base64.encode(keys!.snapshot),
      'reaction': base64.encode(keys!.reaction),
      'safety': keys!.safetyNumber,
    },
  };

  factory _Secret.fromJson(Map<String, dynamic> j) {
    Uint8List? bytes(String k) =>
        j[k] == null ? null : base64.decode(j[k] as String);
    return _Secret(
      offer: PartnerKeyOffer(
        seed: bytes('seed')!,
        publicKey: bytes('key')!,
        nonce: bytes('nonce')!,
      ),
      commitment: j['commitment'] as String?,
      offerSent: j['sent'] == true,
      peerKey: bytes('peer_key'),
      peerNonce: bytes('peer_nonce'),
      keys: bytes('snapshot') == null
          ? null
          : PartnerSessionKeys(
              snapshot: bytes('snapshot')!,
              reaction: bytes('reaction')!,
              safetyNumber: j['safety'] as String,
            ),
    );
  }
}
