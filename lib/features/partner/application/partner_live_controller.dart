import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/today_provider.dart';
import '../data/partner_api.dart';
import '../data/partner_repository.dart';
import '../data/partner_storage.dart';
import '../domain/partner_help.dart';
import '../domain/partner_link.dart';
import '../domain/partner_share_code.dart';
import '../domain/partner_snapshot_builder.dart' show liveSnapshotLifetime;
import '../domain/shared_space.dart';
import 'partner_closed.dart';
import 'partner_erase.dart';
import 'partner_policy.dart';
import 'partner_providers.dart';
import 'partner_reminder.dart';
import 'partner_share_settings_controller.dart';
import 'partner_space_controller.dart';

final partnerRepositoryProvider = Provider<PartnerRepository>((ref) {
  rebuildAfterErase(ref);
  final repository = PartnerRepository(
    config: ref.watch(partnerConfigProvider),
    storage: ref.watch(partnerStorageProvider),
    clock: ref.watch(clockProvider),
  );
  ref.onDispose(repository.close);
  return repository;
});

class PartnerLiveState {
  const PartnerLiveState({
    this.available = false,
    this.links = const [],
    this.busy = false,
    this.offline = false,
    this.stopping = false,
    this.error,
    this.lastChecked,
  });

  /// This build can connect two phones.
  final bool available;

  /// Newest first.
  final List<PartnerLink> links;

  /// Something the person asked for is running. Background syncs never set it,
  /// so the screens do not move by themselves.
  final bool busy;

  /// The last background sync could not reach the server.
  final bool offline;

  /// Access was withdrawn here but the server does not know yet.
  final bool stopping;

  /// Why the last thing the person asked for failed.
  final String? error;
  final DateTime? lastChecked;

  /// People this phone shares with, or is about to.
  List<PartnerLink> get sharing => [
    for (final l in links)
      if (l.isOwner && l.state != PartnerLinkState.ended) l,
  ];

  /// Dashboards shared with this phone, including ended ones not yet removed.
  List<PartnerLink> get received => [
    for (final l in links)
      if (!l.isOwner) l,
  ];

  PartnerLiveState copyWith({
    List<PartnerLink>? links,
    bool? busy,
    bool? offline,
    bool? stopping,
    String? error,
    bool clearError = false,
    DateTime? lastChecked,
  }) => PartnerLiveState(
    available: available,
    links: links ?? this.links,
    busy: busy ?? this.busy,
    offline: offline ?? this.offline,
    stopping: stopping ?? this.stopping,
    error: clearError ? null : error ?? this.error,
    lastChecked: lastChecked ?? this.lastChecked,
  );
}

/// What still has to reach the server. Small on purpose: snapshots are not
/// queued, because the next sync always sends the newest one.
class _Pending {
  const _Pending({this.unlink = const {}, this.reaction});
  final Set<String> unlink;
  final (String link, PartnerReaction reaction, DateTime at)? reaction;

  bool get isEmpty => unlink.isEmpty && reaction == null;

  String encode() => jsonEncode({
    'unlink': [...unlink],
    if (reaction case (final link, final r, final at))
      'reaction': {
        'link': link,
        'id': r.name,
        'at': at.toUtc().toIso8601String(),
      },
  });

  static _Pending decode(String? raw) {
    if (raw == null) return const _Pending();
    try {
      final j = jsonDecode(raw) as Map;
      final r = j['reaction'] as Map?;
      final kind = PartnerReaction.fromId(r?['id']);
      return _Pending(
        unlink: {...(j['unlink'] as List? ?? const []).cast<String>()},
        reaction: r == null || kind == null
            ? null
            : (r['link'] as String, kind, DateTime.parse(r['at'] as String)),
      );
    } catch (_) {
      return const _Pending();
    }
  }
}

enum ReactionResult { sent, queued, refused }

class PartnerLiveController extends AsyncNotifier<PartnerLiveState> {
  /// A phrase that could not be sent is dropped after this: "thinking of you"
  /// from yesterday is not a message any more.
  static const reactionLifetime = Duration(hours: 12);
  static const steadyInterval = Duration(seconds: 45);
  static const pairingInterval = Duration(seconds: 4);

