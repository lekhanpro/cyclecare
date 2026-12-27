import 'package:shared_preferences/shared_preferences.dart';

import '../data/partner_storage.dart';

/// Which space the app opens on. True: the partner's dashboard.
Future<void> setPartnerStart({required bool partner}) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setBool(PartnerKeys.startAsPartner, partner);
}

/// After a code was opened: a phone that tracks nothing opens on the dashboard from
/// now on. Somebody with a cycle of their own keeps their own start.
Future<void> startAsPartnerIfNothingElse({required bool onboarded}) async {
  if (!onboarded) await setPartnerStart(partner: true);
}

/// Whether somebody without a code asked to see the dashboard all the same.
Future<bool> partnerLooksAround() async =>
    (await SharedPreferences.getInstance()).getBool(PartnerKeys.lookAround) ??
    false;

/// "Just look around": the dashboard without a code, now and at the next start.
Future<void> lookAroundAsPartner() async {
  await (await SharedPreferences.getInstance()).setBool(
    PartnerKeys.lookAround,
    true,
  );
  await setPartnerStart(partner: true);
}
