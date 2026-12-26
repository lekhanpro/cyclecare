import 'package:cyclecare/features/partner/domain/partner_about.dart';
import 'package:cyclecare/features/partner/domain/partner_share_code.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('"About me" stays when the estimated dates are over', () {
    final today = DateTime(2026, 12, 27);
    final about = {AboutLine.values.first: 'Dal and rice'};
    final then = PartnerSnapshot(
      createdAt: DateTime(2026, 12, 10),
      expiresAt: DateTime(2027, 1, 10),
      cycleDay: 25,
      nextPeriod: DateTime(2026, 12, 14),
      about: about,
    ).asOf(today);
    expect(then.noEstimate, isTrue);
    expect(then.cycleDay, isNull);
    expect(then.about, about);
  });
}
