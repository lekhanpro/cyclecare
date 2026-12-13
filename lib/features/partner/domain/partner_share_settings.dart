import 'dart:convert';

// ─────────────────────────────────────────────────────────────────────────────
// Partner share settings (owner side)
//
// One record says what the owner shares, with whom, for how far back, and
// whether sharing is on at all. It feeds the one-off share code, the live
// server link and the "what your partner sees" preview, so the three cannot
// disagree.
//
// Privacy rules held here, not in the UI:
//  • Stored defaults share nothing. A category is only ever sent after the
//    owner completes setup and ticks the consent box ([consentedAt]).
//  • The setup screen *suggests* [PartnerShareSettings.suggestedCategories]
//    (phase, period estimate, partner tips). Fertility timing, mood,
//    symptoms and pain stay off until chosen one by one.
//  • Intimacy, protection, sex drive, pregnancy/ovulation tests and daily
//    notes have no category at all, so no switch, bug or modified setting can
//    send them. [PartnerShareSettings.neverShared] names them for the UI.
//  • Pausing or stopping is local and immediate: a paused owner produces no
//    snapshot, no code and no upload.
// ─────────────────────────────────────────────────────────────────────────────

/// One thing a partner can be shown. Wire names match the server consent
/// field names, so a category maps 1:1 onto `PartnerConsent.fields`.
enum PartnerCategory {
  phase(
    'phase',
    'Cycle phase & day',
    'Which phase you are in and the cycle day',
  ),
  periodEstimate(
    'next_period',
    'Period estimate',
    'When your next period is likely, as a range of dates',
  ),
  history(
    'history',
    'Recorded periods',
    'Period dates you logged, within the time window below',
  ),
  tips(
    'support_tip',
    'Partner tips',
    'Gentle ideas for supporting you in this phase',
  ),
  fertileWindow(
    'fertile',
    'Fertile-window estimate',
    'Estimated fertile days. Not reliable for contraception.',
  ),
  ovulation('ovulation', 'Ovulation estimate', 'The single estimated day'),
  pms('pms', 'PMS-window estimate', 'The days before your period'),
  mood('mood', 'Today’s mood', 'Only on days you log one'),
  symptoms('symptoms', 'Today’s symptoms', 'Only on days you log them'),
  pain('pain', 'Today’s pain level', 'Only on days you log it'),
  name('name', 'Your name', 'So your partner knows whose update it is'),
  note('note', 'A message from you', 'A line you write yourself');

  const PartnerCategory(this.wire, this.label, this.description);

  /// The consent field name used on the wire and by the server allow-list.
  final String wire;
  final String label;
  final String description;

  /// Fertility timing: shown with a caution in the UI.
  bool get isFertility =>
      this == PartnerCategory.fertileWindow ||
      this == PartnerCategory.ovulation;

  /// Observations about the person's day rather than estimates.
  bool get isPersonal =>
      this == PartnerCategory.mood ||
      this == PartnerCategory.symptoms ||
      this == PartnerCategory.pain;

  static PartnerCategory? fromWire(String value) {
    for (final c in values) {
      if (c.wire == value) return c;
    }
    return null;
  }
}

/// How far back recorded periods are shared.
enum PartnerHistoryWindow {
  todayOnly('today', 'None', 'No past periods are shared'),
  oneCycle('one_cycle', '1 cycle', 'Periods from about the last 2 months'),
  threeCycles(
    'three_cycles',
    '3 cycles',
    'Periods from about the last 4 months',
  );

  const PartnerHistoryWindow(this.wire, this.label, this.description);
  final String wire;
  final String label;
  final String description;

  /// Earliest period start that may be shared, counted back from [today].
  /// Null for [todayOnly]: nothing from the past.
  DateTime? cutoff(DateTime today) {
    final day = DateTime(today.year, today.month, today.day);
    return switch (this) {
      PartnerHistoryWindow.todayOnly => null,
      PartnerHistoryWindow.oneCycle => day.subtract(const Duration(days: 60)),
      PartnerHistoryWindow.threeCycles => day.subtract(
        const Duration(days: 120),
      ),
    };
  }

  static PartnerHistoryWindow fromWire(Object? value) {
    for (final w in values) {
      if (w.wire == value) return w;
    }
    return PartnerHistoryWindow.oneCycle;
  }
}

class PartnerShareSettings {
  const PartnerShareSettings({
    this.categories = const {},
    this.historyWindow = PartnerHistoryWindow.oneCycle,
    this.partnerName = '',
    this.note = '',
    this.paused = false,
    this.consentedAt,
    this.lastSharedAt,
  });

