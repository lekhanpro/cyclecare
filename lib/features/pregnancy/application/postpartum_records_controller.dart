import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/today_provider.dart';
import '../../../core/utils/calendar_day.dart';
import '../../tracking/application/life_stage_provider.dart';
import '../../tracking/domain/life_stage.dart';
import '../data/json_record_store.dart';

enum FeedingType {
  breast('Breast or chest milk'),
  mixed('Both'),
  formula('Formula'),
  other('Another way');

  const FeedingType(this.label);
  final String label;
}

enum BleedingAmount {
  none('None'),
  light('Light'),
  medium('Medium'),
  heavy('Heavy'),
  clots('Large clots');

  const BleedingAmount(this.label);
  final String label;

  /// Heavy bleeding or large clots after birth need a call (CDC, NHS).
  bool get needsCall => this == heavy || this == clots;

  /// The same pictures as flow in the log, and clots of their own.
  String get symbol => this == clots ? 'large_clots' : 'flow_$name';
}

class PostpartumNote {
  const PostpartumNote({
    required this.id,
    required this.at,
    this.bleeding,
    this.text = '',
  });

  final String id;
  final DateTime at;

  /// Null for a note about mood.
  final BleedingAmount? bleeding;
  final String text;

  Map<String, Object?> toJson() => {
    'id': id,
    'at': at.toIso8601String(),
    if (bleeding != null) 'bleeding': bleeding!.name,
    if (text.isNotEmpty) 'text': text,
  };

  static PostpartumNote? fromJson(Map<String, Object?> json) {
    final id = json['id'];
    final at = readDate(json['at']);
    if (id is! String || at == null) return null;
    return PostpartumNote(
      id: id,
      at: at,
      bleeding: BleedingAmount.values
          .where((v) => v.name == json['bleeding'])
          .firstOrNull,
      text: json['text'] is String ? json['text'] as String : '',
    );
  }
}

/// What someone chose to write down after a birth. Private, on this device.
class PostpartumRecords {
  const PostpartumRecords({
    this.birth,
    this.closed = false,
    this.feeding,
    this.notes = const [],
  });

  /// Date of the latest birth. Kept after the mode is closed, because the
  /// warning signs matter for a year.
  final DateTime? birth;

  /// The dashboard was put away. Estimates still wait for a period.
  final bool closed;
  final FeedingType? feeding;

  /// Newest first.
  final List<PostpartumNote> notes;

  List<PostpartumNote> get _current => [
    for (final n in notes)
      if (birth == null || !n.at.isBefore(birth!)) n,
  ];

  List<PostpartumNote> get bleedingNotes => [
    for (final n in _current)
      if (n.bleeding != null) n,
  ];

  List<PostpartumNote> get moodNotes => [
    for (final n in _current)
      if (n.bleeding == null) n,
  ];

  bool withinYearOf(DateTime today) =>
      birth != null &&
      !calendarDay(
        today,
      ).isAfter(DateTime(birth!.year + 1, birth!.month, birth!.day));

  PostpartumRecords copyWith({
    DateTime? birth,
    bool? closed,
    FeedingType? feeding,
    List<PostpartumNote>? notes,
  }) => PostpartumRecords(
    birth: birth ?? this.birth,
    closed: closed ?? this.closed,
    feeding: feeding ?? this.feeding,
    notes: notes ?? this.notes,
  );

  Map<String, Object?> toJson() => {
    if (birth != null) 'birth': birth!.toIso8601String(),
    'closed': closed,
    if (feeding != null) 'feeding': feeding!.name,
    'notes': [for (final n in notes) n.toJson()],
  };

  factory PostpartumRecords.fromJson(Map<String, Object?> json) =>
      PostpartumRecords(
        birth: readDate(json['birth']),
        closed: json['closed'] == true,
        feeding: FeedingType.values
            .where((v) => v.name == json['feeding'])
            .firstOrNull,
        notes: [...readRows(json['notes'], PostpartumNote.fromJson)]
          ..sort((a, b) => b.at.compareTo(a.at)),
      );
}

final postpartumRecordsProvider =
    AsyncNotifierProvider<PostpartumRecordsNotifier, PostpartumRecords>(
      PostpartumRecordsNotifier.new,
    );

class PostpartumRecordsNotifier extends AsyncNotifier<PostpartumRecords> {
  static const storageKey = 'cc.postpartum.records.v1';
  static const _store = JsonRecordStore(storageKey);
  static const _maxNotes = 500;

  @override
  Future<PostpartumRecords> build() async {
    final stored = await _store.read();
    final records = PostpartumRecords.fromJson(stored.data);
    if (records.birth != null) return records;
    // "I gave birth" in setup was once saved without a birth here, which kept
    // the after-birth tools away.
    final ended = await ref.read(postpartumProvider.future);
    if (ended == null || !ended.birth) return records;
    final found = records.copyWith(birth: calendarDay(ended.since));
    if (!stored.readOnly) await _store.write(found.toJson());
    return found;
  }

  Future<void> _save(PostpartumRecords next) async {
    await _store.write(next.toJson());
    state = AsyncData(next);
  }

  /// A new birth starts a fresh record; older notes stay stored but are not
  /// shown with it.
  Future<void> startAfterBirth(DateTime day) async => _save(
    PostpartumRecords(birth: calendarDay(day), notes: (await future).notes),
  );

  Future<void> setFeeding(FeedingType feeding) async =>
      _save((await future).copyWith(feeding: feeding));

  Future<void> addBleeding(BleedingAmount amount, {String text = ''}) =>
      _add(amount, text);

  Future<void> addMood(String text) => _add(null, text);

  Future<void> _add(BleedingAmount? amount, String text) async {
    final current = await future;
    final note = PostpartumNote(
      id: newRecordId('pp'),
      at: ref.read(clockProvider)(),
      bleeding: amount,
      text: text.trim(),
    );
    await _save(
      current.copyWith(
        notes: [note, ...current.notes].take(_maxNotes).toList(),
      ),
    );
  }

  Future<void> removeNote(String id) async {
    final current = await future;
    await _save(
      current.copyWith(
        notes: [
          for (final n in current.notes)
            if (n.id != id) n,
        ],
      ),
    );
  }

  Future<void> close() async => _save((await future).copyWith(closed: true));

  Future<void> reopen() async => _save((await future).copyWith(closed: false));
}

/// True while the after-birth dashboard should be the person's Home.
final postpartumModeProvider = Provider<bool>((ref) {
  final postpartum = ref.watch(postpartumProvider).valueOrNull;
  final records = ref.watch(postpartumRecordsProvider).valueOrNull;
  return postpartum != null &&
      postpartum.birth &&
      !(records?.closed ?? false) &&
      ref.watch(estimatePolicyProvider).stage != LifeStage.pregnant;
});

/// True when the "When to get help" card belongs on screen after a birth.
final afterBirthHelpProvider = Provider<bool>(
  (ref) =>
      ref
          .watch(postpartumRecordsProvider)
          .valueOrNull
          ?.withinYearOf(ref.watch(todayProvider)) ??
      false,
);
