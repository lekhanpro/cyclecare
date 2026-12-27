import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/today_provider.dart';
import '../../pregnancy/application/pregnancy_controller.dart';
import '../../pregnancy/data/json_record_store.dart';
import '../domain/movement_diary.dart';

final movementSessionsProvider =
    AsyncNotifierProvider<MovementSessionsNotifier, List<MovementSession>>(
      MovementSessionsNotifier.new,
    );

/// Every movement session ever noted, newest first. Screens read
/// [currentMovementSessionsProvider], which leaves out earlier pregnancies.
class MovementSessionsNotifier extends AsyncNotifier<List<MovementSession>> {
  static const storageKey = 'cc.stages.movements.v1';
  static const _store = JsonRecordStore(storageKey);
  static const _max = 1000;

  @override
  Future<List<MovementSession>> build() async {
    final stored = await _store.read();
    return [...readRows(stored.data['sessions'], MovementSession.fromJson)]
      ..sort((a, b) => b.at.compareTo(a.at));
  }

  Future<MovementSession> add({
    required MovementFeel feel,
    Set<MovementKind> kinds = const {},
    String note = '',
    DateTime? at,
  }) async {
    final session = MovementSession(
      id: newRecordId('mvs'),
      at: at ?? ref.read(clockProvider)(),
      feel: feel,
      kinds: kinds,
      note: note.trim(),
    );
    await _save([session, ...await future]);
    return session;
  }

  Future<void> remove(String id) async => _save([
    for (final s in await future)
      if (s.id != id) s,
  ]);

  Future<void> _save(List<MovementSession> sessions) async {
    final next = ([
      ...sessions,
    ]..sort((a, b) => b.at.compareTo(a.at))).take(_max).toList();
    await _store.write({
      'sessions': [for (final s in next) s.toJson()],
    });
    state = AsyncData(next);
  }
}

/// True while the diary belongs on screen: a pregnancy is active and has
/// reached the week the NHS says movements may be felt. False the moment a
/// pregnancy ends, for any reason.
final movementDiaryAvailableProvider = Provider<bool>((ref) {
  final pregnancy = ref.watch(pregnancyProvider).valueOrNull;
  return pregnancy != null &&
      pregnancy.isActive &&
      pregnancy.weeksPregnant >= MovementRules.firstWeek;
});

/// Sessions of the pregnancy in progress, newest first; empty otherwise.
final currentMovementSessionsProvider = Provider<List<MovementSession>>((ref) {
  final pregnancy = ref.watch(pregnancyProvider).valueOrNull;
  if (pregnancy == null || !pregnancy.isActive) return const [];
  return MovementRules.current(
    ref.watch(movementSessionsProvider).valueOrNull ?? const [],
    pregnancy.gestationStart,
  );
});
