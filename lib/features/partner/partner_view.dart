import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/theme/cyclecare_theme.dart';
import '../../core/utils/calendar_day.dart';
import '../../widgets/widgets.dart';
import '../education/education_screen.dart';
import '../tracking/domain/cycle_models.dart';
import 'domain/partner_day.dart';
import 'domain/partner_help.dart';
import 'domain/partner_share_code.dart';
import 'partner_kit.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Partner "Today"
//
// What the partner sees, built from a PartnerSnapshot and nothing else. The
// owner's preview, a one-off code and a live link all render this one widget,
// so the preview and the real thing cannot differ.
//
// Fields that were not shared are simply not drawn. There is no "hidden"
// placeholder: a row of locks would tell the partner exactly which things they
// are not being told, which is its own disclosure.
// ─────────────────────────────────────────────────────────────────────────────

class PartnerTodayView extends StatelessWidget {
  const PartnerTodayView({
    super.key,
    required this.snapshot,
    required this.today,
    this.updatedAt,
    this.live = false,
  });

  final PartnerSnapshot snapshot;
  final DateTime today;

  /// When a live update reached the server; the snapshot's own time otherwise.
  final DateTime? updatedAt;

  /// A live link, which updates on its own, rather than a one-off code.
  final bool live;

  @override
  Widget build(BuildContext context) {
    final s = snapshot;
    final day = PartnerDay.of(s, today);
    final name = s.ownerName ?? 'Your partner';
    final outlook = PartnerPeriodOutlook.of(s, today);
    final felt =
        day.isSnapshotDay &&
        (s.mood != null || s.symptoms != null || s.painLevel != null);
    final tips = s.supportTip != null;
    final windows = _windows(context);
    final sections = <Widget>[
      if (outlook != null) _PeriodCard(outlook: outlook),
      if (felt) _FeelingsCard(snapshot: s, name: name),
      if (tips || (s.helps?.isNotEmpty ?? false))
        _HelpCard(
          picks: s.helps ?? const [],
          tips: tips ? partnerTipsFor(day.phase) : const [],
          name: name,
        ),
      if (s.note != null) _NoteCard(name: name, note: s.note!, day: s.noteDay),
      if (windows.isNotEmpty)
        PartnerGroup(title: 'Estimated days', children: windows),
      if (s.periods?.isNotEmpty ?? false) _HistoryCard(periods: s.periods!),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PartnerHero(snapshot: s, day: day),
        for (final section in sections) ...[
          const SizedBox(height: AppSpacing.md),
          section,
        ],
        const SizedBox(height: AppSpacing.lg),
        PartnerText.muted(
          live
              ? 'Updated ${partnerWhen(updatedAt ?? s.createdAt, DateTime.now())}'
              : 'Shared ${partnerWhen(s.createdAt, DateTime.now())}. '
                    'This is a one-off and does not update.',
          size: 13,
          align: TextAlign.center,
        ),
      ],
    );
  }

  List<Widget> _windows(BuildContext context) {
    final s = snapshot;
    final phases = PhaseColors.of(context);
    final f = DateFormat('d MMM');
    // A window that is over says nothing about today.
    bool ahead(DateTime? end) =>
        end != null && calendarDaysBetween(today, end) >= 0;
    ListRow row(IconData icon, PhaseSwatch swatch, String title, String text) =>
        ListRow(
          icon: icon,
          iconColor: swatch.text,
          iconBackground: swatch.surface,
          title: title,
          subtitle: text,
          showDivider: false,
        );
    return [
      if (s.fertileStart != null && ahead(s.fertileEnd))
        row(
          AppIcons.fertile,
          phases.fertile,
          'Fertile window',
          '${f.format(s.fertileStart!)} to ${f.format(s.fertileEnd!)}. '
              'Not reliable for contraception.',
        ),
      if (ahead(s.ovulation))
        row(
          AppIcons.ovulation,
          phases.ovulation,
          'Ovulation',
          'Around ${f.format(s.ovulation!)}',
        ),
      if (s.pmsStart != null && ahead(s.pmsEnd))
        row(
          AppIcons.pms,
          phases.luteal(),
          'Days before the period',
          '${f.format(s.pmsStart!)} to ${f.format(s.pmsEnd!)}. '
              'Some people have PMS then.',
        ),
    ];
  }
}