  static const int schemaVersion = 2;
  static const int maxNameLength = 40;
  static const int maxNoteLength = 280;

  /// Pre-ticked on the setup screen, never stored without consent.
  static const Set<PartnerCategory> suggestedCategories = {
    PartnerCategory.phase,
    PartnerCategory.periodEstimate,
    PartnerCategory.tips,
  };

  /// Logged details that have no share category and can never leave.
  static const List<String> neverShared = [
    'Intimacy, protection and sex drive',
    'Pregnancy and ovulation tests',
    'Daily notes and journal entries',
    'Temperature, weight and medication',
  ];

  final Set<PartnerCategory> categories;
  final PartnerHistoryWindow historyWindow;

  /// Who the owner is sharing with, for their own reference only.
  final String partnerName;

  /// The owner's message (sent only with [PartnerCategory.note]).
  final String note;

  /// True stops every snapshot, code and upload until resumed.
  final bool paused;

  /// When the owner ticked the consent box. Null: setup not completed, and
  /// nothing is shared whatever [categories] says.
  final DateTime? consentedAt;

  /// When an update last left this phone (code shared or upload sent).
  final DateTime? lastSharedAt;

  bool get isSetUp => consentedAt != null;

  /// Whether anything may be shared right now.
  bool get isSharing => isSetUp && !paused && categories.isNotEmpty;

  /// The categories that actually apply now: none until consent, none while
  /// paused.
  Set<PartnerCategory> get effectiveCategories =>
      isSharing ? categories : const {};

  bool shares(PartnerCategory category) =>
      effectiveCategories.contains(category);

  /// Consent field names for a live link.
  List<String> get consentFields => [
    for (final c in PartnerCategory.values)
      if (effectiveCategories.contains(c)) c.wire,
  ];

  PartnerShareSettings copyWith({
    Set<PartnerCategory>? categories,
    PartnerHistoryWindow? historyWindow,
    String? partnerName,
    String? note,
    bool? paused,
    Object? consentedAt = _keep,
    Object? lastSharedAt = _keep,
  }) => PartnerShareSettings(
    categories: categories ?? this.categories,
    historyWindow: historyWindow ?? this.historyWindow,
    partnerName: partnerName ?? this.partnerName,
    note: note ?? this.note,
    paused: paused ?? this.paused,
    consentedAt: identical(consentedAt, _keep)
        ? this.consentedAt
        : consentedAt as DateTime?,
    lastSharedAt: identical(lastSharedAt, _keep)
        ? this.lastSharedAt
        : lastSharedAt as DateTime?,
  );

  static const Object _keep = Object();

  Map<String, Object?> toJson() => {
    'v': schemaVersion,
    'categories': [for (final c in categories) c.wire],
    'history': historyWindow.wire,
    'partner_name': partnerName,
    'note': note,
    'paused': paused,
    'consented_at': consentedAt?.toUtc().toIso8601String(),
    'last_shared_at': lastSharedAt?.toUtc().toIso8601String(),
  };

  String encode() => jsonEncode(toJson());

  /// Reads a stored record. Unknown categories (from a newer app) are
  /// dropped rather than guessed at; bad values fall back to "not shared".
  factory PartnerShareSettings.fromJson(Map<String, dynamic> json) {
    DateTime? time(Object? v) =>
        v is String ? DateTime.tryParse(v)?.toLocal() : null;
    final raw = json['categories'];
    final categories = <PartnerCategory>{
      if (raw is List)
        for (final v in raw)
          if (v is String && PartnerCategory.fromWire(v) != null)
            PartnerCategory.fromWire(v)!,
    };
    return PartnerShareSettings(
      categories: categories,
      historyWindow: PartnerHistoryWindow.fromWire(json['history']),
      partnerName: _clip(json['partner_name'], maxNameLength),
      note: _clip(json['note'], maxNoteLength),
      paused: json['paused'] == true,
      consentedAt: time(json['consented_at']),
      lastSharedAt: time(json['last_shared_at']),
    );
  }

