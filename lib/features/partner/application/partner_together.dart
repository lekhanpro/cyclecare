import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../together/application/together_controller.dart';
import '../data/partner_storage.dart';
import 'partner_erase.dart';
import 'partner_live_controller.dart';

// What was kept in Together with somebody before must not stand open beside a new
// connection. Together itself knows no names, so the question is asked here: a
// connection this phone has not settled yet, while something is kept, hides it all
// until the person holding the phone says "Start fresh" or "Keep these".

/// The connections for which it is settled what Together may show. On this phone
/// only, and only ids of connections that still exist: a list of old ones would
/// be a record of past partners.
class TogetherSettled extends AsyncNotifier<Set<String>> {
  static const storageKey = PartnerKeys.togetherSettled;

  @override
  Future<Set<String>> build() async {
    rebuildAfterErase(ref);
    await partnerEraseSettled();
    final raw = (await SharedPreferences.getInstance()).getString(storageKey);
    try {
      return raw == null
          ? const {}
          : {...(jsonDecode(raw) as List).whereType<String>()};
    } catch (_) {
      return const {};
    }
  }

  /// Settles it for every connection there is now.
  Future<void> settle(Set<String> links) async {
    final now = await future;
    if (now.length == links.length && now.containsAll(links)) return;
    if (!await (await SharedPreferences.getInstance()).setString(
      storageKey,
      jsonEncode([...links]),
    )) {
      throw StateError('Could not save the choice');
    }
    state = AsyncData(links);
  }
}

final togetherSettledProvider =
    AsyncNotifierProvider<TogetherSettled, Set<String>>(TogetherSettled.new);

/// The connections past pairing, on either side. One that has ended counts until
/// it is removed, so that nothing here tells a stop from a pause.
final _connectionsProvider = Provider<Set<String>?>((ref) {
  final ids = ref.watch(
    partnerLiveProvider.select(
      (s) => s.valueOrNull == null
          ? null
          : ([
              for (final l in s.requireValue.links)
                if (!l.isPairing) l.id,
            ]..sort()).join(' '),
    ),
  );
  return ids?.split(' ').where((id) => id.isNotEmpty).toSet();
});

enum TogetherHold {
  /// Not known yet. Show nothing of what is kept.
  loading,

  /// Something was kept before a connection that is new here. Ask first.
  ask,

  /// Nothing to ask.
  none,
}

final togetherHoldProvider = Provider<TogetherHold>((ref) {
  final links = ref.watch(_connectionsProvider);
  final settled = ref.watch(togetherSettledProvider);
  final records = ref.watch(togetherProvider);
  if (records.hasError) return TogetherHold.none;
  if (links == null || !settled.hasValue || !records.hasValue) {
    return TogetherHold.loading;
  }
  final known = settled.requireValue.containsAll(links);
  if (known && settled.requireValue.length == links.length) {
    return TogetherHold.none;
  }
  if (!known && !records.requireValue.isEmpty) return TogetherHold.ask;
  // Nothing was kept before this connection, so all that follows belongs to it.
  // Or one is gone, and with it the note that it ever was.
  final notifier = ref.read(togetherSettledProvider.notifier);
  Future.microtask(() => notifier.settle(links).catchError((_) {}));
  return TogetherHold.none;
});

/// The two answers to [TogetherHold.ask].
final togetherAnswerProvider =
    Provider<Future<void> Function({required bool fresh})>(
      (ref) => ({required fresh}) async {
        final links = ref.read(_connectionsProvider) ?? const <String>{};
        // Cleared first: after a crash in between the question comes again.
        if (fresh) await ref.read(togetherProvider.notifier).removeEverything();
        await ref.read(togetherSettledProvider.notifier).settle(links);
      },
    );
