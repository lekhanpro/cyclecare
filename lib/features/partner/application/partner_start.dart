import 'package:shared_preferences/shared_preferences.dart';

import '../data/partner_storage.dart';

/// Which space the app opens on. True: the partner's dashboard.
Future<void> setPartnerStart({required bool partner}) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setBool(PartnerKeys.startAsPartner, partner);
}
