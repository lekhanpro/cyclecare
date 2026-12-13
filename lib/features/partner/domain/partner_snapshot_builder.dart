import '../../tracking/domain/cycle_models.dart';
import '../application/partner_sharing_controller.dart';
import 'partner_share_code.dart';
import 'partner_share_settings.dart';

// Builds what the partner will see from the owner's data and switches.
//
// This one function feeds the live "what your partner sees" preview, the
// one-off share code and every live upload, so the preview cannot drift from
// what is actually sent. Only fields whose switch is on are ever read.

/// How long a code stays valid.
const shareCodeLifetime = Duration(days: 7);

/// Most recorded periods a snapshot carries, whatever the window.
const int maxSharedPeriods = 6;

PartnerSnapshot buildPartnerSnapshot({
  required CyclePrediction? prediction,
  required DailyLog? todayLog,
  required PartnerSharingOptions options,
  required String ownerName,
  required DateTime now,
  List<CycleEvent> periods = const [],
  PartnerHistoryWindow historyWindow = PartnerHistoryWindow.todayOnly,
}) {
  final p = prediction;
  final log = todayLog;
  final note = options.note.trim();
  final range = p == null ? null : partnerPeriodRange(p);

  return PartnerSnapshot(
    createdAt: now,
    expiresAt: now.add(shareCodeLifetime),
    ownerName: ownerName.trim().isEmpty ? null : ownerName.trim(),
    phase: options.sharePhase && p != null ? p.currentPhase.label : null,
    cycleDay: options.sharePhase && p != null ? p.cycleDay : null,
    nextPeriod: options.shareNextPeriod && p != null ? p.nextPeriodStart : null,
    daysLate: options.shareNextPeriod && p != null && p.isLate
        ? p.daysLate
        : null,
    nextPeriodEarliest: options.shareNextPeriod && range != null
        ? range.$1
        : null,
    nextPeriodLatest: options.shareNextPeriod && range != null
        ? range.$2
        : null,
    periods: options.shareHistory
        ? sharedPeriodsWithin(periods, historyWindow, now)
        : null,
    fertileStart: options.shareFertileWindow && p != null
        ? p.fertileWindowStart
        : null,
    fertileEnd: options.shareFertileWindow && p != null
        ? p.fertileWindowEnd
        : null,
    ovulation: options.shareOvulation && p != null ? p.ovulationDate : null,
    pmsStart: options.sharePms && p != null ? p.pmsWindowStart : null,
    pmsEnd: options.sharePms && p != null ? p.pmsWindowEnd : null,
    // Every mood of the day travels in the one existing mood field, so the
    // share switch, the wire format and older partner apps are unchanged.
    mood: options.shareMood && log != null && log.moods.isNotEmpty
        ? log.moods.join(', ')
        : null,
    symptoms: options.shareSymptoms && (log?.symptoms.isNotEmpty ?? false)
        ? log!.symptoms
        : null,
    painLevel: options.sharePain && log != null ? log.painLevel : null,
    supportTip: options.shareSupportTip && p != null
        ? supportTipFor(p.currentPhase)
        : null,
    note: note.isEmpty ? null : note,
  );
}

/// Recorded periods that start inside [window], newest first, capped at
/// [maxSharedPeriods]. Today-only shares none. Future-dated starts are never
/// shared (they are not records yet).
List<SharedPeriod> sharedPeriodsWithin(
  List<CycleEvent> periods,
  PartnerHistoryWindow window,
  DateTime now,
) {
  final cutoff = window.cutoff(now);
  if (cutoff == null) return const [];
  final today = DateTime(now.year, now.month, now.day);
  DateTime day(DateTime v) => DateTime(v.year, v.month, v.day);
  final chosen = [
    for (final e in periods)
      if (!day(e.startDate).isBefore(cutoff) &&
          !day(e.startDate).isAfter(today))
        SharedPeriod(
          day(e.startDate),
          e.endDate == null || day(e.endDate!).isAfter(today)
              ? null
              : day(e.endDate!),
        ),
  ]..sort((a, b) => b.start.compareTo(a.start));
  return chosen.take(maxSharedPeriods).toList();
}

/// The likely window around the estimated next period, in days either side.
///
/// Cycle lengths vary from cycle to cycle, so a partner is shown a range
/// rather than one date. The spread is the person's own recorded variation
/// (one standard deviation, rounded) held between 1 and 5 days; with fewer
/// than three tracked cycles there is too little history to measure, so a
/// 3-day spread is used and labelled an estimate like every other date.
(DateTime, DateTime) partnerPeriodRange(CyclePrediction p) {
  final spread = partnerRangeSpread(p.cyclesTracked, p.cycleLengthVariation);
  final centre = DateTime(
    p.nextPeriodStart.year,
    p.nextPeriodStart.month,
    p.nextPeriodStart.day,
  );
  return (
    centre.subtract(Duration(days: spread)),
    centre.add(Duration(days: spread)),
  );
}

/// Days either side of the estimate: see [partnerPeriodRange].
int partnerRangeSpread(int cyclesTracked, double variation) =>
    cyclesTracked < 3 ? 3 : variation.round().clamp(1, 5);

/// One line of practical, non-clinical guidance for a partner.
///
/// Framed as what tends to help rather than instructions, and kept mild: nobody
/// wants an app telling their partner how to manage them.
String supportTipFor(CyclePhase phase) => switch (phase) {
  CyclePhase.menstrual =>
    'Energy is usually lowest now. Warmth, food, and a lighter schedule '
        'tend to help more than anything else.',
  CyclePhase.follicular =>
    'Energy is usually climbing in this stretch — a good window for plans '
        'and bigger things.',
  CyclePhase.ovulation =>
    'Energy and mood are often at their highest around now.',
  CyclePhase.luteal =>
    'The days before a period can bring lower energy and a shorter fuse. '
        'Patience and an early night both go a long way.',
};

/// What a phase may mean, for someone who has not tracked a cycle. "May" and
/// "often" on purpose: experiences differ a lot between people and cycles.
String phaseMeaningFor(CyclePhase phase) => switch (phase) {
  CyclePhase.menstrual =>
    'The period. Some people have cramps, tiredness or lower energy; '
        'others feel much as usual.',
  CyclePhase.follicular =>
    'The days after a period. Energy and mood often lift as hormone '
        'levels rise.',
  CyclePhase.ovulation =>
    'Around the estimated release of an egg. Many people feel at their '
        'most energetic.',
  CyclePhase.luteal =>
    'The second half of the cycle. Some people notice tiredness, '
        'tenderness or mood changes, especially in the last days.',
};

/// A few supportive ideas per phase for the partner's Today view. Offers, not
/// instructions — the best support is asking what would help.
List<String> partnerTipsFor(CyclePhase phase) => switch (phase) {
  CyclePhase.menstrual => const [
    'Ask what would help today rather than guessing.',
    'A warm drink, a heat pad or a quiet evening can be welcome.',
    'Take on an extra chore or two without being asked.',
  ],
  CyclePhase.follicular => const [
    'A good time to suggest plans or try something new together.',
    'Share in the extra energy, but follow their lead.',
  ],
  CyclePhase.ovulation => const [
    'Energy is often high: a walk, a workout or a night out may suit.',
    'If you are planning or avoiding pregnancy, talk about it together — '
        'this estimate is not contraception.',
  ],
  CyclePhase.luteal => const [
    'Patience goes a long way if moods run shorter.',
    'Keep snacks, comfort and early nights on offer.',
    'Check in kindly; don’t put feelings down to hormones.',
  ],
};
