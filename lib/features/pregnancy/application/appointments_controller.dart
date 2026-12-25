import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/providers/today_provider.dart';
import '../../modes/application/care_reminders.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Prenatal appointments
//
// Pregnancy care is a schedule, not a single event: scans, glucose tests,
// midwife checks, consultant reviews. Kept in a phone calendar
// they lose their context: which scan, which clinic, what the last visit
// concluded, what to ask next time.
//
// Stored as a JSON string rather than a string list so the shape can gain
// fields later without a migration that drops everything already saved. A row
// that fails to parse is skipped rather than throwing, so one bad entry can
// never take the whole list down with it.
// ─────────────────────────────────────────────────────────────────────────────

/// A single scheduled or past appointment.
class Appointment {
  const Appointment({
    required this.id,
    required this.title,
    required this.dateTime,
    this.doctor,
    this.location,
    this.notes = '',
    this.questions = const [],
    this.reminderMinutes,
  });

  /// Stable identity, so editing an appointment does not depend on its index.
  final String id;

  final String title;

  /// Midwife, obstetrician, or clinic contact. Optional: plenty of
  /// appointments are booked before anyone knows who they will see.
  final String? doctor;

  final DateTime dateTime;
  final String? location;

  /// Free text, often what was said at the visit.
  final String notes;

  /// Questions to ask at this visit.
  final List<String> questions;

  /// Minutes before the visit to be reminded. Null = no reminder.
  final int? reminderMinutes;

  DateTime? get remindAt => reminderMinutes == null
      ? null
      : dateTime.subtract(Duration(minutes: reminderMinutes!));

  bool isPastAt(DateTime now) => dateTime.isBefore(now);

  Appointment copyWith({
    String? id,
    String? title,
    Object? doctor = _unset,
    DateTime? dateTime,
    Object? location = _unset,
    String? notes,
    List<String>? questions,
    Object? reminderMinutes = _unset,
  }) {
    return Appointment(
      id: id ?? this.id,
      title: title ?? this.title,
      // Sentinel rather than null-coalescing so a field can be cleared back to
      // null, which `doctor: null` alone cannot express.
      doctor: doctor == _unset ? this.doctor : doctor as String?,
      dateTime: dateTime ?? this.dateTime,
      location: location == _unset ? this.location : location as String?,
      notes: notes ?? this.notes,
      questions: questions ?? this.questions,
      reminderMinutes: reminderMinutes == _unset
          ? this.reminderMinutes
          : reminderMinutes as int?,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    if (doctor != null) 'doctor': doctor,
    'dateTime': dateTime.toIso8601String(),
    if (location != null) 'location': location,
    if (notes.isNotEmpty) 'notes': notes,
    if (questions.isNotEmpty) 'questions': questions,
    if (reminderMinutes != null) 'reminderMinutes': reminderMinutes,
  };

  /// Returns null for a row that cannot be read, so a corrupt entry is dropped
  /// instead of failing the whole decode.
  static Appointment? fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final title = json['title'];
    final parsedDate = DateTime.tryParse('${json['dateTime']}');
    if (id is! String || id.isEmpty || title is! String || parsedDate == null) {
      return null;
    }

    String? optional(Object? value) {
      if (value is! String) return null;
      final trimmed = value.trim();
      return trimmed.isEmpty ? null : trimmed;
    }

    return Appointment(
      id: id,
      title: title,
      doctor: optional(json['doctor']),
      dateTime: parsedDate,
      location: optional(json['location']),
      notes: json['notes'] is String ? json['notes'] as String : '',
      questions: json['questions'] is List
          ? (json['questions'] as List).whereType<String>().toList()
          : const [],
      reminderMinutes: json['reminderMinutes'] is int
          ? json['reminderMinutes'] as int
          : null,
    );
  }

  static const Object _unset = Object();
}

class AppointmentsNotifier extends Notifier<List<Appointment>> {
  static const _key = 'cyclecare.pregnancy_appointments.v1';

  /// Generous, but bounded: an unbounded list written to preferences on every
  /// edit eventually becomes a visible hitch.
  static const maxAppointments = 200;

  Future<void>? _loading;

  @override
  List<Appointment> build() {
    // Loaded eagerly but asynchronously: the screen can build on the first
    // frame and the list fills in a moment later.
    _loading = _load();
    return const [];
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return;
    state = _decode(raw);
  }

