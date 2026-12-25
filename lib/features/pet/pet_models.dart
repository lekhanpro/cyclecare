import 'package:flutter/widgets.dart';

import '../../core/theme/app_icons.dart';
import '../../core/utils/calendar_day.dart';

/// The four companions. Stored by [id], never by a display name: the first
/// version stored display names, so renaming one would have lost the pet.
enum PetType {
  bunny('Luna', 'luna', ['Bunny']),
  cat('Miso', 'miso', ['Kitty', 'Cat']),
  bear('Maple', 'maple', ['Bear']),
  fox('Pip', 'pip', ['Foxy', 'Fox']);

  const PetType(this.defaultName, this.asset, this._oldNames);

  /// The name each character arrives with.
  final String defaultName;

  /// File name of its rig and still picture.
  final String asset;
  final List<String> _oldNames;

  String get id => switch (this) {
    PetType.bunny => 'bunny',
    PetType.cat => 'cat',
    PetType.bear => 'bear',
    PetType.fox => 'fox',
  };

  /// What kind of animal it is, for people and screen readers.
  String get name => switch (this) {
    PetType.bunny => 'Bunny',
    PetType.cat => 'Cat',
    PetType.bear => 'Bear',
    PetType.fox => 'Fox',
  };

  IconData get icon => switch (this) {
    PetType.bunny => AppIcons.petBunny,
    PetType.cat => AppIcons.petCat,
    PetType.bear => AppIcons.petBear,
    PetType.fox => AppIcons.petFox,
  };

  String get stillAsset => 'assets/pets/still/$asset.webp';

  static PetType? parse(Object? stored) {
    for (final type in values) {
      if (type.id == stored || type._oldNames.contains(stored)) return type;
    }
    return null;
  }

  static bool isDefaultName(String name) =>
      values.any((type) => type.defaultName == name);
}

enum CompanionVisibility {
  /// Everywhere it belongs.
  show,

  /// On the Care tab only, and without notes.
  quiet,

  /// No character, garden or pet word anywhere outside its own settings.
  hide;

  String get label => switch (this) {
    CompanionVisibility.show => 'Show',
    CompanionVisibility.quiet => 'Quiet',
    CompanionVisibility.hide => 'Hide',
  };
}

enum CompanionMotion {
  system,
  play,
  pause;

  String get label => switch (this) {
    CompanionMotion.system => 'System',
    CompanionMotion.play => 'Play',
    CompanionMotion.pause => 'Pause',
  };
}

/// Everything stored about the companion, under `cc.companion.v2`.
///
/// The garden and the notes are worked out from the logs each time and are
/// never stored, so they cannot disagree with the records.
class CompanionState {
  const CompanionState({
    this.type = PetType.bunny,
    this.name = 'Luna',
    this.visibility = CompanionVisibility.show,
    this.motion = CompanionMotion.system,
    this.notesEnabled = true,
    this.since,
    this.importedMoments = 0,
    this.bonus = const {},
    this.found = const [],
    this.placed = const {},
    this.pendingFind,
    this.noteHistory = const {},
    this.questDay,
    this.questShown = const [],
    this.questHistory = const {},
    this.questDone = false,
    this.lastVisit,
    this.introSeen = true,
  });

  static const int version = 2;

  /// Bits of [bonus].
  static const int breathBit = 1;
  static const int smallThingBit = 2;

  static const int gardenSlots = 6;

  final PetType type;
  final String name;
  final CompanionVisibility visibility;
  final CompanionMotion motion;
  final bool notesEnabled;

  /// Records from this day on count as moments. Earlier ones are in
  /// [importedMoments].
  final DateTime? since;
  final int importedMoments;

  /// Day key to [breathBit] and [smallThingBit].
  final Map<String, int> bonus;

  /// Ids of found things, in the order they were found. Only ever grows.
  final List<String> found;

  /// Garden slot to found thing.
  final Map<int, String> placed;

  /// Brought back and waiting to be picked up.
  final String? pendingFind;

  /// Note rule to the last day it was shown.
  final Map<String, String> noteHistory;

  /// The day [questShown] and [questDone] belong to.
  final String? questDay;
  final List<String> questShown;

  /// Small thing to the last day it was offered.
  final Map<String, String> questHistory;
  final bool questDone;
  final String? lastVisit;

  /// False only for someone who used the earlier companion.
  final bool introSeen;

  bool get visible => visibility != CompanionVisibility.hide;
  bool get showsNotes => visibility == CompanionVisibility.show && notesEnabled;

