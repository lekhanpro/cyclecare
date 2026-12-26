import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/today_provider.dart';
import '../data/partner_space_store.dart';
import '../domain/partner_help.dart';
import '../domain/partner_link.dart';
import '../domain/shared_space.dart';
import 'partner_closed.dart';
import 'partner_erase.dart';
import 'partner_live_controller.dart';
import 'partner_policy.dart';
import 'partner_providers.dart';
import 'partner_share_settings_controller.dart';

/// The shared spaces as they are stored. For the sync only: screens read
/// [partnerSpaceProvider], which leaves out what is not theirs to know.
class PartnerSpaces extends AsyncNotifier<Map<String, SpaceState>> {
  late PartnerSpaceStore _store;

  @override
  Future<Map<String, SpaceState>> build() async {
    rebuildAfterErase(ref);
    final store = _store = PartnerSpaceStore(ref.watch(partnerStorageProvider));
    ref.onDispose(store.close);
    await partnerEraseSettled();
    await store.load();
    return store.states;
  }

  /// Changes one space and shows it at once. Throws when it cannot be saved.
  Future<void> change(
    String id,
    SpaceState? Function(SpaceState now) edit,
  ) async {
    await future;
    final store = _store;
    void show() {
      if (identical(store, _store)) state = AsyncData(store.states);
    }

    try {
      final saved = store.update(id, edit);
      show();
      await saved;
    } catch (_) {
      show();
      rethrow;
    }
  }

  /// Lets go of spaces whose link is gone, and of the words in those whose link
  /// ended on the other side.
  Future<void> follow(List<PartnerLink> links) async {
    await future;
    for (final link in links) {
      if (link.state == PartnerLinkState.ended &&
          _store.states.containsKey(link.id)) {
        await change(link.id, (s) => s.emptied());
      }
    }
    await _store.keepOnly({for (final l in links) l.id});
    if (_store.states.length != state.valueOrNull?.length) {
      state = AsyncData(_store.states);
    }
  }
}

final partnerSpacesProvider =
    AsyncNotifierProvider<PartnerSpaces, Map<String, SpaceState>>(
      PartnerSpaces.new,
    );

/// What the person on this phone may see of the space of one link. Null when
/// there is no such thing: no server in this build, no such link, or a phone
/// where partner features are closed.
final partnerSpaceProvider = Provider.family<SpaceView?, String>((ref, id) {
  if (!ref.watch(partnerConfigProvider).valid ||
      ref.watch(partnerClosedProvider) != null) {
    return null;
  }
  final link = ref.watch(
    partnerLiveProvider.select((s) {
      for (final l in s.valueOrNull?.links ?? const <PartnerLink>[]) {
        if (l.id != id || l.isPairing) continue;
        if (l.isOwner && !l.isActive) continue;
        return (
          isOwner: l.isOwner,
          // The owner's update is there. Paused, held, stopped and run out all
          // leave the same gap, and get the same sentence.
          reachable:
              l.isActive &&
              (l.isOwner || (l.updatedAt != null && l.spaceRefusedAt == null)),
        );
      }
      return null;
    }),
  );
  final spaces = ref.watch(partnerSpacesProvider);
  if (link == null || !spaces.hasValue) return null;
  return SpaceView.of(
    spaces.requireValue[id],
    linkId: id,
    isOwner: link.isOwner,
    today: ref.watch(todayProvider),
    reachable: link.reachable,
    paused:
        link.isOwner &&
        (ref.watch(
              partnerShareSettingsProvider.select((s) => s.valueOrNull?.paused),
            ) ??
            true),
    held: link.isOwner && ref.watch(partnerHeldProvider),
  );
});

/// What a person can do in the space of one link. Every call answers with a
/// sentence when it could not be done, and with null when it was.
class SpaceActions {
  const SpaceActions(this._ref, this.linkId);
  final Ref _ref;
  final String linkId;

  DateTime get _today => _ref.read(todayProvider);
  bool get _isOwner =>
      _ref.read(partnerSpaceProvider(linkId))?.isOwner ?? false;

  Future<String?> _do(SpaceState Function(SpaceState now) change) async {
    try {
      await _ref.read(partnerSpacesProvider.notifier).change(linkId, change);
      return null;
    } on SpaceRefusal catch (e) {
      return e.message;
    } catch (_) {
      return 'That could not be saved on this phone. Try again.';
    }
  }

  /// Everything but the switches needs both people to have it on, so that
  /// nobody writes into nothing.
  Future<String?> _write(SpaceState Function(SpaceState now) change) async {
    if (!(_ref.read(partnerSpaceProvider(linkId))?.isOpen ?? false)) {
      return 'That could not be added right now.';
    }
    return _do(change);
  }

  Future<String?> turnOn() => _do((s) => s.turnedOn());
  Future<String?> turnOff() => _do((s) => s.turnedOff());
  Future<String?> picksOnly(bool value) => _do((s) => s.withPicksOnly(value));

  Future<String?> answer(String question, String pick, [String line = '']) =>
      _write((s) => s.answered(question, pick, line, _today));
  Future<String?> skip(String question) =>
      _write((s) => s.skipped(question, _today));
  Future<String?> takeBack(String question) =>
      _write((s) => s.tookBack(question));

  Future<String?> addPlan(String idea, {String words = '', DateTime? day}) =>
      _write((s) => s.plannedNew(idea, words, day));
  Future<String?> answerPlan(String plan, PlanAnswer answer) =>
      _write((s) => s.answeredPlan(plan, answer));
  Future<String?> movePlan(String plan, DateTime? day) =>
      _write((s) => s.movedPlan(plan, day));
  Future<String?> removePlan(String plan) =>
      _write((s) => s.removedPlan(plan));

  /// Requests go one way: from the person who tracks to their partner.
  Future<String?> ask(HelpIdea wish) async =>
      _isOwner ? _write((s) => s.askedFor(wish, _today)) : null;
  Future<String?> unask(String ask) => _write((s) => s.unasked(ask));
  Future<String?> reply(String ask, AskReply reply) async =>
      _isOwner ? null : _write((s) => s.replied(ask, reply));
}

final partnerSpaceActionsProvider = Provider.family<SpaceActions, String>(
  SpaceActions.new,
);
