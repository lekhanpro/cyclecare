import 'dart:convert';

import '../../../core/utils/calendar_day.dart';
import '../../tracking/domain/life_stage.dart';
import 'partner_about.dart';
import 'partner_help.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Partner share settings (owner side)
//
// One record says what the owner shares, for how far back, and whether sharing
// is on at all. The one-off code, every live link and the preview are built from
// it and from nothing else, so they cannot disagree.
//
// Privacy rules held here, not in the UI:
//  • Stored defaults share nothing. A category is only ever sent after the
//    owner completes setup and ticks the consent box ([consentedAt]).
//  • The setup screen *suggests* [PartnerShareSettings.suggestedCategories]
//    (phase, period estimate, tips). Fertility timing, mood,
//    symptoms and pain stay off until chosen one by one.
//  • Intimacy, protection, sex drive, pregnancy/ovulation tests and daily
//    notes have no category at all, so no switch, bug or modified setting can
//    send them. [PartnerShareSettings.neverShared] names them for the UI.
//  • Pausing or stopping is local and immediate: a paused owner produces no
//    snapshot, no code and no upload.
//  • Entering or leaving pregnancy or the time after one pauses sharing until
//    the owner looks at it again ([PartnerShareSettings.heldFor]). So does
//    first period mode, and hormonal contraception for somebody who shares a
//    fertility estimate, because its fields would vanish from the other phone.
// ─────────────────────────────────────────────────────────────────────────────

/// One thing a partner can be shown.
enum PartnerCategory {
  phase(
    'phase',
    'Cycle phase and day',
    'Period, between periods or before the period. No ovulation.',
  ),
  periodEstimate(
    'next_period',
    'Period estimate',
    'A range of dates. They can set a reminder from it.',
  ),
  history(
    'history',
    'Recorded periods',
    'Dates you logged, as far back as you choose.',
  ),
  tips('support_tip', 'Ideas for support', 'General ideas with sources.'),
  help('help', 'What helps me', 'Your own picks, shown first.'),
  fertileWindow(
    'fertile',
    'Fertile-window estimate',
    'Not reliable for contraception. Phases then get their full names, '
        'ovulation too.',
  ),
  ovulation(
    'ovulation',
    'Ovulation estimate',
    'The single day. Phases then get their full names.',
  ),
  pms('pms', 'PMS-window estimate', 'The days before your period.'),
  mood('mood', 'Mood', 'Only on the day you log it.'),
  symptoms('symptoms', 'Symptoms', 'Only on the day you log them.'),
  pain('pain', 'Pain level', 'Only on the day you log it.'),
  name('name', 'Your name', 'So they know whose update it is.'),
  note('note', 'A message from you', 'A line you write yourself.'),
  about('about', 'About me', 'Small things you write down for them.');

  const PartnerCategory(this.wire, this.label, this.description);

  /// The name this choice is stored under.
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
    return switch (this) {
      PartnerHistoryWindow.todayOnly => null,
      PartnerHistoryWindow.oneCycle => addCalendarDays(today, -60),
      PartnerHistoryWindow.threeCycles => addCalendarDays(today, -120),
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
    this.note = '',
    this.noteAt,
    this.helps = const {},
    this.about = const {},
    this.reactions = true,
    this.paused = false,
    this.consentedAt,
    this.consentedStage,
    this.stageHeld = false,
    this.lastSharedAt,
    this.hormonal,
    this.reviewedAt,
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
    'Intimacy, protection, sex drive and moods about sex',
    'Symptoms about ovulation, bleeding or intimate parts',
    'Pregnancy and ovulation tests',
    'Daily notes and journal entries',
    'Temperature, weight and medication',
  ];

  final Set<PartnerCategory> categories;
  final PartnerHistoryWindow historyWindow;

  /// The owner's message (sent only with [PartnerCategory.note]).
  final String note;
  final DateTime? noteAt;

  /// What the owner says helps them (sent only with [PartnerCategory.help]).
  final Set<HelpIdea> helps;

  /// Small things the owner wrote (sent only with [PartnerCategory.about]).
  final Map<AboutLine, String> about;

  /// Whether a partner may send one of the fixed phrases back.
  final bool reactions;

  /// True stops every snapshot, code and upload until resumed.
  final bool paused;

  /// When the owner ticked the consent box. Null: setup not completed, and
  /// nothing is shared whatever [categories] says.
  final DateTime? consentedAt;

  /// Which part of life that consent was given for; see [heldFor].
  final String? consentedStage;

  /// Set once sharing was held for a change of stage. It stays held until the
  /// owner answers, even when life returns to the stage they agreed in: cycles
  /// coming back after a pregnancy must not restart sharing by themselves.
  final bool stageHeld;

  /// When an update last left this phone (code shared or upload sent).
  final DateTime? lastSharedAt;

  /// Whether hormonal contraception was in use when the owner last agreed, or
  /// since then while it made no difference to what they share. Null in records
  /// from before 3.2, which are never held for it.
  final bool? hormonal;

  /// When the owner last said that what they share is still right.
  final DateTime? reviewedAt;

  /// How long after agreeing, and then how often, the owner is asked whether it
  /// is still right.
  static const firstReview = Duration(days: 7);
  static const laterReview = Duration(days: 90);