  static PartnerShareSettings? decode(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      final json = jsonDecode(raw);
      return json is Map<String, dynamic>
          ? PartnerShareSettings.fromJson(json)
          : null;
    } catch (_) {
      return null;
    }
  }

  static String _clip(Object? value, int max) {
    if (value is! String) return '';
    final trimmed = value.trim();
    return trimmed.length > max ? trimmed.substring(0, max) : trimmed;
  }

  /// Validates a partner name before saving. Returns an error or null.
  static String? validateName(String value) =>
      value.trim().length > maxNameLength
      ? 'Keep the name to $maxNameLength characters.'
      : null;

  /// Validates the owner's message. Returns an error or null.
  static String? validateNote(String value) =>
      value.trim().length > maxNoteLength
      ? 'Keep the message to $maxNoteLength characters.'
      : null;
}

/// Keys of the v1 one-off sharing switches, kept for migration.
abstract final class LegacyPartnerKeys {
  static const phase = 'cyclecare.partner.phase';
  static const nextPeriod = 'cyclecare.partner.next_period';
  static const mood = 'cyclecare.partner.mood';
  static const symptoms = 'cyclecare.partner.symptoms';
  static const fertile = 'cyclecare.partner.fertile';
  static const tip = 'cyclecare.partner.tip';
  static const ovulation = 'cyclecare.partner.ovulation';
  static const pms = 'cyclecare.partner.pms';
  static const pain = 'cyclecare.partner.pain';
  static const note = 'cyclecare.partner.note';

  static const Map<String, PartnerCategory> switches = {
    phase: PartnerCategory.phase,
    nextPeriod: PartnerCategory.periodEstimate,
    mood: PartnerCategory.mood,
    symptoms: PartnerCategory.symptoms,
    fertile: PartnerCategory.fertileWindow,
    tip: PartnerCategory.tips,
    ovulation: PartnerCategory.ovulation,
    pms: PartnerCategory.pms,
    pain: PartnerCategory.pain,
  };
}

/// Builds v2 settings from the v1 switches, preserving every choice.
///
/// A v1 person who had switched something on had already chosen to share it
/// (v1 switches all started off), so their choice counts as consent dated at
/// migration. With nothing switched on, setup is simply not complete. The old
/// v1 one-off code sent the owner's name, so `name` carries over too.
PartnerShareSettings migrateLegacyPartnerSettings({
  required bool? Function(String key) readBool,
  required String? Function(String key) readString,
  required DateTime now,
}) {
  final chosen = <PartnerCategory>{
    for (final entry in LegacyPartnerKeys.switches.entries)
      if (readBool(entry.key) == true) entry.value,
  };
  final note = readString(LegacyPartnerKeys.note)?.trim() ?? '';
  if (chosen.isEmpty) {
    return PartnerShareSettings(
      note: note.length > PartnerShareSettings.maxNoteLength
          ? note.substring(0, PartnerShareSettings.maxNoteLength)
          : note,
    );
  }
  return PartnerShareSettings(
    categories: {
      ...chosen,
      PartnerCategory.name,
      if (note.isNotEmpty) PartnerCategory.note,
    },
    note: note.length > PartnerShareSettings.maxNoteLength
        ? note.substring(0, PartnerShareSettings.maxNoteLength)
        : note,
    consentedAt: now,
  );
}

// ── Pairing codes ────────────────────────────────────────────────────────────

/// What a pasted code turned out to be.
enum PairingCodeKind {
  /// A live-link invitation from a partner server (`CCLINK-<48 hex>`).
  invite,

  /// A self-contained one-off update (`CC1-<payload>-<check>`).
  update,
}

class PairingCode {
  const PairingCode(this.kind, this.value);
  final PairingCodeKind kind;

  /// Normalised: whitespace removed, invite prefix and hex in canonical case.
  final String value;
}

final RegExp _inviteBody = RegExp(r'^[0-9a-f]{48}$');

/// Classifies and normalises whatever the partner pasted, so one box accepts
/// either kind of code. Returns null for anything that is neither.
///
/// Messaging apps wrap and re-case long strings, so whitespace is removed and
/// the invite prefix is matched case-insensitively. The update code's own
/// checksum is still verified later by `decodeShareCode`.
PairingCode? parsePairingCode(String input) {
  final compact = input.replaceAll(RegExp(r'\s'), '');
  if (compact.isEmpty || compact.length > 8192) return null;
  final upper = compact.toUpperCase();
  if (upper.startsWith('CCLINK-')) {
    final body = compact.substring(7).toLowerCase();
    return _inviteBody.hasMatch(body)
        ? PairingCode(PairingCodeKind.invite, 'CCLINK-$body')
        : null;
  }
  // The payload is base64url and may itself contain dashes.
  if (upper.startsWith('CC1-') && compact.lastIndexOf('-') > 4) {
    return PairingCode(PairingCodeKind.update, compact);
  }
  return null;
}
