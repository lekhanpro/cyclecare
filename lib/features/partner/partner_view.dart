import 'dart:math' as math;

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
import 'partner_calendar.dart';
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
    this.onDay,
  });

  final PartnerSnapshot snapshot;
  final DateTime today;

  /// When a live update reached the server; the snapshot's own time otherwise.
  final DateTime? updatedAt;

  /// A live link, which updates on its own, rather than a one-off code.
  final bool live;

  /// Opens a day of the strip. Null in the owner's preview, where there is no
  /// calendar to open.
  final ValueChanged<DateTime>? onDay;

  @override
  Widget build(BuildContext context) {
    final s = snapshot;
    final day = PartnerDay.of(s, today);
    final name = s.ownerName ?? 'Your partner';
    final outlook = PartnerPeriodOutlook.of(s, today);
    final events = partnerEvents(s);
    final felt =
        day.isSnapshotDay &&
        (s.mood != null || s.symptoms != null || s.painLevel != null);
    final tips = s.supportTip == null
        ? const <PartnerTip>[]
        : partnerTipsFor(day.phase);
    final picks = s.helps ?? const <HelpIdea>[];
    final windows = _windows(context);
    final sections = <Widget>[
      if (s.note != null) _NoteCard(name: name, note: s.note!, day: s.noteDay),
      if (felt) _FeelingsCard(snapshot: s),
      if (outlook != null) _PeriodCard(outlook: outlook),
      if (day.phase case final phase?) _PhaseCard(phase: phase),
      // The first idea is the large line already.
      if (picks.isNotEmpty ? tips.isNotEmpty : tips.length > 1)
        _IdeasCard(tips: picks.isNotEmpty ? tips : tips.sublist(1)),
      if (windows.isNotEmpty)
        PartnerGroup(title: 'Estimated days', children: windows),
      if (s.periods?.isNotEmpty ?? false) _HistoryCard(periods: s.periods!),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (events.isNotEmpty) ...[
          IgnorePointer(
            ignoring: onDay == null,
            child: WeekStrip(
              today: today,
              selected: today,
              tapsOnly: true,
              statusFor: (date) => partnerDayStatus(events, date),
              onSelected: onDay ?? (_) {},
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        PartnerRing(snapshot: s, day: day, today: today),
        if (picks.isNotEmpty || tips.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.xl),
          _WhatHelps(picks: picks, tips: tips, name: name),
        ],
        const SizedBox(height: AppSpacing.md),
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

/// Whose cycle, which phase and which day, small: the owner's preview while they
/// choose. The dashboard itself draws a [PartnerRing].
class PartnerHero extends StatelessWidget {
  const PartnerHero({super.key, required this.snapshot, required this.day});

  final PartnerSnapshot snapshot;
  final PartnerDay day;

  @override
  Widget build(BuildContext context) {
    final phase = day.phase;
    final swatch = PhaseColors.of(
      context,
    ).phase(phase ?? CyclePhase.follicular);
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
    final phase = day.phase;
    final cycleDay = day.cycleDay == null ? null : 'Cycle day ${day.cycleDay}';
    return PartnerCycleWords._(
      phase != null
          ? phase == CyclePhase.menstrual
                ? 'Period'
                : '${phase.label} phase'
          : day.waiting
          ? 'Waiting for an update'
          : cycleDay ?? 'Shared with you',
      phase == null ? null : cycleDay,
      phase == null && cycleDay == null
          ? null
          : day.isSnapshotDay
          ? (phase == null ? null : 'Estimated')
          : 'Estimated from ${DateFormat('d MMM').format(snapshot.day)}',
    );
  }

  final String title;
  final String? day;
  final String? basis;
}

/// The cycle as a ring, like the owner's own Today.
///
/// It places a day only where the shared dates do. Without them it is a plain
/// ring: the partner cannot tell from it that something was left out.
class PartnerRing extends StatelessWidget {
  const PartnerRing({
    super.key,
    required this.snapshot,
    required this.day,
    required this.today,
  });

  final PartnerSnapshot snapshot;
  final PartnerDay day;
  final DateTime today;

  /// The ring as stretches of a cycle from 0 to 1, or null where it cannot be
  /// drawn from what is shared.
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

  @override
  Widget build(BuildContext context) {
    final words = PartnerCycleWords.of(snapshot, day);
    final phases = PhaseColors.of(context);
    final swatch = phases.phase(day.phase ?? CyclePhase.follicular);
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
    Text line(String text, double size, {Color? color, bool strong = false}) =>
        Text(
          text,
          textAlign: TextAlign.center,
          style: AppTextStyles.body(
            fontSize: size,
            height: 1.35,
            fontWeight: strong ? FontWeight.w600 : FontWeight.w400,
          ).copyWith(color: color ?? context.inkColor),
        );
    return MergeSemantics(
      child: Center(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final side = (256.0 * scale.clamp(1.0, 1.35)).clamp(
              0.0,
              constraints.maxWidth,
            );
            return CustomPaint(
              painter: _RingPainter(
                layout: layout(snapshot, day, today),
                track: context.lineColor,
                plain: swatch.fill,
                fill: context.cardColor,
                dot: context.inkColor,
                color: (kind) => switch (kind) {
                  SharedEventKind.period => phases.period.fill,
                  SharedEventKind.fertile => phases.fertile.fill,
                  SharedEventKind.ovulation => phases.ovulation.fill,
                  SharedEventKind.pms => phases.luteal().fill,
                },
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: side,
                  minWidth: side,
                  maxWidth: side,
                ),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: side * 0.17,
                    vertical: side * 0.18,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (snapshot.ownerName case final name?)
                        line(name, 15, strong: true),
                      const SizedBox(height: AppSpacing.xxs),
                      Text(
                        words.title,
                        textAlign: TextAlign.center,
                        style: AppTextStyles.heading(
                          fontSize: 24,
                          height: 1.2,
                        ).copyWith(color: context.inkColor),
                      ),
                      const SizedBox(height: AppSpacing.xxs),
                      if (words.day != null) line(words.day!, 15),
                      if (words.basis != null)
                        line(words.basis!, 13, color: context.mutedColor),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.layout,
    required this.track,
    required this.plain,
    required this.fill,
    required this.dot,
    required this.color,
  });

  final ({double at, List<(double, double, SharedEventKind, bool)> spans})?
  layout;
  final Color track;
  final Color plain;
  final Color fill;
  final Color dot;
  final Color Function(SharedEventKind kind) color;

  static const double _width = 16;

  @override
  void paint(Canvas canvas, Size size) {
    // Taller than wide once the words need it.
    final frame = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(_width / 2),
      Radius.circular(size.width / 2),
    );
    Paint stroke(Color c) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = _width
      ..strokeCap = StrokeCap.round
      ..color = c;
    canvas
      ..drawRRect(frame, Paint()..color = fill)
      ..drawRRect(frame, stroke(track));
    final layout = this.layout;
    if (layout == null || size.height > size.width * 1.02) {
      canvas.drawRRect(frame, stroke(plain.withValues(alpha: 0.45)));
      return;
    }
    final box = frame.outerRect;
    const top = -math.pi / 2;
    const turn = math.pi * 2;
    // Keeps the round ends of neighbours apart.
    final cap = _width / 2 / (box.width / 2);
    for (final (from, to, kind, estimated) in layout.spans) {
      final sweep = math.max((to - from) * turn - cap * 2, 0.001);
      canvas.drawArc(
        box,
        top + from * turn + cap,
        sweep,
        false,
        stroke(color(kind).withValues(alpha: estimated ? 0.55 : 1)),
      );
    }
    final angle = top + layout.at * turn;
    final at =
        box.center + Offset(math.cos(angle), math.sin(angle)) * (box.width / 2);
    canvas
      ..drawCircle(at, 12, Paint()..color = fill)
      ..drawCircle(at, 7, Paint()..color = dot);
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.layout != layout ||
      old.track != track ||
      old.plain != plain ||
      old.fill != fill ||
      old.dot != dot;
}

/// The one thing to take away: what would help, as the largest line. Their own
/// picks come first; a general idea stands in only when there are none.
class _WhatHelps extends StatelessWidget {
  const _WhatHelps({
    required this.picks,
    required this.tips,
    required this.name,
  });
  final List<HelpIdea> picks;
  final List<PartnerTip> tips;
  final String name;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Semantics(
        header: true,
        child: const PartnerText(
          'What would help',
          strong: true,
          align: TextAlign.center,
        ),
      ),
      const SizedBox(height: AppSpacing.xs),
      Text(
        picks.isNotEmpty ? picks.first.label : tips.first.text,
        textAlign: TextAlign.center,
        style: AppTextStyles.heading(
          fontSize: 32,
          height: 1.15,
        ).copyWith(color: context.inkColor),
      ),
      if (picks.isNotEmpty) ...[
        const SizedBox(height: AppSpacing.xs),
        PartnerText.muted('$name chose this', align: TextAlign.center),
        if (picks.length > 1) ...[
          const SizedBox(height: AppSpacing.md),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final pick in picks.skip(1))
                _Word(icon: helpIdeaIcon(pick), text: pick.label),
            ],
          ),
        ],
      ],
    ],
  );
}

/// An icon and a word in a pill that is read, not pressed.
class _Word extends StatelessWidget {
  const _Word({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final roles = AppTone.sage.of(context);
    return DecoratedBox(
      decoration: ShapeDecoration(
        shape: const StadiumBorder(),
        color: roles.surface,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.sm,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 17, color: roles.ink),
            const SizedBox(width: AppSpacing.xs + 2),
            Flexible(
              child: Text(
                text,
                style: AppTextStyles.body(
                  fontSize: 14,
                  height: 1.25,
                  fontWeight: FontWeight.w500,
                ).copyWith(color: context.inkColor),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PhaseCard extends StatelessWidget {
  const _PhaseCard({required this.phase});
  final CyclePhase phase;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.all(AppSpacing.lg),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: const PartnerText('These days', size: 17, strong: true),
        ),
        const SizedBox(height: AppSpacing.xs),
        PartnerText(phaseMeaningFor(phase)),
      ],
    ),
  );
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
              PartnerHero(snapshot: snapshot, day: day),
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
  const _FeelingsCard({required this.snapshot});
  final PartnerSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final s = snapshot;
    return PartnerGroup(
      title: 'How they feel today',
      children: [
        for (final (icon, tone, label, value) in [
          if (s.mood != null)
            (AppIcons.moodCalm, AppTone.peach, 'Mood', s.mood!),
          if (s.symptoms != null)
            (
              AppIcons.symptoms,
              AppTone.violet,
              'Symptoms',
              s.symptoms!.join(', '),
            ),
          if (s.painLevel != null)
            (AppIcons.pain, AppTone.clay, 'Pain', '${s.painLevel} out of 10'),
        ])
          ListRow(
            icon: icon,
            iconColor: tone.of(context).ink,
            iconBackground: tone.of(context).surface,
            title: value,
            subtitle: label,
            showDivider: false,
          ),
      ],
    );
  }
}

/// General ideas, each with where it comes from.
class _IdeasCard extends StatelessWidget {
  const _IdeasCard({required this.tips});
  final List<PartnerTip> tips;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.all(AppSpacing.lg),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: const PartnerText('General ideas', size: 17, strong: true),
        ),
        for (final tip in tips) _TipRow(tip: tip),
      ],
    ),
  );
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
