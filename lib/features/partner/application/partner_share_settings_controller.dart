import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/partner_share_settings.dart';
import 'partner_live_controller.dart';

/// Owner-side partner sharing settings, persisted locally.
///
/// v2 lives under [storageKey] as one JSON record. On first load a phone with
/// only the v1 switches is migrated (see [migrateLegacyPartnerSettings]); the
/// v1 keys are left in place, so an older app version still reads them.
class PartnerShareSettingsController
    extends AsyncNotifier<PartnerShareSettings> {
  static const storageKey = 'cc.partner.share_settings.v2';

  @override
  Future<PartnerShareSettings> build() async {
    final prefs = await SharedPreferences.getInstance();
    final stored = PartnerShareSettings.decode(prefs.getString(storageKey));
    if (stored != null) return stored;
    final migrated = migrateLegacyPartnerSettings(
      readBool: prefs.getBool,
      readString: prefs.getString,
      now: DateTime.now(),
    );
    if (migrated.isSetUp || migrated.note.isNotEmpty) {
      await prefs.setString(storageKey, migrated.encode());
    }
    return migrated;
  }

  PartnerShareSettings get _current =>
      state.valueOrNull ?? const PartnerShareSettings();

  Future<void> _save(PartnerShareSettings next) async {
    final previous = state;
    state = AsyncData(next);
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(storageKey, next.encode())) {
      state = previous;
      throw StateError('Could not save partner sharing settings');
    }
  }

  /// Completes setup: the categories the owner kept ticked, and the moment
  /// they confirmed the consent box. Sharing starts unpaused.
  Future<void> completeSetup({
    required Set<PartnerCategory> categories,
    required String partnerName,
    required PartnerHistoryWindow historyWindow,
  }) {
    final nameError = PartnerShareSettings.validateName(partnerName);
    if (nameError != null) throw ArgumentError(nameError);
    return _save(
      _current.copyWith(
        categories: categories,
        partnerName: partnerName.trim(),
        historyWindow: historyWindow,
        paused: false,
        consentedAt: DateTime.now(),
      ),
    );
  }

  Future<void> setCategory(PartnerCategory category, bool on) {
    final next = {..._current.categories};
    on ? next.add(category) : next.remove(category);
    return _save(_current.copyWith(categories: next));
  }

  Future<void> setHistoryWindow(PartnerHistoryWindow window) =>
      _save(_current.copyWith(historyWindow: window));

  Future<void> setNote(String note) {
    final error = PartnerShareSettings.validateNote(note);
    if (error != null) throw ArgumentError(error);
    return _save(_current.copyWith(note: note.trim()));
  }

  Future<void> setPartnerName(String name) {
    final error = PartnerShareSettings.validateName(name);
    if (error != null) throw ArgumentError(error);
    return _save(_current.copyWith(partnerName: name.trim()));
  }

  /// Pauses or resumes. Paused: no snapshot, code or upload is produced.
  Future<void> setPaused(bool paused) =>
      _save(_current.copyWith(paused: paused));

  Future<void> markShared(DateTime when) =>
      _save(_current.copyWith(lastSharedAt: when));

  /// Stops sharing in one step: consent is withdrawn locally first (so
  /// nothing more can leave this phone), then every live link this owner
  /// holds is revoked on the server. Returns false when a server revocation
  /// could not be confirmed; local sharing is stopped either way.
  Future<bool> stopSharing() async {
    await _save(
      PartnerShareSettings(
        historyWindow: _current.historyWindow,
        note: _current.note,
      ),
    );
    final live = ref.read(partnerLiveProvider).valueOrNull;
    if (live == null || !live.configured || !live.signedIn) return true;
    var allRevoked = true;
    for (final link in live.links) {
      if (link.ownerId == live.userId && !link.revoked) {
        final ok = await ref.read(partnerLiveProvider.notifier).revoke(link.id);
        allRevoked = allRevoked && ok;
      }
    }
    return allRevoked;
  }
}

final partnerShareSettingsProvider =
    AsyncNotifierProvider<PartnerShareSettingsController, PartnerShareSettings>(
      PartnerShareSettingsController.new,
    );
