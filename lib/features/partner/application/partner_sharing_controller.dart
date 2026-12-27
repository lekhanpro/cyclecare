import '../domain/partner_about.dart';
import '../domain/partner_help.dart';
import '../domain/partner_share_settings.dart';

/// Which fields the user has agreed to include in a partner summary.
///
/// Every flag defaults to **false**. Cycle and fertility data is used to
/// pressure and monitor people, so the safe default is to share nothing and
/// make each addition a deliberate choice. An opt-out design would leak
/// fertility windows to anyone who tapped Share without reading.
class PartnerSharingOptions {
  const PartnerSharingOptions({
    this.sharePhase = false,
    this.shareNextPeriod = false,
    this.shareMood = false,
    this.shareSymptoms = false,
    this.shareFertileWindow = false,
    this.shareSupportTip = false,
    this.shareOvulation = false,
    this.sharePms = false,
    this.sharePain = false,
    this.shareHistory = false,
    this.note = '',
    this.noteAt,
    this.helps = const {},
    this.about = const {},
  });

  /// The low-level switches for [settings]: everything off unless set up,
  /// consented and not paused.
  factory PartnerSharingOptions.fromSettings(PartnerShareSettings settings) {
    bool on(PartnerCategory c) => settings.shares(c);
    return PartnerSharingOptions(
      sharePhase: on(PartnerCategory.phase),
      shareNextPeriod: on(PartnerCategory.periodEstimate),
      shareMood: on(PartnerCategory.mood),
      shareSymptoms: on(PartnerCategory.symptoms),
      shareFertileWindow: on(PartnerCategory.fertileWindow),
      shareSupportTip: on(PartnerCategory.tips),
      shareOvulation: on(PartnerCategory.ovulation),
      sharePms: on(PartnerCategory.pms),
      sharePain: on(PartnerCategory.pain),
      shareHistory: on(PartnerCategory.history),
      note: on(PartnerCategory.note) ? settings.note : '',
      noteAt: settings.noteAt,
      helps: on(PartnerCategory.help) ? settings.helps : const {},
      about: on(PartnerCategory.about) ? settings.about : const {},
    );
  }

  /// Current phase and cycle day.
  final bool sharePhase;

  /// Days until the next expected period.
  final bool shareNextPeriod;

  final bool shareMood;
  final bool shareSymptoms;

  /// Off by default and deliberately separate from [sharePhase]: fertility
  /// timing is the most sensitive field here.
  final bool shareFertileWindow;

  /// A short, non-clinical note on what tends to help in the current phase.
  final bool shareSupportTip;

  /// Fertility timing, so off by default like [shareFertileWindow].
  final bool shareOvulation;

  final bool sharePms;

  /// Today's logged pain level, 0–10.
  final bool sharePain;

  /// Recorded periods inside the owner's history window.
  final bool shareHistory;

  /// A line from the owner, sent as written. Empty means none.
  final String note;

  /// When [note] was written.
  final DateTime? noteAt;

  /// What the owner says helps them. Empty means not shared.
  final Set<HelpIdea> helps;

  /// Small things the owner wrote. Empty means not shared.
  final Map<AboutLine, String> about;

  PartnerSharingOptions copyWith({
    bool? sharePhase,
    bool? shareNextPeriod,
    bool? shareMood,
    bool? shareSymptoms,
    bool? shareFertileWindow,
    bool? shareSupportTip,
    bool? shareOvulation,
    bool? sharePms,
    bool? sharePain,
    bool? shareHistory,
    String? note,
    DateTime? noteAt,
    Set<HelpIdea>? helps,
    Map<AboutLine, String>? about,
  }) {
    return PartnerSharingOptions(
      sharePhase: sharePhase ?? this.sharePhase,
      shareNextPeriod: shareNextPeriod ?? this.shareNextPeriod,
      shareMood: shareMood ?? this.shareMood,
      shareSymptoms: shareSymptoms ?? this.shareSymptoms,
      shareFertileWindow: shareFertileWindow ?? this.shareFertileWindow,
      shareSupportTip: shareSupportTip ?? this.shareSupportTip,
      shareOvulation: shareOvulation ?? this.shareOvulation,
      sharePms: sharePms ?? this.sharePms,
      sharePain: sharePain ?? this.sharePain,
      shareHistory: shareHistory ?? this.shareHistory,
      note: note ?? this.note,
      noteAt: noteAt ?? this.noteAt,
      helps: helps ?? this.helps,
      about: about ?? this.about,
    );
  }
}