/// Whose cycle, which phase, which day, and what the phase is.
class PartnerHero extends StatelessWidget {
  const PartnerHero({
    super.key,
    required this.snapshot,
    required this.day,
    this.compact = false,
  });

  final PartnerSnapshot snapshot;
  final PartnerDay day;

  /// The miniature on the choose screen: no explanation of the phase.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final phase = day.phase;
    final swatch = PhaseColors.of(
      context,
    ).phase(phase ?? CyclePhase.follicular);
    final ink = HeroInk.of(context);
    final radius = BorderRadius.circular(
      compact ? AppRadii.card : AppRadii.hero,
    );
    final cycleDay = day.cycleDay == null ? null : 'Cycle day ${day.cycleDay}';
    final title = phase != null
        ? phase == CyclePhase.menstrual
              ? 'Period'
              : '${phase.label} phase'
        : day.waiting
        ? 'Waiting for an update'
        : cycleDay ?? 'Shared with you';
    final basis = phase == null && cycleDay == null
        ? null
        : day.isSnapshotDay
        ? (phase == null ? null : 'Estimated')
        : 'Estimated from ${DateFormat('d MMM').format(snapshot.day)}';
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
          borderRadius: radius,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: swatch.hero,
          ),
        ),
        child: Padding(
          padding: EdgeInsets.all(compact ? AppSpacing.lg : AppSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (snapshot.ownerName case final name?) ...[
                line(name, 14, strong: true),
                const SizedBox(height: AppSpacing.xs),
              ],
              Text(
                title,
                style: AppTextStyles.heading(
                  fontSize: compact ? 24 : 32,
                ).copyWith(color: ink.primary),
              ),
              if (phase != null && cycleDay != null) line(cycleDay, 16),
              if (basis != null) line(basis, 13),
              if (!compact && (phase != null || day.waiting)) ...[
                const SizedBox(height: AppSpacing.md),
                line(
                  phase != null
                      ? phaseMeaningFor(phase)
                      : 'It has been too long since the last update to say '
                            'where the cycle is.',
                  15,
                ),
              ],
            ],
          ),
        ),
      ),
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

  static List<(IconData, String)> lines(PartnerSnapshot s, DateTime today) => [
    if (PartnerPeriodOutlook.of(s, today) case final o?)
      (AppIcons.period, 'Next period: ${o.dates}'),
    if (s.mood != null) (AppIcons.moodCalm, 'Mood: ${s.mood}'),
    if (s.symptoms != null)
      (AppIcons.symptoms, 'Symptoms: ${s.symptoms!.join(', ')}'),
    if (s.painLevel != null) (AppIcons.pain, 'Pain: ${s.painLevel} out of 10'),
    if (s.helps != null)
      (AppIcons.cuddle, 'Helps: ${s.helps!.map((h) => h.label).join(', ')}'),
    if (s.supportTip != null) (AppIcons.lightbulb, 'Ideas for support'),
    if (s.note != null) (AppIcons.quote, s.note!),
    if (s.fertileStart != null) (AppIcons.fertile, 'Fertile-window estimate'),
    if (s.ovulation != null) (AppIcons.ovulation, 'Ovulation estimate'),
    if (s.pmsStart != null) (AppIcons.pms, 'PMS-window estimate'),
    if (s.periods?.isNotEmpty ?? false)
      (AppIcons.calendarRange, 'Recorded periods: ${s.periods!.length}'),
  ];

  @override
  Widget build(BuildContext context) {
    final rows = lines(snapshot, today);
    final day = PartnerDay.of(snapshot, today);
    final empty = rows.isEmpty && day.phase == null && day.cycleDay == null;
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
              PartnerHero(snapshot: snapshot, day: day, compact: true),
            for (final (icon, text) in rows)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.xs,
                  AppSpacing.sm,
                  AppSpacing.xs,
                  0,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Icon(icon, size: 16, color: context.mutedColor),
                    ),
                    const SizedBox(width: AppSpacing.sm),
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