  /// Whether to ask now. Sharing something more is a new agreement.
  bool reviewDueAt(DateTime now) {
    final agreed = consentedAt;
    if (agreed == null || !isSharing) return false;
    final reviewed = reviewedAt;
    final from = reviewed == null || reviewed.isBefore(agreed)
        ? agreed.add(firstReview)
        : reviewed.add(laterReview);
    return !now.isBefore(from);
  }

  bool get sharesFertility => categories.any((c) => c.isFertility);

  bool get isSetUp => consentedAt != null;

  /// Whether anything may be shared right now.
  bool get isSharing => isSetUp && !paused && categories.isNotEmpty;

  /// The part of life [policy] describes, as far as consent to share goes.
  /// Everything that has cycles counts as one.
  static String stageOf(EstimatePolicy policy) => switch (policy.pause) {
    EstimatePause.pregnancy => 'pregnancy',
    EstimatePause.postpartum => 'after_pregnancy',
    _ => policy.firstPeriods ? 'first_periods' : 'cycles',
  };

  /// Whether [policy] says hormonal contraception is in use. Null where the
  /// answer changes nothing.
  static bool? hormonalOf(EstimatePolicy policy) => switch (policy.pause) {
    EstimatePause.none => false,
    EstimatePause.hormonal => true,
    _ => null,
  };

  /// True when life has changed since the owner agreed to share. A pregnancy
  /// starting or ending would otherwise show up on another phone by itself, so
  /// sharing waits until the owner has looked at it.
  ///
  /// Starting or stopping hormonal contraception holds only somebody who shares a
  /// fertility estimate. For everybody else the message stays the same, and a
  /// sudden pause would be the only sign of it.
  bool heldFor(EstimatePolicy policy) {
    if (!isSetUp) return false;
    if (stageHeld || stageOf(policy) != (consentedStage ?? 'cycles')) {
      return true;
    }
    final now = hormonalOf(policy);
    return sharesFertility &&
        hormonal != null &&
        now != null &&
        now != hormonal;
  }

  /// What would happen if the owner continued after a hold.
  String heldText(EstimatePolicy policy) {
    if (!policy.period) {
      return 'Your tracking has changed. If you continue, no cycle or period '
          'dates are shared, only the other things you chose.';
    }
    if (hormonalOf(policy) ?? false) {
      return sharesFertility
          ? 'Your tracking has changed. If you continue, fertile days and '
                'ovulation are gone from what they see. They may notice.'
          : 'Your tracking has changed. If you continue, period estimates are '
                'shared again.';
    }
    return 'Your tracking has changed. If you continue, cycle and period '
        'estimates are shared again.';
  }

  /// The categories that actually apply now: none until consent, none while
  /// paused.
  Set<PartnerCategory> get effectiveCategories =>
      isSharing ? categories : const {};

  bool shares(PartnerCategory category) =>
      effectiveCategories.contains(category);

  PartnerShareSettings copyWith({
    Set<PartnerCategory>? categories,
    PartnerHistoryWindow? historyWindow,
    String? note,
    Object? noteAt = _keep,
    Set<HelpIdea>? helps,
    Map<AboutLine, String>? about,
    bool? reactions,
    bool? paused,
    Object? consentedAt = _keep,
    String? consentedStage,
    bool? stageHeld,
    Object? lastSharedAt = _keep,
    bool? hormonal,
    DateTime? reviewedAt,
  }) => PartnerShareSettings(
    categories: categories ?? this.categories,
    historyWindow: historyWindow ?? this.historyWindow,
    note: note ?? this.note,
    noteAt: identical(noteAt, _keep) ? this.noteAt : noteAt as DateTime?,
    helps: helps ?? this.helps,
    about: about ?? this.about,
    reactions: reactions ?? this.reactions,
    paused: paused ?? this.paused,
    consentedStage: consentedStage ?? this.consentedStage,
    stageHeld: stageHeld ?? this.stageHeld,
    hormonal: hormonal ?? this.hormonal,
    reviewedAt: reviewedAt ?? this.reviewedAt,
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
    'note': note,
    'note_at': noteAt?.toUtc().toIso8601String(),
    'helps': [for (final h in helps) h.name],
    if (about.isNotEmpty) 'about': AboutLine.write(about),
    'reactions': reactions,
    'paused': paused,
    'consented_stage': consentedStage,
    if (stageHeld) 'stage_held': true,
    if (hormonal != null) 'hormonal': hormonal,
    if (reviewedAt != null)
      'reviewed_at': reviewedAt!.toUtc().toIso8601String(),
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
      note: _clip(json['note'], maxNoteLength),
      noteAt: time(json['note_at']),
      helps: {
        if (json['helps'] case final List<Object?> ids)
          for (final id in ids) ?HelpIdea.fromId(id),
      },
      about: AboutLine.read(json['about']),
      reactions: json['reactions'] != false,
      consentedStage: json['consented_stage'] as String?,
      stageHeld: json['stage_held'] == true,
      hormonal: json['hormonal'] is bool ? json['hormonal'] as bool : null,
      reviewedAt: time(json['reviewed_at']),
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

  static const List<String> all = [
    phase,
    nextPeriod,
    mood,
    symptoms,
    fertile,
    tip,
    ovulation,
    pms,
    pain,
    note,
  ];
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
