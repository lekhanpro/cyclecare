import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../../../core/utils/calendar_day.dart';
import '../../tracking/domain/cycle_models.dart';
import 'partner_about.dart';
import 'partner_help.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Partner share code
//
// This one-off snapshot is a code the owner sends and the partner pastes in. The
// code *is* the data: compact JSON, base64url, with a checksum. It is not
// encrypted, and the sheet that sends it says so. Live links carry the same
// JSON, encrypted (see data/partner_crypto.dart).
//
//   CC1-<payload>-<check>
//
// The checksum is the first 8 hex characters of SHA-256 over the payload. It is
// there to catch a mistyped or truncated paste, not to stop forgery — anyone
// can recompute it. That is acceptable because the code only ever carries what
// the owner chose to send to this person; there is nothing behind it to reach.
//
// Only switched-on fields are written. An absent key means "not shared", which
// is different from "shared but empty" and the dashboard shows the difference.
// ─────────────────────────────────────────────────────────────────────────────

const _prefix = 'CC1';

/// A recorded period the owner chose to share (history window). [end] is
/// null when the period's end was not logged.
class SharedPeriod {
  const SharedPeriod(this.start, [this.end]);
  final DateTime start;
  final DateTime? end;

  String encode() {
    final s = _day(start);
    return end == null ? s : '$s/${_day(end!)}';
  }

  static SharedPeriod? decode(Object? value) {
    if (value is! String) return null;
    final parts = value.split('/');
    final start = DateTime.tryParse(parts.first);
    if (start == null) return null;
    final end = parts.length > 1 ? DateTime.tryParse(parts[1]) : null;
    return SharedPeriod(start, end);
  }

  @override
  bool operator ==(Object other) =>
      other is SharedPeriod && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);
}

/// The first day of a phase in the current cycle.
class PhaseStart {
  const PhaseStart(this.phase, this.start);
  final CyclePhase phase;
  final DateTime start;

  String encode() => '${phase.label}/${_day(start)}';

  static PhaseStart? decode(Object? value) {
    if (value is! String) return null;
    final parts = value.split('/');
    if (parts.length != 2) return null;
    final start = DateTime.tryParse(parts[1]);
    for (final phase in CyclePhase.values) {
      if (phase.label == parts[0] && start != null) {
        return PhaseStart(phase, start);
      }
    }
    return null;
  }
}

String _day(DateTime v) =>
    '${v.year.toString().padLeft(4, '0')}-'
    '${v.month.toString().padLeft(2, '0')}-'
    '${v.day.toString().padLeft(2, '0')}';

/// Where the cycle is, said without anything about ovulation. This is all the
/// other phone learns unless a fertility estimate is shared as well: phase names
/// and their dates give the fertile days away. Names are on the wire.
enum PartnerPart {
  period('Period'),
  between('Between periods'),
  before('Before the period');

  const PartnerPart(this.label);
  final String label;

  static PartnerPart? fromId(Object? id) {
    for (final part in values) {
      if (part.name == id) return part;
    }
    return null;
  }
}

/// The first day of a [PartnerPart].
class PartStart {
  const PartStart(this.part, this.start);
  final PartnerPart part;
  final DateTime start;

  String encode() => '${part.name}/${_day(start)}';

  static PartStart? decode(Object? value) {
    if (value is! String) return null;
    final [id, ...rest] = value.split('/');
    final part = PartnerPart.fromId(id);
    final start = rest.length == 1 ? DateTime.tryParse(rest.single) : null;
    return part == null || start == null ? null : PartStart(part, start);
  }
}

/// What one code carries. Every field except the timestamps is optional.
class PartnerSnapshot {
  const PartnerSnapshot({
    required this.createdAt,
    required this.expiresAt,
    this.ownerName,
    this.phase,
    this.cycleDay,
    this.nextPeriod,
    this.nextPeriodEarliest,
    this.nextPeriodLatest,
    this.periods,
    this.fertileStart,
    this.fertileEnd,
    this.ovulation,
    this.pmsStart,
    this.pmsEnd,
    this.mood,
    this.symptoms,
    this.painLevel,
    this.supportTip,
    this.note,
    this.noteDay,
    DateTime? day,
    this.cycleStart,
    this.phaseStarts,
    this.knownUntil,
    this.forecasts,
    this.helps,
    this.part,
    this.partStarts,
    this.noEstimate = false,
    this.about,
  }) : _dayOverride = day;

  final DateTime createdAt;
  final DateTime expiresAt;
  final String? ownerName;

  /// Phase label, e.g. "Luteal". Without a fertility estimate it is only ever
  /// "Menstrual", during a period, which versions before 3.2 show as "Period".
  final String? phase;
  final int? cycleDay;
  final DateTime? nextPeriod;

  /// The likely range around [nextPeriod]; null in older codes.
  final DateTime? nextPeriodEarliest;
  final DateTime? nextPeriodLatest;

