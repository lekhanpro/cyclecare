import 'dart:convert';
import 'dart:typed_data';

import 'package:cyclecare/features/partner/data/partner_crypto.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final crypto = PartnerCrypto();
  late PartnerKeyOffer owner;
  late PartnerKeyOffer partner;

  setUp(() async {
    owner = await crypto.newOffer();
    partner = await crypto.newOffer();
  });

  Future<PartnerSessionKeys> agree(
    PartnerKeyOffer own, {
    PartnerKeyOffer? asOwner,
    PartnerKeyOffer? asPartner,
    String link = 'link',
  }) => crypto.agree(
    linkId: link,
    ownSeed: own.seed,
    ownerKey: (asOwner ?? owner).publicKey,
    ownerNonce: (asOwner ?? owner).nonce,
    partnerKey: (asPartner ?? partner).publicKey,
    partnerNonce: (asPartner ?? partner).nonce,
  );

  test('both phones derive the same keys and the same six digits', () async {
    final a = await agree(owner);
    final b = await agree(partner);
    expect(a.snapshot, b.snapshot);
    expect(a.reaction, b.reaction);
    expect(a.snapshot, isNot(a.reaction), reason: 'one key per direction');
    expect(a.safetyNumber, b.safetyNumber);
    expect(a.safetyNumber, matches(r'^\d{6}$'));
    final other = await agree(owner, link: 'another');
    expect(other.snapshot, isNot(a.snapshot), reason: 'bound to the link');
  });

  test('swapping a key changes the digits and breaks the commitment', () async {
    final middle = await crypto.newOffer();
    final promised = await crypto.commitment(owner.publicKey, owner.nonce);
    expect(
      await crypto.commitment(middle.publicKey, middle.nonce),
      isNot(promised),
    );
    expect(
      await crypto.commitment(owner.publicKey, middle.nonce),
      isNot(promised),
    );
    // The server sits in between with its own key on both sides.
    final seenByOwner = await agree(owner, asPartner: middle);
    final seenByPartner = await agree(partner, asOwner: middle);
    expect(seenByOwner.safetyNumber, isNot(seenByPartner.safetyNumber));
  });

  test('a message opens only unchanged, on its own link and number', () async {
    final keys = await agree(owner);
    Future<String> seal() => crypto.seal(
      {'m': 'Calm'},
      key: keys.snapshot,
      kind: PartnerMessageKind.snapshot,
      linkId: 'link',
      revision: 3,
    );
    final sealed = await seal();
    Future<Map<String, dynamic>> open({
      String? text,
      List<int>? key,
      PartnerMessageKind kind = PartnerMessageKind.snapshot,
      String link = 'link',
      int revision = 3,
    }) => crypto.open(
      text ?? sealed,
      key: key ?? keys.snapshot,
      kind: kind,
      linkId: link,
      revision: revision,
    );
    expect(await open(), {'m': 'Calm'});
    final bytes = base64.decode(sealed);
    bytes[20] ^= 1;
    final rejected = throwsA(isA<PartnerCryptoException>());
    await expectLater(open(text: base64.encode(bytes)), rejected);
    await expectLater(open(text: 'AAAA'), rejected);
    await expectLater(open(revision: 4), rejected);
    await expectLater(open(link: 'other'), rejected);
    await expectLater(open(kind: PartnerMessageKind.reaction), rejected);
    await expectLater(open(key: keys.reaction), rejected);
    expect(await seal(), isNot(sealed), reason: 'a fresh nonce every time');
  });

  test('the size of a snapshot does not say how much is shared', () async {
    final keys = await agree(owner);
    Future<int> size(Map<String, Object?> m) async => (await crypto.seal(
      m,
      key: keys.snapshot,
      kind: PartnerMessageKind.snapshot,
      linkId: 'link',
      revision: 1,
    )).length;
    expect(await size({}), await size({'no': 'x' * 280, 'm': 'Tired, Calm'}));
  });

  test('keys an attacker could compute are refused', () async {
    final rejected = throwsA(isA<PartnerCryptoException>());
    final zero = PartnerKeyOffer(
      seed: Uint8List(32),
      publicKey: Uint8List(32),
      nonce: Uint8List(16),
    );
    await expectLater(agree(owner, asPartner: zero), rejected);
    await expectLater(agree(owner, asPartner: owner), rejected);
    await expectLater(
      agree(await crypto.newOffer()),
      rejected,
      reason: 'neither public key belongs to this phone',
    );
  });
}
