import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/logging_catalog.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Log layout: which logging categories show, and in what order
//
// A person who never tracks tests or intimacy can hide those groups and move
// the ones they use most to the top, the way Clue's "Customise tracking" and
// Flo's category editor work.
//
// Rules, in priority order:
//  • Layout is presentation only. Hiding a group never edits, clears or
//    deletes a stored value; a hidden group still appears on any day that
//    already holds a value in it, so a record can always be read and changed.
//  • Stored ids that the catalogue no longer has are ignored, never shown.
//  • Groups the catalogue gains later appear, visible, after the stored order:
//    a new category is never hidden by an old preference.
//  • At least one group always stays visible.
//  • Unreadable or newer-version storage falls back to the default layout and
//    is not overwritten until the person changes something.
// ─────────────────────────────────────────────────────────────────────────────

@immutable
class LogLayout {
  const LogLayout({this.order = const [], this.hidden = const {}});

  /// Group ids in the person's order. May omit ids; may contain stale ids.
  final List<String> order;

  /// Group ids the person chose not to see on the Log screen.
  final Set<String> hidden;

  static const LogLayout standard = LogLayout();

  static const int storageVersion = 1;

  bool get isStandard => order.isEmpty && hidden.isEmpty;

  /// Every catalogue group, in display order: the stored order first (unknown
  /// ids dropped), then any group the stored order does not mention, in
  /// catalogue order.
  List<LogGroup> ordered([List<LogGroup> catalogue = LoggingCatalog.groups]) {
    final byId = {for (final group in catalogue) group.id: group};
    final seen = <String>{};
    final result = <LogGroup>[];
    for (final id in order) {
      final group = byId[id];
      if (group != null && seen.add(id)) result.add(group);
    }
    for (final group in catalogue) {
      if (seen.add(group.id)) result.add(group);
    }
    return result;
  }

  /// Whether the group [groupId] is hidden. Unknown ids are not.
  bool isHidden(String groupId) => hidden.contains(groupId);

  /// Hidden ids that exist in [catalogue].
  Set<String> hiddenKnown([List<LogGroup> catalogue = LoggingCatalog.groups]) {
    final known = {for (final group in catalogue) group.id};
    return hidden.where(known.contains).toSet();
  }

  /// The groups the Log screen shows for a day: every visible group, plus a
  /// hidden group when [hasValues] says the day already records something in
  /// it. Order follows [ordered].
  List<LogGroup> shownFor(
    bool Function(LogGroup group) hasValues, [
    List<LogGroup> catalogue = LoggingCatalog.groups,
  ]) => [
    for (final group in ordered(catalogue))
      if (!isHidden(group.id) || hasValues(group)) group,
  ];

  /// This layout with [groupId] hidden or shown. Refuses (returns this
  /// layout unchanged) to hide the last visible group.
  LogLayout withHidden(
    String groupId,
    bool hide, [
    List<LogGroup> catalogue = LoggingCatalog.groups,
  ]) {
    if (!catalogue.any((group) => group.id == groupId)) return this;
    final next = {...hiddenKnown(catalogue)};
    if (hide) {
      next.add(groupId);
      if (next.length >= catalogue.length) return this;
    } else {
      next.remove(groupId);
    }
    return LogLayout(order: _knownOrder(catalogue), hidden: next);
  }

  /// This layout with the group at [oldIndex] of [ordered] moved to
  /// [newIndex] (ReorderableListView semantics: [newIndex] counts the item's
  /// old slot).
  LogLayout reordered(
    int oldIndex,
    int newIndex, [
    List<LogGroup> catalogue = LoggingCatalog.groups,
  ]) {
    final ids = [for (final group in ordered(catalogue)) group.id];
    if (oldIndex < 0 || oldIndex >= ids.length) return this;
    var target = newIndex > oldIndex ? newIndex - 1 : newIndex;
    target = target.clamp(0, ids.length - 1);
    final id = ids.removeAt(oldIndex);
    ids.insert(target, id);
    return LogLayout(order: ids, hidden: hiddenKnown(catalogue));
  }

  List<String> _knownOrder(List<LogGroup> catalogue) =>
      order.isEmpty ? const [] : [for (final g in ordered(catalogue)) g.id];

  String encode() => jsonEncode({
    'version': storageVersion,
    'order': order,
    'hidden': hidden.toList()..sort(),
  });

  /// Reads a stored layout. Anything unreadable, or written by a newer app
  /// version, reads as null (the caller keeps the standard layout).
  static LogLayout? decode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final json = jsonDecode(raw);
      if (json is! Map) return null;
      final version = json['version'];
      if (version is! int || version > storageVersion) return null;
      final order = json['order'];
      final hidden = json['hidden'];
      return LogLayout(
        order: [
          if (order is List)
            for (final id in order)
              if (id is String && id.isNotEmpty) id,
        ],
        hidden: {
          if (hidden is List)
            for (final id in hidden)
              if (id is String && id.isNotEmpty) id,
        },
      );
    } catch (_) {
      return null;
    }
  }

  @override
  bool operator ==(Object other) =>
      other is LogLayout &&
      listEquals(other.order, order) &&
      setEquals(other.hidden, hidden);

  @override
  int get hashCode =>
      Object.hash(Object.hashAll(order), Object.hashAll(hidden));
}

/// The person's log layout, loaded from and saved to local storage.
class LogLayoutNotifier extends Notifier<LogLayout> {
  static const storageKey = 'cyclecare.log_layout.v1';

  Future<void>? _loading;

  @override
  LogLayout build() {
    _loading = _load();
    return LogLayout.standard;
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final stored = LogLayout.decode(prefs.getString(storageKey));
      if (stored != null) state = stored;
    } catch (_) {
      // Keep the standard layout; nothing is written back.
    }
  }

  /// Completes once stored preferences have been read.
  Future<void> ready() => _loading ?? Future.value();

  Future<bool> setHidden(String groupId, bool hide) async {
    await ready();
    return _save(state.withHidden(groupId, hide));
  }

  /// [shown] is the groups in the order they are listed when the person has
  /// not arranged them, so the first drag moves what they see.
  Future<bool> reorder(
    int oldIndex,
    int newIndex, [
    List<LogGroup> shown = LoggingCatalog.groups,
  ]) async {
    await ready();
    return _save(state.reordered(oldIndex, newIndex, shown));
  }

  Future<bool> reset() async {
    await ready();
    return _save(LogLayout.standard);
  }

  /// Applies [next] only if it was stored. Returns whether it was.
  Future<bool> _save(LogLayout next) async {
    if (next == state) return true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final ok = next.isStandard
          ? await prefs.remove(storageKey)
          : await prefs.setString(storageKey, next.encode());
      if (!ok) return false;
    } catch (_) {
      return false;
    }
    state = next;
    return true;
  }
}

final logLayoutProvider = NotifierProvider<LogLayoutNotifier, LogLayout>(
  LogLayoutNotifier.new,
);
