import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/theme/cyclecare_theme.dart';
import '../../core/utils/calendar_day.dart';
import '../../widgets/widgets.dart';
import '../education/education_screen.dart';
import 'domain/partner_day.dart';
import 'domain/partner_share_code.dart';
import 'partner_calendar.dart';
import 'partner_kit.dart';

// What the owner sees of their partner's page while they choose, and the reading of
// the shared dates that both sides use. The page itself is `partner_today.dart`.

/// Whose cycle, which phase and which day, small: the owner's preview while they
/// choose. The dashboard itself draws a [PartnerRing].
class PartnerHero extends StatelessWidget {
  const PartnerHero({super.key, required this.snapshot, required this.day});

  final PartnerSnapshot snapshot;
  final PartnerDay day;

  @override
  Widget build(BuildContext context) {
    final swatch = PhaseColors.of(context).phase(day.colours);
    final ink = HeroInk.of(context);
    final words = PartnerCycleWords.of(snapshot, day);
    Text line(String text, double size, {bool strong = false}) => Text(
      text,
      style: AppTextStyles.body(
        fontSize: size,
        height: 1.45,
        fontWeight: strong ? FontWeight.w600 : FontWeight.w400,
      ).copyWith(color: ink.primary),
    );
    return MergeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadii.card),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: swatch.hero,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (snapshot.ownerName case final name?) ...[
                line(name, 14, strong: true),
                const SizedBox(height: AppSpacing.xs),
              ],
              Text(
                words.title,
                style: AppTextStyles.heading(
                  fontSize: 24,
                ).copyWith(color: ink.primary),
              ),
              if (words.day != null) line(words.day!, 16),
              if (words.basis != null) line(words.basis!, 13),
            ],
          ),
        ),
      ),
    );
  }
}

/// Where the cycle is, in the words the ring and the preview share.
class PartnerCycleWords {
  const PartnerCycleWords._(this.title, this.day, this.basis);

  factory PartnerCycleWords.of(PartnerSnapshot snapshot, PartnerDay day) {
    final named = day.phase != null || day.part != null;
    final cycleDay = day.cycleDay == null ? null : 'Cycle day ${day.cycleDay}';
    return PartnerCycleWords._(
      day.title ?? 'Shared with you',
      named ? cycleDay : null,
      !named && cycleDay == null
          ? null
          : day.isSnapshotDay
          ? (named ? 'Estimated' : null)
          : 'Estimated from ${DateFormat('d MMM').format(snapshot.day)}',
    );
  }

  final String title;
  final String? day;
  final String? basis;
}

/// The turn of the dial, only from the dates that are shared.
abstract final class PartnerRing {
  /// Stretches of a cycle from 0 to 1, or null where it cannot be drawn from what
  /// is shared.
  static ({double at, List<(double, double, SharedEventKind, bool)> spans})?
  layout(PartnerSnapshot s, PartnerDay day, DateTime today) {
    final cycleDay = day.cycleDay;
    final next = s.nextPeriodLatest ?? s.nextPeriod;
    if (cycleDay == null || next == null) return null;
    final start = addCalendarDays(today, 1 - cycleDay);
    final length = calendarDaysBetween(start, next) + 1;
    if (length < cycleDay || length < 15) return null;
    double at(DateTime date) => calendarDaysBetween(start, date) / length;
    return (
      at: (cycleDay - 0.5) / length,
      spans: [
        for (final e in partnerEvents(s))
          if (calendarDaysBetween(start, e.end) >= 0 &&
              calendarDaysBetween(start, e.start) < length)
            (
              at(e.start).clamp(0.0, 1.0),
              (at(e.end) + 1 / length).clamp(0.0, 1.0),
              e.kind,
              e.estimated,
            ),
      ],
    );
  }
}

/// A small, live copy of the partner's Today for the choose screen: the real
/// hero, then one line for each thing that would be sent.
class PartnerMiniPreview extends StatelessWidget {
  const PartnerMiniPreview({
    super.key,
    required this.snapshot,
    required this.today,
  });
  final PartnerSnapshot snapshot;
  final DateTime today;

  static List<(String, String)> lines(PartnerSnapshot s, DateTime today) => [
    if (PartnerPeriodOutlook.of(s, today) case final o?)
      ('period_coming', 'Next period: ${o.dates}'),
    if (s.mood != null) ('mood', 'Mood: ${s.mood}'),
    if (s.symptoms != null) ('symptoms', 'Symptoms: ${s.symptoms!.join(', ')}'),
    if (s.painLevel != null) ('pain_diary', 'Pain: ${s.painLevel} out of 10'),
    if (s.helps != null)
      ('comfort', 'Helps: ${s.helps!.map((h) => h.label).join(', ')}'),
    if (s.supportTip != null) ('library', 'Ideas for support'),
    if (s.about case final about?)
      (
        'care_other',
        'About you: ${[for (final line in about.keys) line.label].join(', ')}',
      ),
    if (s.note != null) ('a_message', s.note!),
    if (s.fertileStart != null) ('fertile_window', 'Fertile-window estimate'),
    if (s.ovulation != null) ('phase_ovulation', 'Ovulation estimate'),
    if (s.pmsStart != null) ('premenstrual_days', 'PMS-window estimate'),
    if (s.periods?.isNotEmpty ?? false)
      ('goal_track_cycle', 'Recorded periods: ${s.periods!.length}'),
  ];

  @override
  Widget build(BuildContext context) {
    final rows = lines(snapshot, today);
    final day = PartnerDay.of(snapshot, today);
    final empty = rows.isEmpty && day.title == null;
    return Semantics(
      container: true,
      label: 'Preview of what they would see',
      child: AppCard(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (empty)
              const Padding(
                padding: EdgeInsets.all(AppSpacing.sm),
                child: PartnerText.muted('Nothing to show yet.'),
              )
            else
              PartnerHero(snapshot: snapshot, day: day),
            for (final (symbol, text) in rows)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.xs,
                  AppSpacing.sm,
                  AppSpacing.xs,
                  0,
                ),
                child: Row(
                  children: [
                    AppSymbol(symbol, size: 28),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(child: PartnerText(text, size: 14)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

Article? articleById(String? id) {
  for (final article in kArticles) {
    if (article.id == id) return article;
  }
  return null;
}

void openPartnerArticle(BuildContext context, Article article) =>
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ArticleReaderScreen(article: article),
      ),
    );
