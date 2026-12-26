import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/providers/today_provider.dart';
import '../../tracking/domain/life_stage.dart';
import '../data/partner_storage.dart';
import '../domain/partner_about.dart';
import '../domain/partner_help.dart';
import '../domain/partner_share_settings.dart';
import 'partner_closed.dart';
import 'partner_erase.dart';

/// Owner-side partner sharing settings, persisted locally.
///
/// v2 lives under [storageKey] as one JSON record. On first load a phone with
/// only the v1 switches is migrated (see [migrateLegacyPartnerSettings]); the
/// v1 keys are left in place, so an older app version still reads them.
class PartnerShareSettingsController
    extends AsyncNotifier<PartnerShareSettings> {
  static const storageKey = PartnerKeys.shareSettings;

  @override
  Future<PartnerShareSettings> build() async {
    rebuildAfterErase(ref);
    await partnerEraseSettled();
    final prefs = await SharedPreferences.getInstance();
    final stored = PartnerShareSettings.decode(prefs.getString(storageKey));
    if (stored != null) return stored;
    final migrated = migrateLegacyPartnerSettings(
      readBool: prefs.getBool,
      readString: prefs.getString,
      now: _now(),
    );
    if (migrated.isSetUp || migrated.note.isNotEmpty) {
      await prefs.setString(storageKey, migrated.encode());
    }
    return migrated;
  }

  DateTime _now() => ref.read(clockProvider)();

  /// Changes what is stored, after what is stored has been read: a change
  /// made from defaults would otherwise replace the consent on file.
  Future<void> _update(
    PartnerShareSettings Function(PartnerShareSettings current) change,
  ) async => _save(change(await future));

  Future<void> _save(PartnerShareSettings next) async {
    final previous = state;
    state = AsyncData(next);
    final prefs = await SharedPreferences.getInstance();
    if (!await prefs.setString(storageKey, next.encode())) {
      state = previous;
      throw StateError('Could not save partner sharing settings');
    }
  }

  /// Saves what the owner chose as their one consent record. [stage] is the
  /// part of life they agreed in; a change of stage asks again.
  Future<void> agree(
    PartnerShareSettings choices, {
    required EstimatePolicy stage,
  }) {
    final error = PartnerShareSettings.validateNote(choices.note);
    if (error != null) throw ArgumentError(error);
    return _update(
      (current) => choices.copyWith(
        note: choices.note.trim(),
        noteAt: choices.note.trim() == current.note ? current.noteAt : _now(),
        paused: false,
        consentedAt: _now(),
        consentedStage: PartnerShareSettings.stageOf(stage),
        stageHeld: false,
        hormonal: PartnerShareSettings.hormonalOf(stage),
      ),
    );
  }

  /// Changes what is shared after somebody has agreed to share. A pause and a
  /// hold stay as they are: switching one thing off or on must not start sharing
  /// again. Sharing something more is agreed to now.
  Future<void> revise(PartnerShareSettings choices) {
    final error = PartnerShareSettings.validateNote(choices.note);
    if (error != null) throw ArgumentError(error);
    return _update((current) {
      if (!current.isSetUp) return current;
      final note = choices.note.trim();
      final more =
          choices.categories.difference(current.categories).isNotEmpty ||
          choices.helps.difference(current.helps).isNotEmpty ||
          choices.historyWindow != current.historyWindow;
      return current.copyWith(
        categories: choices.categories,
        historyWindow: choices.historyWindow,
        helps: choices.helps,
        about: choices.about,
        note: note,
        noteAt: note == current.note ? current.noteAt : _now(),
        consentedAt: more ? _now() : current.consentedAt,
      );
    });
  }

  /// Keeps the same choices after a change of life stage.
  Future<void> confirmStage(EstimatePolicy stage) => _update(
    (current) => current.copyWith(
      consentedStage: PartnerShareSettings.stageOf(stage),
      consentedAt: _now(),
      stageHeld: false,
      hormonal: PartnerShareSettings.hormonalOf(stage),
    ),
  );

  /// The owner looked at what is shared and says it is still right.
  Future<void> confirmReview() =>
      _update((current) => current.copyWith(reviewedAt: _now()));

  /// Remembers that sharing is held for a change of stage, so a return to
  /// the stage agreed in still waits for the owner. See
  /// [PartnerShareSettings.heldFor]. A phone where partner sharing is closed
  /// (first period mode, or under 18) is held the same way.
  ///
  /// While nothing is held it keeps up with [PartnerShareSettings.hormonal], so
  /// that a method started before a fertility estimate is shared is no news.
  Future<void> noteHeld(EstimatePolicy policy) async {
    final current = state.valueOrNull;
    if (current == null || !current.isSetUp || current.stageHeld) return;
    if (current.heldFor(policy) || ref.read(partnerClosedProvider) != null) {
      return _save(current.copyWith(stageHeld: true));
    }
    final hormonal = PartnerShareSettings.hormonalOf(policy);
    if (hormonal != null && hormonal != current.hormonal) {
      await _save(current.copyWith(hormonal: hormonal));
    }
  }

  Future<void> setNote(String note) {
    final error = PartnerShareSettings.validateNote(note);
    if (error != null) throw ArgumentError(error);
    return _update(
      (current) => current.copyWith(
        note: note.trim(),
        noteAt: _now(),
        categories: {
          ...current.categories.difference({PartnerCategory.note}),
          if (note.trim().isNotEmpty) PartnerCategory.note,
        },
      ),
    );
  }

  Future<void> setHelps(Set<HelpIdea> helps) =>
      _update((c) => c.copyWith(helps: helps));

  /// Keeps the small things and shares them once there is one. Emptying them all
  /// switches them off again.
  Future<void> setAbout(Map<AboutLine, String> about) => _update((current) {
    final kept = AboutLine.read(AboutLine.write(about));
    return current.copyWith(
      about: kept,
      categories: {
        ...current.categories.difference({PartnerCategory.about}),
        if (kept.isNotEmpty) PartnerCategory.about,
      },
    );
  });

  Future<void> setReactions(bool allowed) =>
      _update((c) => c.copyWith(reactions: allowed));

  /// Pauses or resumes. Paused: no snapshot, code or upload is produced.
  Future<void> setPaused(bool paused) =>
      _update((c) => c.copyWith(paused: paused));

  Future<void> markShared(DateTime when) =>
      _update((c) => c.copyWith(lastSharedAt: when));

  /// Withdraws consent on this phone, so nothing more can leave it. What the
  /// owner wrote is kept for next time, unless [forgetWords].
  Future<void> withdraw({bool forgetWords = false}) => _update(
    (current) => forgetWords
        ? const PartnerShareSettings()
        : PartnerShareSettings(
            historyWindow: current.historyWindow,
            note: current.note,
            noteAt: current.noteAt,
            helps: current.helps,
            about: current.about,
            reactions: current.reactions,
          ),
  );
}

final partnerShareSettingsProvider =
    AsyncNotifierProvider<PartnerShareSettingsController, PartnerShareSettings>(
      PartnerShareSettingsController.new,
    );