  late PartnerRepository _repository;
  _Pending _pending = const _Pending();
  Future<void> _tail = Future.value();
  bool _syncQueued = false;
  DateTime? _pairingUntil;
  String? _scheduled;

  PartnerLiveState get _state => state.valueOrNull ?? const PartnerLiveState();
  PartnerStorage get _storage => ref.read(partnerStorageProvider);
  PartnerSpaces get _spaces => ref.read(partnerSpacesProvider.notifier);
  DateTime _now() => ref.read(clockProvider)();

  @override
  Future<PartnerLiveState> build() async {
    rebuildAfterErase(ref);
    _repository = ref.watch(partnerRepositoryProvider);
    _syncQueued = false;
    _scheduled = null;
    await partnerEraseSettled();
    try {
      await _repository.load();
      _pending = _Pending.decode(await _storage.read(PartnerKeys.pending));
      _repository.onSpace = (id, half) => _spaces.change(
        id,
        (now) => now.receive(half, ref.read(todayProvider)),
      );
      // A link that went while the app was closing leaves no words behind. Only
      // here, where the links could be read.
      await _spaces.follow(_repository.links);
    } catch (_) {
      // Unreadable storage. Nothing is sent, because nothing is loaded.
      return PartnerLiveState(
        available: _repository.available,
        error: 'Partner sharing could not be opened. Restart the app.',
      );
    }
    if (_repository.links.any((l) => l.isPairing)) expectAnswer();
    return PartnerLiveState(
      available: _repository.available,
      links: _repository.links,
      stopping: _pending.unlink.isNotEmpty,
    );
  }

