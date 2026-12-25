import 'partner_help.dart';
import 'partner_share_code.dart';

/// Which end of a link this phone is.
enum PartnerRole { owner, partner }

enum PartnerLinkState {
  /// The owner has a code that nobody has used yet.
  invited,

  /// A code was used; the owner has not answered.
  requested,
  active,

  /// Over, for whatever reason. The app never says which side ended it.
  ended,
}

/// One connection between this phone and another, as this phone knows it.
class PartnerLink {
  const PartnerLink({
    required this.id,
    required this.role,
    required this.state,
    this.name = '',
    this.code,
    this.codeExpiresAt,
    this.keysReady = false,
    this.safetyNumber,
    this.approved = false,
    this.paused = false,
    this.revision = 0,
    this.publishedHash,
    this.lastSentAt,
    this.snapshot,
    this.updatedAt,
    this.reactionsAllowed = true,
    this.reaction,
    this.reactionAt,
    this.reactionSeq = 0,
    this.expiresAt,
  });

  final String id;
  final PartnerRole role;
  final PartnerLinkState state;

  /// The name the other person typed (owner's side only).
  final String name;

  /// Owner, while [PartnerLinkState.invited]: eight characters, no dash.
  final String? code;
  final DateTime? codeExpiresAt;

  /// The keys are agreed, so the owner can approve.
  final bool keysReady;

  /// Six digits that match on both phones unless a key was swapped.
  final String? safetyNumber;

  /// The owner said yes on this phone. Nothing is ever sent without it, even
  /// if the server claims the link is active.
  final bool approved;

  /// Owner: nothing is stored on the server for this link right now.
  final bool paused;

  /// The highest message number seen or sent. Lower ones are ignored.
  final int revision;

  /// Owner: fingerprint of the last snapshot sent, to skip identical uploads.
  final String? publishedHash;
  final DateTime? lastSentAt;

  /// Partner: the newest update, or null when there is none to show.
  final PartnerSnapshot? snapshot;
  final DateTime? updatedAt;

  final bool reactionsAllowed;

  /// Owner: the last phrase received. Partner: the last phrase sent.
  final PartnerReaction? reaction;
  final DateTime? reactionAt;
  final int reactionSeq;
  final DateTime? expiresAt;

  bool get isOwner => role == PartnerRole.owner;
  bool get isActive => state == PartnerLinkState.active;
  bool get isPairing =>
      state == PartnerLinkState.invited || state == PartnerLinkState.requested;

  static const Object _keep = Object();

  PartnerLink copyWith({
    PartnerLinkState? state,
    String? name,
    Object? code = _keep,
    Object? codeExpiresAt = _keep,
    bool? keysReady,
    String? safetyNumber,
    bool? approved,
    bool? paused,
    int? revision,
    Object? publishedHash = _keep,
    DateTime? lastSentAt,
    Object? snapshot = _keep,
    Object? updatedAt = _keep,
    bool? reactionsAllowed,
    Object? reaction = _keep,
    Object? reactionAt = _keep,
    int? reactionSeq,
    DateTime? expiresAt,
  }) => PartnerLink(
    id: id,
    role: role,
    state: state ?? this.state,
    name: name ?? this.name,
    code: identical(code, _keep) ? this.code : code as String?,
    codeExpiresAt: identical(codeExpiresAt, _keep)
        ? this.codeExpiresAt
        : codeExpiresAt as DateTime?,
    keysReady: keysReady ?? this.keysReady,
    safetyNumber: safetyNumber ?? this.safetyNumber,
    approved: approved ?? this.approved,
    paused: paused ?? this.paused,
    revision: revision ?? this.revision,
    publishedHash: identical(publishedHash, _keep)
        ? this.publishedHash
        : publishedHash as String?,
    lastSentAt: lastSentAt ?? this.lastSentAt,
    snapshot: identical(snapshot, _keep)
        ? this.snapshot
        : snapshot as PartnerSnapshot?,
    updatedAt: identical(updatedAt, _keep)
        ? this.updatedAt
        : updatedAt as DateTime?,
    reactionsAllowed: reactionsAllowed ?? this.reactionsAllowed,
    reaction: identical(reaction, _keep)
        ? this.reaction
        : reaction as PartnerReaction?,
    reactionAt: identical(reactionAt, _keep)
        ? this.reactionAt
        : reactionAt as DateTime?,
    reactionSeq: reactionSeq ?? this.reactionSeq,
    expiresAt: expiresAt ?? this.expiresAt,
  );

  /// The same link with nothing left in it but the fact that it is over.
  PartnerLink ended() => PartnerLink(
    id: id,
    role: role,
    state: PartnerLinkState.ended,
    name: name,
    revision: revision,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'role': role.name,
    'state': state.name,
    'name': name,
    'code': code,
    'code_expires_at': codeExpiresAt?.toUtc().toIso8601String(),
    'keys_ready': keysReady,
    'safety': safetyNumber,
    'approved': approved,
    'paused': paused,
    'revision': revision,
    'hash': publishedHash,
    'last_sent_at': lastSentAt?.toUtc().toIso8601String(),
    'snapshot': snapshot?.toJson(),
    'updated_at': updatedAt?.toUtc().toIso8601String(),
    'reactions_allowed': reactionsAllowed,
    'reaction': reaction?.name,
    'reaction_at': reactionAt?.toUtc().toIso8601String(),
    'reaction_seq': reactionSeq,
    'expires_at': expiresAt?.toUtc().toIso8601String(),
  };

  static PartnerLink fromJson(Map<String, dynamic> j) {
    DateTime? time(String k) => parsePartnerTime(j[k]);
    PartnerSnapshot? snapshot;
    try {
      if (j['snapshot'] case final Map<String, dynamic> s) {
        snapshot = PartnerSnapshot.fromJson(s);
      }
    } on FormatException {
      snapshot = null;
    }
    return PartnerLink(
      id: j['id'] as String,
      role: PartnerRole.values.byName(j['role'] as String),
      state: PartnerLinkState.values.byName(j['state'] as String),
      name: j['name'] as String? ?? '',
      code: j['code'] as String?,
      codeExpiresAt: time('code_expires_at'),
      keysReady: j['keys_ready'] == true,
      safetyNumber: j['safety'] as String?,
      approved: j['approved'] == true,
      paused: j['paused'] == true,
      revision: (j['revision'] as num? ?? 0).toInt(),
      publishedHash: j['hash'] as String?,
      lastSentAt: time('last_sent_at'),
      snapshot: snapshot,
      updatedAt: time('updated_at'),
      reactionsAllowed: j['reactions_allowed'] != false,
      reaction: PartnerReaction.fromId(j['reaction']),
      reactionAt: time('reaction_at'),
      reactionSeq: (j['reaction_seq'] as num? ?? 0).toInt(),
      expiresAt: time('expires_at'),
    );
  }
}

DateTime? parsePartnerTime(Object? value) =>
    value is String ? DateTime.tryParse(value)?.toLocal() : null;
