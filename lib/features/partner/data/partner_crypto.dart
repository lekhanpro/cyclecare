import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Partner encryption
//
// Two phones agree a key through a server that must not learn it.
//
//  1. The owner's phone makes an X25519 key pair and a nonce, and sends the
//     server only SHA-256(key, nonce): the commitment.
//  2. The joining phone redeems the code, receives the commitment, and only
//     then sends its own fresh public key and nonce.
//  3. The owner's phone now reveals its key and nonce. The joining phone checks
//     them against the commitment.
//  4. Both derive the same keys: HKDF-SHA256 over the X25519 secret, salted
//     with a hash of everything exchanged. One key per direction.
//  5. Both can show the same six digits, taken from that same hash.
//
// The server passes the keys along, so a dishonest server could swap them.
// Comparing the digits catches that: the commitment forces it to choose its
// keys before it can know what digits they give, so one try succeeds once in a
// million. If nobody compares, the exchange is only as honest as the server.
//
// Messages are AES-256-GCM with a random 96-bit nonce. Link id, kind and
// revision are bound as associated data, so a message cannot be replayed on
// another link or under another number.
//
// Not covered: a dishonest app build, an unlocked phone, or what somebody does
// with what they have seen. The pairing keys are fixed for a link's life, so
// whoever takes a phone's secure storage can read that link's stored messages.
// ─────────────────────────────────────────────────────────────────────────────

enum PartnerMessageKind { snapshot, reaction }

class PartnerCryptoException implements Exception {
  const PartnerCryptoException(this.reason);
  final String reason;
  @override
  String toString() => 'PartnerCryptoException($reason)';
}

/// One phone's half of the exchange.
class PartnerKeyOffer {
  const PartnerKeyOffer({
    required this.seed,
    required this.publicKey,
    required this.nonce,
  });

  /// The private half. Never leaves secure storage.
  final Uint8List seed;
  final Uint8List publicKey;
  final Uint8List nonce;
}

/// What both phones hold once the exchange is complete.
class PartnerSessionKeys {
  const PartnerSessionKeys({
    required this.snapshot,
    required this.reaction,
    required this.safetyNumber,
  });
  final Uint8List snapshot;
  final Uint8List reaction;

  /// Six digits, identical on both phones unless a key was swapped.
  final String safetyNumber;
}

class PartnerCrypto {
  PartnerCrypto({Random? random}) : _random = random ?? Random.secure();

  static const _label = 'cyclecare/partner/1';

  /// Snapshots are padded to a multiple of this, so the size of a message does
  /// not say how much is being shared.
  static const padding = 1024;

  /// Messages that carry a shared space, in either direction, are padded in
  /// larger steps: a line more or less must not show.
  static const spacePadding = 4096;

  /// The most a message may hold before padding, so that it stays under the
  /// server's 24,000 characters.
  static const largest = 4 * spacePadding - 1;

  final Random _random;
  final _exchange = X25519();
  final _hash = Sha256();
  final _cipher = AesGcm.with256bits();

  Uint8List _bytes(int n) =>
      Uint8List.fromList([for (var i = 0; i < n; i++) _random.nextInt(256)]);

  Future<PartnerKeyOffer> newOffer() async {
    final seed = _bytes(32);
    final pair = await _exchange.newKeyPairFromSeed(seed);
    final public = await pair.extractPublicKey();
    return PartnerKeyOffer(
      seed: seed,
      publicKey: Uint8List.fromList(public.bytes),
      nonce: _bytes(16),
    );
  }

  /// The owner's promise of a key it has not shown yet, as lower-case hex.
  Future<String> commitment(List<int> publicKey, List<int> nonce) async {
    final digest = await _digest('commit', [publicKey, nonce]);
    return [
      for (final b in digest) b.toRadixString(16).padLeft(2, '0'),
    ].join();
  }

  /// Every part is length-prefixed, so no two different inputs hash alike.
  Future<List<int>> _digest(String purpose, List<List<int>> parts) async {
    final b = BytesBuilder();
    for (final part in [utf8.encode('$_label/$purpose'), ...parts]) {
      b.add([part.length >> 8, part.length & 0xff]);
      b.add(part);
    }
    return (await _hash.hash(b.toBytes())).bytes;
  }