class _PeriodCard extends StatelessWidget {
  const _PeriodCard({required this.outlook});
  final PartnerPeriodOutlook outlook;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PartnerTile(
            icon: AppIcons.period,
            swatch: PhaseColors.of(context).period,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const PartnerText.muted('Next period', size: 13),
                Text(
                  outlook.headline,
                  style: AppTextStyles.heading(
                    fontSize: 22,
                  ).copyWith(color: context.inkColor),
                ),
                PartnerText(outlook.dates),
                PartnerText.muted(outlook.detail, size: 13),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// What they logged today. Never shown on a later day.
class _FeelingsCard extends StatelessWidget {
  const _FeelingsCard({required this.snapshot, required this.name});
  final PartnerSnapshot snapshot;
  final String name;

  @override
  Widget build(BuildContext context) {
    final s = snapshot;
    return PartnerGroup(
      title: 'How they feel today',
      children: [
        for (final (icon, label, value) in [
          if (s.mood != null) (AppIcons.moodCalm, 'Mood', s.mood!),
          if (s.symptoms != null)
            (AppIcons.symptoms, 'Symptoms', s.symptoms!.join(', ')),
          if (s.painLevel != null)
            (AppIcons.pain, 'Pain', '${s.painLevel} out of 10'),
        ])
          ListRow(
            icon: icon,
            title: value,
            subtitle: label,
            showDivider: false,
          ),
      ],
    );
  }
}

/// The owner's own picks, then general ideas with where they come from.
class _HelpCard extends StatelessWidget {
  const _HelpCard({required this.picks, required this.tips, required this.name});
  final List<HelpIdea> picks;
  final List<PartnerTip> tips;
  final String name;

  @override
  Widget build(BuildContext context) {
    final accent = context.accent;
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: const PartnerText('What would help', size: 17, strong: true),
          ),
          if (picks.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            PartnerText.muted('$name chose', size: 13),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final pick in picks)
                  DecoratedBox(
                    decoration: ShapeDecoration(
                      shape: const StadiumBorder(),
                      color: accent.surface,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                        vertical: AppSpacing.sm,
                      ),
                      child: Text(
                        pick.label,
                        style: AppTextStyles.body(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ).copyWith(color: accent.text),
                      ),
                    ),
                  ),
              ],
            ),
          ],
          if (tips.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            if (picks.isNotEmpty)
              const PartnerText.muted('General ideas', size: 13),
            for (final tip in tips) _TipRow(tip: tip),
          ],
        ],
      ),
    );
  }
}

class _TipRow extends StatelessWidget {
  const _TipRow({required this.tip});
  final PartnerTip tip;

  @override
  Widget build(BuildContext context) {
    final article = articleById(tip.articleId);
    final text = Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PartnerText(tip.text),
          if (article != null)
            Text(
              'Read: ${article.title}',
              style: AppTextStyles.body(
                fontSize: 13,
                height: 1.45,
                fontWeight: FontWeight.w600,
              ).copyWith(color: context.accent.text),
            ),
        ],
      ),
    );
    if (article == null) return text;
    return Pressable(
      onTap: () => openPartnerArticle(context, article),
      borderRadius: BorderRadius.circular(AppRadii.compact),
      child: SizedBox(width: double.infinity, child: text),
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

/// The only thing here a person wrote.
class _NoteCard extends StatelessWidget {
  const _NoteCard({required this.name, required this.note, this.day});
  final String name;
  final String note;
  final DateTime? day;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: AppCard(
      emphasis: CardEmphasis.tinted,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PartnerText.muted(
            [
              'From $name',
              if (day != null) DateFormat('d MMM').format(day!),
            ].join(', '),
            size: 13,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            note,
            style: AppTextStyles.heading(
              fontSize: 20,
              height: 1.3,
            ).copyWith(color: context.inkColor),
          ),
        ],
      ),
    ),
  );
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({required this.periods});
  final List<SharedPeriod> periods;

  @override
  Widget build(BuildContext context) {
    final f = DateFormat('d MMM');
    final swatch = PhaseColors.of(context).period;
    return PartnerGroup(
      title: 'Recorded periods',
      children: [
        for (final p in periods)
          ListRow(
            icon: AppIcons.flow,
            iconColor: swatch.text,
            iconBackground: swatch.surface,
            title: p.end == null
                ? 'Started ${f.format(p.start)}'
                : '${f.format(p.start)} to ${f.format(p.end!)}',
            subtitle: switch (p.end) {
              null => 'No end logged',
              final end => switch (calendarDaysBetween(p.start, end) + 1) {
                1 => '1 day',
                final n => '$n days',
              },
            },
            showDivider: false,
          ),
      ],
    );
  }
}
