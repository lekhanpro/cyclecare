import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../domain/relax_mix.dart';

/// The last mix and sleep timer, so Relax opens as it was left. A choice, not
/// a health record, but it is the person's own, so it is in the backup.
class RelaxStore {
  static const storageKey = 'cc.relax.mix.v1';

  Future<RelaxMix> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(storageKey);
    if (raw == null) return const RelaxMix();
    try {
      return RelaxMix.fromJson(jsonDecode(raw));
    } on FormatException {
      return const RelaxMix();
    }
  }

  Future<void> save(RelaxMix mix) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(storageKey, jsonEncode(mix.toJson()));
  }
}