  Future<PartnerSessionKeys> agree({
    required String linkId,
    required List<int> ownSeed,
    required List<int> ownerKey,
    required List<int> ownerNonce,
    required List<int> partnerKey,
    required List<int> partnerNonce,
  }) async {
    if (ownerKey.length != 32 ||
        partnerKey.length != 32 ||
        ownerNonce.length != 16 ||
        partnerNonce.length != 16) {
      throw const PartnerCryptoException('malformed key');
    }
    final pair = await _exchange.newKeyPairFromSeed(ownSeed);
    final mine = (await pair.extractPublicKey()).bytes;
    final isOwner = _same(mine, ownerKey);
    if (!isOwner && !_same(mine, partnerKey)) {
      throw const PartnerCryptoException('own key is missing');
    }
    if (_same(ownerKey, partnerKey)) {
      throw const PartnerCryptoException('reflected key');
    }
    final shared = await (await _exchange.sharedSecretKey(
      keyPair: pair,
      remotePublicKey: SimplePublicKey(
        isOwner ? partnerKey : ownerKey,
        type: KeyPairType.x25519,
      ),
    )).extractBytes();
    // A low-order point gives an all-zero secret that anybody can compute.
    if (shared.every((b) => b == 0)) {
      throw const PartnerCryptoException('weak key');
    }
    final transcript = await _digest('transcript', [
      utf8.encode(linkId),
      ownerKey,
      ownerNonce,
      partnerKey,
      partnerNonce,
    ]);
    Future<Uint8List> derive(PartnerMessageKind kind) async {
      final key = await Hkdf(hmac: Hmac.sha256(), outputLength: 32).deriveKey(
        secretKey: SecretKey(shared),
        nonce: transcript,
        info: utf8.encode('$_label/${kind.name}'),
      );
      return Uint8List.fromList(await key.extractBytes());
    }

    final digits = await _digest('safety', [transcript]);
    var number = 0;
    for (final b in digits.take(6)) {
      number = number * 256 + b;
    }
    return PartnerSessionKeys(
      snapshot: await derive(PartnerMessageKind.snapshot),
      reaction: await derive(PartnerMessageKind.reaction),
      safetyNumber: (number % 1000000).toString().padLeft(6, '0'),
    );
  }

  static List<int> _context(
    PartnerMessageKind kind,
    String linkId,
    int revision,
  ) => utf8.encode('$_label|${kind.name}|$linkId|$revision');

  /// Encrypts [message] as base64 of nonce, ciphertext and tag. Padded to a
  /// multiple of [pad]; snapshots always are. A phrase of the fixed four on its
  /// own is not, because it has to fit the small slot of older servers.
  Future<String> seal(
    Map<String, Object?> message, {
    required List<int> key,
    required PartnerMessageKind kind,
    required String linkId,
    required int revision,
    int? pad,
  }) async {
    var clear = utf8.encode(jsonEncode(message));
    pad ??= kind == PartnerMessageKind.snapshot ? padding : null;
    if (pad != null) {
      // Spaces after a JSON value are not part of it, so nothing to strip.
      final size = (clear.length ~/ pad + 1) * pad;
      clear = Uint8List(size)
        ..fillRange(0, size, 0x20)
        ..setAll(0, clear);
    }
    final box = await _cipher.encrypt(
      clear,
      secretKey: SecretKey(key),
      nonce: _bytes(12),
      aad: _context(kind, linkId, revision),
    );
    return base64.encode(box.concatenation());
  }

  /// Decrypts and authenticates. Throws [PartnerCryptoException] if the
  /// message was altered, moved or made with another key.
  Future<Map<String, dynamic>> open(
    String sealed, {
    required List<int> key,
    required PartnerMessageKind kind,
    required String linkId,
    required int revision,
  }) async {
    try {
      final clear = await _cipher.decrypt(
        SecretBox.fromConcatenation(
          base64.decode(sealed),
          nonceLength: 12,
          macLength: 16,
        ),
        secretKey: SecretKey(key),
        aad: _context(kind, linkId, revision),
      );
      return (jsonDecode(utf8.decode(clear)) as Map).cast<String, dynamic>();
    } catch (_) {
      throw const PartnerCryptoException('message could not be opened');
    }
  }

  static bool _same(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var difference = 0;
    for (var i = 0; i < a.length; i++) {
      difference |= a[i] ^ b[i];
    }
    return difference == 0;
  }
}
