import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/today_provider.dart';
import '../../pregnancy/application/postpartum_records_controller.dart';
import '../../pregnancy/application/pregnancy_controller.dart';
import '../../pregnancy/data/json_record_store.dart';
import '../../tracking/application/life_stage_provider.dart';
import '../domain/after_birth.dart';

/// A list of rows under one key, newest first.
abstract class _RowsNotifier<T> extends AsyncNotifier<List<T>> {
  JsonRecordStore get store;
  String get field;
  T? Function(Map<String, Object?>) get read;
  Map<String, Object?> Function(T) get write;
  DateTime Function(T) get when;
  String Function(T) get idOf;
  static const _max = 3000;

  @override
  Future<List<T>> build() async =>
      _sorted(readRows((await store.read()).data[field], read));

  List<T> _sorted(List<T> rows) =>
      [...rows]..sort((a, b) => when(b).compareTo(when(a)));

  Future<void> save(List<T> rows) async {
    final next = _sorted(rows).take(_max).toList();
    await store.write({
      field: [for (final r in next) write(r)],
    });
    state = AsyncData(next);
  }

  Future<void> remove(String id) async => save([
    for (final r in await future)
      if (idOf(r) != id) r,
  ]);
}

final feedsProvider = AsyncNotifierProvider<FeedsNotifier, List<FeedRecord>>(
  FeedsNotifier.new,
);

class FeedsNotifier extends _RowsNotifier<FeedRecord> {
  static const storageKey = 'cc.stages.feeds.v1';
  static const _store = JsonRecordStore(storageKey);

  @override
  JsonRecordStore get store => _store;
  @override
  String get field => 'feeds';
  @override
  FeedRecord? Function(Map<String, Object?>) get read => FeedRecord.fromJson;
  @override
  Map<String, Object?> Function(FeedRecord) get write =>
      (f) => f.toJson();
  @override
  DateTime Function(FeedRecord) get when =>
      (f) => f.start;
  @override
  String Function(FeedRecord) get idOf =>
      (f) => f.id;

  DateTime _now() => ref.read(clockProvider)();

  @override
  Future<List<FeedRecord>> build() async {
    final rows = await super.build();
    // A timer left running for hours is closed without a time, quietly.
    final closed = AfterBirthRules.closeForgotten(rows, _now());
    return closed;
  }

  /// Starts a timer. Any other running feed ends now.
  Future<void> start(FeedWay way) async {
    final now = _now();
    await save([
      FeedRecord(id: newRecordId('feed'), start: now, way: way),
      for (final f in await future) f.running ? f.copyWith(end: now) : f,
    ]);
  }

  Future<void> stop() async {
    final now = _now();
    await save([
      for (final f in await future) f.running ? f.copyWith(end: now) : f,
    ]);
  }

  /// A feed noted without a timer.
  Future<void> note(FeedWay way, {DateTime? at}) async {
    final when = at ?? _now();
    await save([
      FeedRecord(
        id: newRecordId('feed'),
        start: when,
        end: when,
        way: way,
        timed: false,
      ),
      ...await future,
    ]);
  }
}

final nappiesProvider =
    AsyncNotifierProvider<NappiesNotifier, List<NappyRecord>>(
      NappiesNotifier.new,
    );

class NappiesNotifier extends _RowsNotifier<NappyRecord> {
  static const storageKey = 'cc.stages.nappies.v1';
  static const _store = JsonRecordStore(storageKey);

  @override
  JsonRecordStore get store => _store;
  @override
  String get field => 'nappies';
  @override
  NappyRecord? Function(Map<String, Object?>) get read => NappyRecord.fromJson;
  @override
  Map<String, Object?> Function(NappyRecord) get write =>
      (n) => n.toJson();
  @override
  DateTime Function(NappyRecord) get when =>
      (n) => n.at;
  @override
  String Function(NappyRecord) get idOf =>
      (n) => n.id;

  Future<void> add(NappyKind kind) async => save([
    NappyRecord(
      id: newRecordId('nappy'),
      at: ref.read(clockProvider)(),
      kind: kind,
    ),
    ...await future,
  ]);
}

final recoveryChecksProvider =
    AsyncNotifierProvider<RecoveryChecksNotifier, List<RecoveryCheck>>(
      RecoveryChecksNotifier.new,
    );

class RecoveryChecksNotifier extends _RowsNotifier<RecoveryCheck> {
  static const storageKey = 'cc.stages.recovery.v1';
  static const _store = JsonRecordStore(storageKey);

  @override
  JsonRecordStore get store => _store;
  @override
  String get field => 'checks';
  @override
  RecoveryCheck? Function(Map<String, Object?>) get read =>
      RecoveryCheck.fromJson;
  @override
  Map<String, Object?> Function(RecoveryCheck) get write =>
      (c) => c.toJson();
  @override
  DateTime Function(RecoveryCheck) get when =>
      (c) => c.at;
  @override
  String Function(RecoveryCheck) get idOf =>
      (c) => c.id;

  Future<RecoveryCheck> add(Map<RecoveryArea, RecoveryAnswer> answers) async {
    final check = RecoveryCheck(
      id: newRecordId('rec'),
      at: ref.read(clockProvider)(),
      answers: answers,
    );
    await save([check, ...await future]);
    return check;
  }
}

/// True while the after-birth tools belong on screen: a birth in the last
/// year, no pregnancy in progress, and never after a loss.
final afterBirthToolsProvider = Provider<bool>((ref) {
  if (ref.watch(pregnancyProvider).valueOrNull?.isActive ?? false) {
    return false;
  }
  final ended = ref.watch(postpartumProvider).valueOrNull;
  if (ended != null && !ended.birth) return false;
  return ref.watch(afterBirthHelpProvider);
});