  /// Recorded periods inside the owner's history window, newest first.
  final List<SharedPeriod>? periods;
  final DateTime? fertileStart;
  final DateTime? fertileEnd;
  final DateTime? ovulation;
  final DateTime? pmsStart;
  final DateTime? pmsEnd;
  final String? mood;
  final List<String>? symptoms;

  /// 0–10, as logged.
  final int? painLevel;

  /// Set when the owner shares general ideas. The text is what app versions
  /// before 3.0 show; newer ones choose ideas from the phase themselves.
  final String? supportTip;
  final String? note;

  /// The day the owner wrote [note].
  final DateTime? noteDay;

  final DateTime? _dayOverride;

  /// The owner's calendar day when this was made. The other phone may be in
  /// another time zone, so it cannot be worked out from [createdAt].
  DateTime get day => _dayOverride ?? calendarDay(createdAt);

  /// Day 1 of the current cycle.
  final DateTime? cycleStart;

  /// When each phase of this cycle starts, up to [knownUntil].
  final List<PhaseStart>? phaseStarts;

  /// The last day the partner's phone may still work out a cycle day and phase
  /// for by itself. After it, only a new update can say.
  final DateTime? knownUntil;

  /// Start ranges for the periods after the next one.
  final List<SharedPeriod>? forecasts;

  /// What the owner says helps them.
  final List<HelpIdea>? helps;

  /// Set instead of the phase names while no fertility estimate is shared.
  final PartnerPart? part;
  final List<PartStart>? partStarts;

  /// Something about the cycle is shared, and there is nothing to say about it.
  /// The same for a late period, cycles that vary too much, a pregnancy, the time
  /// after one and predictions that are off, so that it names none of them.
  final bool noEstimate;

  /// What this says on [today]. Once the estimated range is over it says nothing
  /// about the cycle any more, just like an update made that day.
  PartnerSnapshot asOf(DateTime today) {
    final last = nextPeriodLatest ?? nextPeriod;
    if (last == null || calendarDaysBetween(today, last) >= 0) return this;
    return PartnerSnapshot(
      createdAt: createdAt,
      expiresAt: expiresAt,
      ownerName: ownerName,
      periods: periods,
      mood: mood,
      symptoms: symptoms,
      painLevel: painLevel,
      supportTip: supportTip,
      note: note,
      noteDay: noteDay,
      day: day,
      helps: helps,
      about: about,
      noEstimate: true,
    );
  }

  /// Small things the owner wrote down. Null when not shared.
  final Map<AboutLine, String>? about;

  bool isExpiredAt(DateTime now) => !now.isBefore(expiresAt);

  /// Says nothing but when it was made. Sent when the shared space is on and
  /// the owner shares nothing else.
  bool get isBare => toJson().keys.every(const {'c', 'x', 'd'}.contains);

  Map<String, Object> toJson() {
    return {
      'c': createdAt.toUtc().millisecondsSinceEpoch,
      'x': expiresAt.toUtc().millisecondsSinceEpoch,
      if (ownerName != null) 'n': ownerName!,
      if (phase != null) 'ph': phase!,
      if (cycleDay != null) 'cd': cycleDay!,
      if (nextPeriod != null) 'np': _day(nextPeriod!),
      if (nextPeriodEarliest != null) 'ne': _day(nextPeriodEarliest!),
      if (nextPeriodLatest != null) 'nl': _day(nextPeriodLatest!),
      if (periods != null) 'hp': [for (final p in periods!) p.encode()],
      if (fertileStart != null) 'fs': _day(fertileStart!),
      if (fertileEnd != null) 'fe': _day(fertileEnd!),
      if (ovulation != null) 'ov': _day(ovulation!),
      if (pmsStart != null) 'ps': _day(pmsStart!),
      if (pmsEnd != null) 'pe': _day(pmsEnd!),
      if (mood != null) 'm': mood!,
      if (symptoms != null) 's': symptoms!,
      if (painLevel != null) 'p': painLevel!,
      if (supportTip != null) 't': supportTip!,
      if (note != null) 'no': note!,
      if (noteDay != null) 'nd': _day(noteDay!),
      'd': _day(day),
      if (cycleStart != null) 'cs': _day(cycleStart!),
      if (phaseStarts != null) 'pb': [for (final p in phaseStarts!) p.encode()],
      if (knownUntil != null) 'pv': _day(knownUntil!),
      if (forecasts != null) 'fc': [for (final f in forecasts!) f.encode()],
      if (helps != null) 'h': [for (final h in helps!) h.name],
      if (part != null) 'cp': part!.name,
      if (partStarts != null) 'cb': [for (final p in partStarts!) p.encode()],
      if (noEstimate) 'q': 1,
      if (about != null) 'am': AboutLine.write(about!),
    };
  }

