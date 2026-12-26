import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/partner_storage.dart';
import '../domain/partner_about.dart';
import 'partner_erase.dart';

/// What a partner wrote down themself, by asking, under the same lines as "About
/// me". By dashboard, so that the words about one person never stand beside
/// another. On this phone only: never sent, never in a backup.
typedef PartnerAboutNotes = Map<String, Map<AboutLine, String>>;

/// The dashboard of a partner who has no code.
const String noCodeDashboard = 'none';

final partnerAboutNotesProvider =
    AsyncNotifierProvider<PartnerAboutNotesController, PartnerAboutNotes>(
      PartnerAboutNotesController.new,
    );

class PartnerAboutNotesController extends AsyncNotifier<PartnerAboutNotes> {
  static const storageKey = PartnerKeys.aboutNotes;

  @override
  Future<PartnerAboutNotes> build() async {
    rebuildAfterErase(ref);
    await partnerEraseSettled();
    final raw = (await SharedPreferences.getInstance()).getString(storageKey);
    if (raw == null) return const {};
    try {
      return {
        for (final MapEntry(:key, :value) in (jsonDecode(raw) as Map).entries)
          if (AboutLine.read(value) case final lines when lines.isNotEmpty)
            key as String: lines,
      };
    } catch (_) {
      return const {};
    }
  }

  Future<void> save(String dashboard, Map<AboutLine, String> lines) async {
    final kept = AboutLine.read(AboutLine.write(lines));
    await _write({
      for (final MapEntry(:key, :value) in (await future).entries)
        if (key != dashboard) key: value,
      if (kept.isNotEmpty) dashboard: kept,
    });
  }

  /// Connecting takes along what was written before there was a code.
  Future<void> bring(String dashboard) async {
    final all = await future;
    final before = all[noCodeDashboard];
    if (before == null) return;
    await _write({
      for (final MapEntry(:key, :value) in all.entries)
        if (key != noCodeDashboard) key: value,
      dashboard: {...before, ...?all[dashboard]},
    });
  }

  /// Goes with the dashboard it was about.
  Future<void> forget(String dashboard) => save(dashboard, const {});

  Future<void> _write(PartnerAboutNotes next) async {
    final previous = state;
    state = AsyncData(next);
    final prefs = await SharedPreferences.getInstance();
    final saved = next.isEmpty
        ? await prefs.remove(storageKey)
        : await prefs.setString(
            storageKey,
            jsonEncode({
              for (final MapEntry(:key, :value) in next.entries)
                key: AboutLine.write(value),
            }),
          );
    if (!saved) {
      state = previous;
      throw StateError('Could not save what you wrote');
    }
  }
}