  /// Throws [StateError] when the list is full or could not be saved.
  /// Returns false when a reminder was asked for but could not be set.
  Future<bool> add(Appointment appointment) async {
    await _loading;
    if (state.length >= maxAppointments) {
      throw StateError('Delete an old appointment first. The list is full.');
    }
    final entry = appointment.id.isEmpty
        ? appointment.copyWith(id: newId())
        : appointment;
    await _write([...state, entry]);
    return _remind(entry);
  }

  /// Replaces the entry sharing [appointment]'s id. A no-op if it is gone:
  /// the sheet may have been open while the row was deleted elsewhere.
  Future<bool> update(Appointment appointment) async {
    await _loading;
    if (!state.any((existing) => existing.id == appointment.id)) return true;
    await _write([
      for (final existing in state)
        if (existing.id == appointment.id) appointment else existing,
    ]);
    return _remind(appointment);
  }

  Future<void> remove(String id) async {
    await _loading;
    final next = state.where((existing) => existing.id != id).toList();
    if (next.length == state.length) return;
    await _write(next);
    await _cancel(id);
  }

  /// Cancels reminders for every visit still ahead. The visits stay stored.
  Future<void> silenceUpcoming() async {
    await _loading;
    final now = ref.read(clockProvider)();
    final silenced = [
      for (final a in state)
        a.isPastAt(now) ? a : a.copyWith(reminderMinutes: null),
    ];
    for (final a in state) {
      if (a.reminderMinutes != null) await _cancel(a.id);
    }
    if (state.isNotEmpty) await _write(silenced);
  }

  Future<bool> _remind(Appointment appointment) async {
    await _cancel(appointment.id);
    final when = appointment.remindAt;
    if (when == null) return true;
    try {
      // Neutral wording: a lock screen is not a private place.
      return await ref
          .read(careRemindersProvider)
          .schedule(
            appointment.id,
            when: when,
            title: 'Appointment coming up',
            body: 'Open CycleCare for the time and your questions.',
          );
    } catch (_) {
      return false;
    }
  }

  Future<void> _cancel(String id) async {
    try {
      await ref.read(careRemindersProvider).cancel(id);
    } catch (_) {
      // Nothing was scheduled, or the platform has no scheduler.
    }
  }

  Future<void> _write(List<Appointment> next) async {
    final previous = state;
    final sorted = sortAppointments(next);
    state = sorted;
    final prefs = await SharedPreferences.getInstance();
    final saved = await prefs.setString(
      _key,
      jsonEncode([for (final entry in sorted) entry.toJson()]),
    );
    if (!saved) {
      state = previous;
      throw StateError('CycleCare could not save this appointment.');
    }
  }

  static List<Appointment> _decode(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      final items = <Appointment>[];
      for (final entry in decoded) {
        if (entry is! Map) continue;
        final appointment = Appointment.fromJson(
          entry.map((key, value) => MapEntry('$key', value)),
        );
        if (appointment != null) items.add(appointment);
      }
      return sortAppointments(items);
    } catch (_) {
      // A hand-edited or half-written value should not brick the screen.
      return const [];
    }
  }

  /// Upcoming first, soonest at the top; past appointments follow with the most
  /// recent first.
  static List<Appointment> sortAppointments(List<Appointment> items) {
    final now = DateTime.now();
    final upcoming = <Appointment>[];
    final past = <Appointment>[];
    for (final item in items) {
      (item.isPastAt(now) ? past : upcoming).add(item);
    }
    upcoming.sort((a, b) => a.dateTime.compareTo(b.dateTime));
    past.sort((a, b) => b.dateTime.compareTo(a.dateTime));
    return [...upcoming, ...past];
  }

  static String newId() {
    final stamp = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    return 'appt_$stamp';
  }
}

final appointmentsProvider =
    NotifierProvider<AppointmentsNotifier, List<Appointment>>(
      AppointmentsNotifier.new,
    );

/// Appointments still ahead, soonest first.
///
/// Re-sorted here rather than relying on the stored order: an appointment that
/// slipped from upcoming to past while the app was open would otherwise land at
/// the wrong end of its group until the next write.
final upcomingAppointmentsProvider = Provider<List<Appointment>>((ref) {
  final now = ref.watch(clockProvider)();
  return ref
      .watch(appointmentsProvider)
      .where((appointment) => !appointment.isPastAt(now))
      .toList()
    ..sort((a, b) => a.dateTime.compareTo(b.dateTime));
});

/// Appointments already attended, most recent first.
final pastAppointmentsProvider = Provider<List<Appointment>>((ref) {
  final now = ref.watch(clockProvider)();
  return ref
      .watch(appointmentsProvider)
      .where((appointment) => appointment.isPastAt(now))
      .toList()
    ..sort((a, b) => b.dateTime.compareTo(a.dateTime));
});