  /// Reads a snapshot. A field this version cannot read is treated as not
  /// shared, so one odd value never costs the rest of the dashboard. Versions
  /// before 3.2 also sent `dl`, the days a period was late. It is not read.
  static PartnerSnapshot fromJson(Map<String, dynamic> j) {
    T? read<T>(String k) => j[k] is T ? j[k] as T : null;
    DateTime? d(String k) => DateTime.tryParse(read<String>(k) ?? '');
    List<T>? list<T>(String k, T? Function(Object?) decode) =>
        j[k] is List ? [for (final v in j[k] as List) ?decode(v)] : null;
    DateTime ms(String k) {
      final v = read<num>(k);
      if (v == null) throw FormatException('Missing time', k);
      return DateTime.fromMillisecondsSinceEpoch(
        v.toInt(),
        isUtc: true,
      ).toLocal();
    }

    return PartnerSnapshot(
      createdAt: ms('c'),
      expiresAt: ms('x'),
      ownerName: read('n'),
      phase: read('ph'),
      cycleDay: read<num>('cd')?.toInt(),
      nextPeriod: d('np'),
      nextPeriodEarliest: d('ne'),
      nextPeriodLatest: d('nl'),
      periods: list('hp', SharedPeriod.decode),
      fertileStart: d('fs'),
      fertileEnd: d('fe'),
      ovulation: d('ov'),
      pmsStart: d('ps'),
      pmsEnd: d('pe'),
      mood: read('m'),
      symptoms: list('s', (v) => v is String ? v : null),
      painLevel: read<num>('p')?.toInt(),
      supportTip: read('t'),
      note: read('no'),
      noteDay: d('nd'),
      day: d('d'),
      cycleStart: d('cs'),
      phaseStarts: list('pb', PhaseStart.decode),
      knownUntil: d('pv'),
      forecasts: list('fc', SharedPeriod.decode),
      helps: list('h', HelpIdea.fromId),
      part: PartnerPart.fromId(j['cp']),
      partStarts: list('cb', PartStart.decode),
      noEstimate: j['q'] == 1,
      about: switch (AboutLine.read(j['am'])) {
        final lines when lines.isNotEmpty => lines,
        _ => null,
      },
    );
  }
}

/// Why a pasted code was rejected. Each one gets its own message, because "it
/// didn't work" gives the partner nothing to do about it.
enum ShareCodeError {
  /// Not a CycleCare code at all, or cut short.
  malformed,

  /// Looks right but the checksum disagrees: a typo or a missing character.
  checksum,

  /// Valid, but past its expiry.
  expired,
}

class ShareCodeException implements Exception {
  const ShareCodeException(this.error);
  final ShareCodeError error;

  String get message => switch (error) {
    ShareCodeError.malformed =>
      "That doesn't look like a CycleCare code. Check you copied all of it.",
    ShareCodeError.checksum =>
      'Part of this code is wrong or missing. Ask for it to be sent again, '
          'or copy and paste rather than typing it.',
    ShareCodeError.expired => 'This code has expired. Ask for a new one.',
  };

  @override
  String toString() => 'ShareCodeException($error)';
}

String _check(String payload) =>
    sha256.convert(utf8.encode(payload)).toString().substring(0, 8);

/// Encodes a snapshot. Padding is stripped; [decodeShareCode] restores it.
String encodeShareCode(PartnerSnapshot snapshot) {
  final payload = base64Url
      .encode(utf8.encode(jsonEncode(snapshot.toJson())))
      .replaceAll('=', '');
  return '$_prefix-$payload-${_check(payload)}';
}

/// Decodes and validates a code. Throws [ShareCodeException].
///
/// Whitespace and line breaks are ignored, since messaging apps wrap long
/// strings and a pasted code often arrives in pieces.
PartnerSnapshot decodeShareCode(String input, {DateTime? now}) {
  final code = input.replaceAll(RegExp(r'\s'), '');
  // The payload is base64url, whose alphabet includes '-', so the code is
  // split at the first and last dash only. Splitting on every dash rejected
  // most real codes as malformed.
  final first = code.indexOf('-');
  final last = code.lastIndexOf('-');
  if (first < 0 || last <= first + 1 || code.substring(0, first) != _prefix) {
    throw const ShareCodeException(ShareCodeError.malformed);
  }
  final payload = code.substring(first + 1, last);
  if (code.substring(last + 1).toLowerCase() != _check(payload)) {
    throw const ShareCodeException(ShareCodeError.checksum);
  }

  final PartnerSnapshot snapshot;
  try {
    final padded = payload.padRight((payload.length + 3) ~/ 4 * 4, '=');
    final json = jsonDecode(utf8.decode(base64Url.decode(padded)));
    snapshot = PartnerSnapshot.fromJson(json as Map<String, dynamic>);
  } catch (_) {
    throw const ShareCodeException(ShareCodeError.malformed);
  }

  if (snapshot.isExpiredAt(now ?? DateTime.now())) {
    throw const ShareCodeException(ShareCodeError.expired);
  }
  return snapshot;
}