  CompanionState copyWith({
    PetType? type,
    String? name,
    CompanionVisibility? visibility,
    CompanionMotion? motion,
    bool? notesEnabled,
    DateTime? since,
    int? importedMoments,
    Map<String, int>? bonus,
    List<String>? found,
    Map<int, String>? placed,
    Object? pendingFind = _keep,
    Map<String, String>? noteHistory,
    Object? questDay = _keep,
    List<String>? questShown,
    Map<String, String>? questHistory,
    bool? questDone,
    Object? lastVisit = _keep,
    bool? introSeen,
  }) => CompanionState(
    type: type ?? this.type,
    name: name ?? this.name,
    visibility: visibility ?? this.visibility,
    motion: motion ?? this.motion,
    notesEnabled: notesEnabled ?? this.notesEnabled,
    since: since ?? this.since,
    importedMoments: importedMoments ?? this.importedMoments,
    bonus: bonus ?? this.bonus,
    found: found ?? this.found,
    placed: placed ?? this.placed,
    pendingFind: identical(pendingFind, _keep)
        ? this.pendingFind
        : pendingFind as String?,
    noteHistory: noteHistory ?? this.noteHistory,
    questDay: identical(questDay, _keep) ? this.questDay : questDay as String?,
    questShown: questShown ?? this.questShown,
    questHistory: questHistory ?? this.questHistory,
    questDone: questDone ?? this.questDone,
    lastVisit: identical(lastVisit, _keep)
        ? this.lastVisit
        : lastVisit as String?,
    introSeen: introSeen ?? this.introSeen,
  );

  static const Object _keep = Object();

  /// Without anything that says when the app was used. Choices and found things
  /// stay. [moments] is what the found things were worth, as one number with no
  /// dates in it, so the next one is neither lost nor suddenly close.
  CompanionState withoutHistory(DateTime today, {required int moments}) =>
      copyWith(
        since: today,
        importedMoments: moments,
        bonus: const {},
        noteHistory: const {},
        questDay: null,
        questShown: const [],
        questHistory: const {},
        questDone: false,
        lastVisit: null,
      );

  Map<String, dynamic> toJson() => {
    'version': version,
    'type': type.id,
    'name': name,
    'visibility': visibility.name,
    'motion': motion.name,
    'notesEnabled': notesEnabled,
    'since': since == null ? null : dayKey(since!),
    'importedMoments': importedMoments,
    'bonus': bonus,
    'found': found,
    'placed': {for (final e in placed.entries) '${e.key}': e.value},
    'pendingFind': pendingFind,
    'noteHistory': noteHistory,
    'questDay': questDay,
    'questShown': questShown,
    'questHistory': questHistory,
    'questDone': questDone,
    'lastVisit': lastVisit,
    'introSeen': introSeen,
  };

  /// Reads version 2. Throws [FormatException] when it is not that, so the
  /// caller can keep the original text.
  factory CompanionState.fromJson(Object? json) {
    if (json is! Map<String, dynamic> || json['version'] != version) {
      throw const FormatException('Not a companion record');
    }
    final type = PetType.parse(json['type']);
    if (type == null) throw const FormatException('Unknown companion');
    final name = json['name'];
    return CompanionState(
      type: type,
      name: name is String && name.trim().isNotEmpty ? name : type.defaultName,
      visibility:
          CompanionVisibility.values.asNameMap()[json['visibility']] ??
          CompanionVisibility.show,
      motion:
          CompanionMotion.values.asNameMap()[json['motion']] ??
          CompanionMotion.system,
      notesEnabled: json['notesEnabled'] as bool? ?? true,
      since: DateTime.tryParse('${json['since']}'),
      importedMoments: json['importedMoments'] as int? ?? 0,
      bonus: _map(json['bonus'], (v) => v is int ? v : null),
      found: _strings(json['found']),
      placed: {
        for (final e in _map(json['placed'], _string).entries)
          if (int.tryParse(e.key) case final slot?
              when slot >= 0 && slot < gardenSlots)
            slot: e.value,
      },
      pendingFind: _string(json['pendingFind']),
      noteHistory: _map(json['noteHistory'], _string),
      questDay: _string(json['questDay']),
      questShown: _strings(json['questShown']),
      questHistory: _map(json['questHistory'], _string),
      questDone: json['questDone'] as bool? ?? false,
      lastVisit: _string(json['lastVisit']),
      introSeen: json['introSeen'] as bool? ?? true,
    );
  }

  static String? _string(Object? value) => value is String ? value : null;

  static List<String> _strings(Object? value) =>
      value is List ? value.whereType<String>().toList() : const [];

  static Map<String, T> _map<T extends Object>(
    Object? value,
    T? Function(Object? value) read,
  ) => {
    if (value is Map)
      for (final e in value.entries)
        if (e.key case final String key)
          if (read(e.value) case final T read) key: read,
  };
}

/// A calendar day as stored: `2026-12-26`.
String dayKey(DateTime day) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${day.year}-${two(day.month)}-${two(day.day)}';
}

/// Whole days from the stored [key] to [day], or null for an unreadable key.
int? daysSinceKey(String? key, DateTime day) {
  final then = key == null ? null : DateTime.tryParse(key);
  return then == null ? null : calendarDaysBetween(then, day);
}