  /// Runs one operation at a time, in order. Nothing is ever skipped because
  /// something else was busy: a dropped "stop sharing" would be a privacy bug.
  Future<T> _queue<T>(Future<T> Function() work) {
    final result = _tail.then((_) => work());
    _tail = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  void _emit({
    bool? busy,
    String? error,
    bool clearError = false,
    bool? offline,
    DateTime? checked,
  }) {
    state = AsyncData(
      _state.copyWith(
        links: _repository.links,
        busy: busy,
        error: error,
        clearError: clearError,
        offline: offline,
        stopping: _pending.unlink.isNotEmpty,
        lastChecked: checked,
      ),
    );
  }

  /// Runs something the person asked for and reports how it went.
  Future<T?> _act<T>(Future<T> Function() work) async {
    await future;
    final repository = _repository;
    _emit(busy: true, clearError: true);
    try {
      final result = await _queue(work);
      if (identical(repository, _repository)) _emit(busy: false);
      return result;
    } catch (error) {
      if (identical(repository, _repository)) {
        _emit(
          busy: false,
          error: error is PartnerSyncException
              ? error.message
              : 'That could not be saved on this phone. Try again.',
        );
      }
      return null;
    }
  }

  void clearError() {
    if (_state.error != null) _emit(clearError: true);
  }

  Future<void> _savePending(_Pending next) async {
    _pending = next;
    next.isEmpty
        ? await _storage.delete(PartnerKeys.pending)
        : await _storage.write(PartnerKeys.pending, next.encode());
  }

  // ── Pairing ───────────────────────────────────────────────────────────────

  /// Checks often for a while, because both people are waiting for an answer.
  void expectAnswer() =>
      _pairingUntil = _now().add(const Duration(minutes: 10));

  /// How long the app should wait before the next [sync].
  Duration get pollInterval =>
      (_pairingUntil?.isAfter(_now()) ?? false) &&
          _repository.links.any((l) => l.isPairing)
      ? pairingInterval
      : steadyInterval;

  Future<PartnerLink?> createCode() async {
    if (ref.read(partnerClosedProvider) != null) return null;
    final link = await _act(_repository.createCode);
    if (link != null) expectAnswer();
    return link;
  }

  Future<PartnerLink?> redeem(String code, String name) async {
    final link = await _act(() => _repository.redeem(code, name));
    if (link != null) expectAnswer();
    return link;
  }

  Future<bool> answer(String id, {required bool approve}) async {
    if (approve && ref.read(partnerClosedProvider) != null) return false;
    final ok = await _act(() async {
      await _repository.respond(id, approve: approve);
      if (approve) await _reconcile();
      return true;
    });
    return ok ?? false;
  }

  // ── Stopping ──────────────────────────────────────────────────────────────

  /// Ends one link: gone here at once, and on the server now or as soon as it
  /// can be reached. Returns false while the server still has to be told.
  Future<bool> disconnect(String id) => _end({id});

  /// Withdraws consent and ends every link this phone shares through.
  Future<bool> stopSharing({bool forgetWords = false}) async {
    await future;
    // Consent first: after this nothing can be sent, whatever fails below.
    await ref
        .read(partnerShareSettingsProvider.notifier)
        .withdraw(forgetWords: forgetWords);
    return _end({
      for (final l in _repository.links)
        if (l.isOwner) l.id,
    });
  }

  Future<bool> _end(Set<String> ids) async {
    if (ids.isEmpty) return true;
    await _act(() async {
      final live = {
        for (final l in _repository.links)
          if (ids.contains(l.id) && l.state != PartnerLinkState.ended) l.id,
      };
      await _savePending(
        _Pending(
          unlink: {..._pending.unlink, ...live},
          reaction: ids.contains(_pending.reaction?.$1)
              ? null
              : _pending.reaction,
        ),
      );
      for (final id in ids) {
        // The words first: a crash in between must not leave them without a
        // link that anybody could end.
        await _spaces.change(id, (_) => null);
        await _repository.forget(id);
      }
      _emit();
      await _schedule();
      try {
        await _flush();
      } on PartnerSyncException {
        // Kept in the queue and tried again on every sync.
      }
    });
    return !_pending.unlink.any(ids.contains);
  }

  /// Called before tracking records are deleted. Stops all sharing first; a
  /// server that cannot be reached is told later and never blocks deletion.
  /// False only when this phone could not save the change.
  Future<bool> prepareForTrackingDeletion() async {
    try {
      await ref.read(partnerShareSettingsProvider.future);
      await stopSharing(forgetWords: true);
      return true;
    } catch (_) {
      _emit(
        error:
            'Partner sharing could not be switched off on this phone, so your '
            'records were kept. Try again.',
      );
      return false;
    }
  }

  // ── Reactions ─────────────────────────────────────────────────────────────

  Future<ReactionResult> react(String id, PartnerReaction reaction) async {
    final result = await _act(() async {
      try {
        return await _react(id, reaction)
            ? ReactionResult.sent
            : ReactionResult.refused;
      } on PartnerSyncException catch (e) {
        if (!e.offline) rethrow;
        await _savePending(
          _Pending(unlink: _pending.unlink, reaction: (id, reaction, _now())),
        );
        return ReactionResult.queued;
      }
    });
    return result ?? ReactionResult.refused;
  }

  /// The phrase and the shared space share one slot, so they go together.
  Future<bool> _react(String id, PartnerReaction reaction) async {
    final space = await _outgoingSpace(id);
    final sent = await _repository.react(id, reaction, space: space?.json);
    if (sent && space != null) await _wasSent(id, space.stamp);
    return sent;
  }

  // ── The shared space ──────────────────────────────────────────────────────

  /// This phone's half for [id], or null while there is nothing to say: never
  /// turned on, or on the partner's side while the owner's app has not sent
  /// one. An older app there would take the phrase that goes along for new.
  Future<({Map<String, Object?> json, int stamp, bool on, bool due})?>
  _outgoingSpace(String id) async {
    final link = _repository.links.where((l) => l.id == id).firstOrNull;
    final all = await ref.read(partnerSpacesProvider.future);
    if (link == null || all[id] == null || !all[id]!.everOn) return null;
    final refused = link.spaceRefusedAt;
    // On the owner's side a phone where this is closed is held already.
    if (!link.isOwner &&
        (ref.read(partnerClosedProvider) != null ||
            all[id]!.theirsAsReceived == null ||
            (refused != null &&
                _now().difference(refused) < const Duration(days: 1)))) {
      return null;
    }
    final settled = all[id]!.settled(ref.read(todayProvider));
    await _spaces.change(id, (now) => now.settled(ref.read(todayProvider)));
    return (
      json: settled.mine.toJson(),
      stamp: settled.mine.stamp,
      on: settled.mine.on,
      due: settled.needsSending(_now()),
    );
  }

  Future<void> _wasSent(String id, int stamp) =>
      _spaces.change(id, (now) => now.sent(stamp, _now()));

  // ── Keeping up ────────────────────────────────────────────────────────────

  bool get _hasWork =>
      !_pending.isEmpty ||
      _repository.links.any((l) => l.state != PartnerLinkState.ended);

  /// Quietly brings both phones up to date: finishes queued work, fetches, and
  /// sends or withdraws the owner's snapshot. Contacts nobody when there is no
  /// link. Never throws and never shows progress.
  Future<void> sync() async {
    if (_syncQueued) return;
    _syncQueued = true;
    await future;
    final repository = _repository;
    if (!repository.available || !_hasWork) {
      _syncQueued = false;
      return;
    }
    await _queue(() async {
      _syncQueued = false;
      if (!identical(repository, _repository)) return;
      try {
        // Before anything that needs the network, so a hold seen offline is
        // still remembered when life returns to the stage agreed in.
        if (ref.read(partnerPolicyProvider) case final policy?) {
          await ref
              .read(partnerShareSettingsProvider.notifier)
              .noteHeld(policy);
        }
        await _flush();
        await repository.refresh(
          phrases:
              ref.read(partnerShareSettingsProvider).valueOrNull?.reactions ??
              true,
        );
        if (!identical(repository, _repository)) return;
        await _spaces.follow(repository.links);
        await _reconcile();
        if (!identical(repository, _repository)) return;
        _emit(offline: false, checked: _now());
      } on PartnerSyncException catch (e) {
        if (!identical(repository, _repository)) return;
        _emit(offline: e.offline);
      } catch (_) {
        // Storage trouble. What is on screen stays, and the next sync retries.
      }
      await _schedule();
    });
  }

  /// Asks now, for somebody who pulled to refresh. False when offline.
  Future<bool> refresh() async {
    await sync();
    return !_state.offline;
  }

  Future<void> _flush() async {
    for (final id in [..._pending.unlink]) {
      await _repository.unlink(id);
      await _savePending(
        _Pending(
          unlink: {..._pending.unlink}..remove(id),
          reaction: _pending.reaction,
        ),
      );
    }
    if (_pending.reaction case (final link, final reaction, final at)) {
      if (_now().difference(at) < reactionLifetime) {
        await _react(link, reaction);
      }
      await _savePending(_Pending(unlink: _pending.unlink));
    }
  }

  /// Makes the server match what each person allows right now.
  Future<void> _reconcile() async {
    final settings = ref.read(partnerShareSettingsProvider).valueOrNull;
    if (settings == null) return;
    for (final link in _repository.links) {
      if (!link.isActive) continue;
      final space = await _outgoingSpace(link.id);
      if (!link.isOwner) {
        if (space != null && space.due && link.repliesAllowed) {
          final status = await _repository.reply(link.id, space: space.json);
          if (status == ReplyStatus.sent) await _wasSent(link.id, space.stamp);
        }
        continue;
      }
      if (!link.approved) continue;
      final spaceOn = space?.on ?? false;
      // The two switches do not depend on each other, but the partner's side
      // has one way in for both.
      final phrases = settings.reactions || !spaceOn;
      Future<void> publish(PartnerSnapshot snapshot) async {
        final print = PartnerRepository.fingerprint(snapshot, phrases: phrases);
        if (link.paused ||
            link.publishedHash != print ||
            (space?.due ?? false)) {
          final carried = await _repository.publish(
            link.id,
            snapshot,
            space: space?.json,
            phrases: phrases,
          );
          if (carried) await _wasSent(link.id, space!.stamp);
        }
      }

      switch (ref.read(partnerOutgoingProvider)) {
        case OutgoingUnknown():
          break;
        case OutgoingNothing():
          // Pausing, and a change of life that waits for an answer, stop the
          // space as well. Sharing nothing about a cycle does not.
          if (space != null &&
              settings.isSetUp &&
              !settings.paused &&
              settings.categories.isEmpty &&
              ref.read(partnerPolicyProvider) != null &&
              !ref.read(partnerHeldProvider)) {
            final now = _now();
            await publish(
              PartnerSnapshot(
                createdAt: now,
                expiresAt: now.add(liveSnapshotLifetime),
                day: ref.read(todayProvider),
              ),
            );
          } else if (!link.paused) {
            await _repository.pause(link.id);
          }
        case OutgoingSnapshot(:final snapshot):
          await publish(snapshot);
      }
      final replies = settings.reactions || spaceOn;
      if (link.repliesAllowed != replies) {
        await _repository.allowReactions(link.id, allowed: replies);
      }
    }
  }

  /// Keeps this phone's reminder in step with the dates shared with it.
  Future<void> _schedule({bool force = false}) async {
    final settings = await ref.read(partnerReminderProvider.future);
    final link = _state.received.where((l) => l.isActive).firstOrNull;
    final times = PartnerReminders.plan(link?.snapshot, settings, _now());
    final key = times.join(',');
    // Only touch the system scheduler when something changed.
    if (!force &&
        (key == _scheduled || (_scheduled == null && !settings.enabled))) {
      return;
    }
    _scheduled = key;
    await ref.read(partnerRemindersProvider).apply(times);
  }

  /// Applies a changed reminder setting straight away.
  Future<void> rescheduleReminders() => _schedule(force: true);
}

final partnerLiveProvider =
    AsyncNotifierProvider<PartnerLiveController, PartnerLiveState>(
      PartnerLiveController.new,
    );

/// Mount once above the app's routed content. Syncs while the app is in front
/// and stops when it is not; there is no background service.
class PartnerSyncBoundary extends ConsumerStatefulWidget {
  const PartnerSyncBoundary({super.key, required this.child});
  final Widget child;
  @override
  ConsumerState<PartnerSyncBoundary> createState() =>
      _PartnerSyncBoundaryState();
}

class _PartnerSyncBoundaryState extends ConsumerState<PartnerSyncBoundary>
    with WidgetsBindingObserver {
  Timer? _next;
  Timer? _debounce;

  bool get _enabled => ref.read(partnerConfigProvider).valid;

  @override
  void initState() {
    super.initState();
    if (!_enabled) return;
    WidgetsBinding.instance.addObserver(this);
    unawaited(finishPartnerErase());
    _soon();
  }

  Future<void> _run() async {
    _next?.cancel();
    final controller = ref.read(partnerLiveProvider.notifier);
    await controller.sync();
    if (!mounted) return;
    _next?.cancel();
    final state = WidgetsBinding.instance.lifecycleState;
    if (state != null && state != AppLifecycleState.resumed) return;
    _next = Timer(controller.pollInterval, _run);
  }

  /// Shortly, so that a burst of changes makes one upload.
  void _soon() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), _run);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(finishPartnerErase());
      _soon();
    } else {
      _next?.cancel();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _next?.cancel();
    _debounce?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_enabled) {
      ref.listen(partnerOutgoingProvider, (_, __) => _soon());
      // Remembered at once, also with no link: a one-off code made after
      // cycles return must wait for the owner too.
      ref.listen(partnerHeldProvider, (_, held) {
        final policy = ref.read(partnerPolicyProvider);
        if (held && policy != null) {
          unawaited(
            ref
                .read(partnerShareSettingsProvider.notifier)
                .noteHeld(policy)
                .catchError((Object _) {}),
          );
        }
      });
      ref.listen(
        partnerShareSettingsProvider.select((s) => s.valueOrNull?.reactions),
        (_, __) => _soon(),
      );
      ref.listen(
        partnerSpacesProvider.select(
          (s) => [
            for (final e
                in (s.valueOrNull ?? const <String, SpaceState>{}).entries)
              if (e.value.mine.stamp != e.value.sentStamp)
                '${e.key}${e.value.mine.stamp}',
          ].join(),
        ),
        (_, waiting) {
          if (waiting.isNotEmpty) _soon();
        },
      );
      // A pairing that just started or moved on should be followed closely.
      ref.listen(
        partnerLiveProvider.select(
          (s) => [
            for (final l in s.valueOrNull?.links ?? const <PartnerLink>[])
              '${l.id}${l.state}',
          ].join(),
        ),
        (_, __) => _soon(),
      );
    }
    return widget.child;
  }
}
