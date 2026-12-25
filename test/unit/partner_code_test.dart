import 'package:cyclecare/features/partner/domain/partner_code.dart';
import 'package:cyclecare/features/partner/domain/partner_share_code.dart';
import 'package:cyclecare/features/partner/partner_flows.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  String? live(String text) {
    final code = findPartnerCode(text);
    return code?.kind == PartnerCodeKind.live ? code!.value : null;
  }

  test('a code is read however it is typed', () {
    for (final text in [
      'K7QM-4XPD',
      'k7qm4xpd',
      ' k7qm 4xpd ',
      'K7QM\n4XPD',
      'K7QM – 4XPD',
    ]) {
      expect(live(text), 'K7QM4XPD', reason: text);
    }
    expect(live('oIlL-0000'), '01110000', reason: 'O is 0; I and L are 1');
    expect(formatPairingCode('K7QM4XPD'), 'K7QM-4XPD');
  });

  test('too short, too long or impossible codes are not codes', () {
    for (final text in ['', 'K7QM', 'K7QM-4XP', 'K7QM-4XPDA', 'UUUU-UUUU', 'hello there']) {
      expect(findPartnerCode(text), isNull, reason: text);
    }
  });

  test('regression B6: the whole message can be pasted', () {
    expect(live(partnerInviteMessage('K7QM4XPD')), 'K7QM4XPD');
    expect(
      live('Our long-term plan: here you go K7QM-4XPD, love you'),
      'K7QM4XPD',
      reason: 'a hyphenated word is not preferred over the code',
    );
  });

  test('a one-off code is found inside its message, even when wrapped', () {
    final now = DateTime.now();
    final snapshot = PartnerSnapshot(
      createdAt: now,
      expiresAt: now.add(const Duration(days: 7)),
      note: 'Pizza >> tonight?~~',
    );
    final code = encodeShareCode(snapshot);
    final message = partnerShareMessage(code, snapshot.expiresAt);
    final wrapped = message.replaceFirst(
      code,
      '${code.substring(0, 20)}\n${code.substring(20)}\nsent from my phone',
    );
    for (final text in [code, message, wrapped]) {
      final found = findPartnerCode(text)!;
      expect(found.kind, PartnerCodeKind.snapshot);
      expect(decodeShareCode(found.value).note, 'Pizza >> tonight?~~');
    }
  });

  test('an invitation from 2.4 is recognised as outdated', () {
    final code = findPartnerCode('Accept: CCLINK-${'ab' * 24}');
    expect(code!.kind, PartnerCodeKind.outdated);
  });
}
