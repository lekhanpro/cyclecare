import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/theme/app_icons.dart';
import '../../core/theme/cyclecare_theme.dart';
import '../../widgets/widgets.dart';
import '../tracking/domain/cycle_models.dart';
import 'domain/partner_share_code.dart';
import 'domain/partner_snapshot_builder.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Partner "Today"
//
// What the partner sees, built from a PartnerSnapshot and nothing else. The
// owner's "what your partner sees" preview, a decoded one-off code and a live
// link all render this one widget, so the preview and the real thing cannot
// differ.
//
// Fields that were not shared are simply not drawn. There is no "hidden"
// placeholder: a row of greyed-out locks would tell the partner exactly which
// things they are not being told, which is its own disclosure.
//
// Every date is labelled an estimate, the next period is a range, and the
// partner tips are offers ("ask what would help"), never instructions or
// claims about how someone must feel.
// ─────────────────────────────────────────────────────────────────────────────

/// The partner's Today content, unscrolled, for use inside any page.
class PartnerTodayView extends StatelessWidget {
  const PartnerTodayView({
    super.key,
    required this.snapshot,
    this.banner,
    this.today,
    this.live = false,
  });

  final PartnerSnapshot snapshot;

  /// Shown above everything, e.g. "This is what your partner sees".
  final Widget? banner;

  /// Injected for tests; defaults to now.
  final DateTime? today;

  /// A live link (updates on its own) rather than a one-off snapshot.
  final bool live;

  bool get _hasAnything {
    final s = snapshot;
    return s.phase != null ||
        s.nextPeriod != null ||
        s.fertileStart != null ||
        s.ovulation != null ||
        s.pmsStart != null ||
        s.mood != null ||
        s.symptoms != null ||
        s.painLevel != null ||
        s.supportTip != null ||
        s.note != null ||
        (s.periods?.isNotEmpty ?? false);
  }

  @override
  Widget build(BuildContext context) {
    final now = today ?? DateTime.now();
    final s = snapshot;
    final name = s.ownerName ?? 'Your partner';
    final phase = s.phase == null ? null : CyclePhase.fromLabel(s.phase);
    final phases = PhaseColors.of(context);

    final windows = <Widget>[
      if (s.fertileStart != null && s.fertileEnd != null)
        _WindowRow(
          icon: AppIcons.fertile,
          swatch: phases.fertile,
          title: 'Fertile window',
          value: '${_d(s.fertileStart!)} – ${_d(s.fertileEnd!)}',
          detail: 'Estimated. Not reliable for contraception.',
        ),
      if (s.ovulation != null)
        _WindowRow(
          icon: AppIcons.ovulation,
          swatch: phases.ovulation,
          title: 'Estimated ovulation',
          value: _d(s.ovulation!),
        ),
      if (s.pmsStart != null && s.pmsEnd != null)
        _WindowRow(
          icon: AppIcons.pms,
          swatch: phases.luteal(),
          title: 'PMS window',
          value: '${_d(s.pmsStart!)} – ${_d(s.pmsEnd!)}',
          detail: 'Some people notice mood or energy changes around now.',
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (banner != null) ...[banner!, const SizedBox(height: AppSpacing.lg)],
        _Hero(name: name, phase: phase, cycleDay: s.cycleDay),
        const SizedBox(height: AppSpacing.md),
        if (!_hasAnything)
          const EmptyState(
            icon: AppIcons.privacy,
            title: 'Nothing shared yet',
            message:
                'Nothing has been switched on to share. When it is, it '
                'appears here.',
          )
        else ...[
          if (s.nextPeriod != null) ...[
            _PeriodCard(snapshot: s, now: now),
            const SizedBox(height: AppSpacing.md),
          ],
          if (s.note != null) ...[
            _NoteCard(name: name, note: s.note!),
            const SizedBox(height: AppSpacing.md),
          ],
          if (s.mood != null || s.symptoms != null || s.painLevel != null) ...[
            _TodayCard(snapshot: s, name: name),
            const SizedBox(height: AppSpacing.md),
          ],
          if (s.supportTip != null) ...[
            _TipsCard(phase: phase, fallback: s.supportTip!),
            const SizedBox(height: AppSpacing.md),
          ],
          if (windows.isNotEmpty) ...[
            GlassGroup(
              title: 'Estimated windows',
              dividerInset: AppSpacing.lg + 40 + AppSpacing.md,
              children: windows,
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          if (s.periods?.isNotEmpty ?? false) ...[
            _HistoryCard(periods: s.periods!),
            const SizedBox(height: AppSpacing.md),
          ],
        ],
        const SizedBox(height: AppSpacing.sm),
        _SharedByNotice(name: name, createdAt: s.createdAt, live: live),
      ],
    );
  }

  static String _d(DateTime d) => DateFormat('EEE d MMM').format(d);
}

/// The partner's Today as its own scrolling page body.
class PartnerDashboard extends StatelessWidget {
  const PartnerDashboard({
    super.key,
    required this.snapshot,
    this.banner,
    this.today,
    this.live = false,
  });

  final PartnerSnapshot snapshot;
  final Widget? banner;
  final DateTime? today;
  final bool live;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final gutter = AppLayout.pageGutterFor(constraints.maxWidth);
        return ListView(
          padding: EdgeInsets.fromLTRB(
            gutter,
            AppSpacing.md,
            gutter,
            AppSpacing.xxxl + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppLayout.maxContentWidth,
                ),
                child: PartnerTodayView(
                  snapshot: snapshot,
                  banner: banner,
                  today: today,
                  live: live,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Whose cycle, which phase, which day — and what that phase may mean.
class _Hero extends StatelessWidget {
  const _Hero({required this.name, this.phase, this.cycleDay});

  final String name;
  final CyclePhase? phase;
  final int? cycleDay;

  @override
  Widget build(BuildContext context) {
    final swatch = PhaseColors.of(
      context,
    ).phase(phase ?? CyclePhase.follicular);
    final ink = HeroInk.of(context);
    final radius = BorderRadius.circular(AppRadii.hero);
    return MergeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: [
            BoxShadow(
              color: swatch.hero.last.withValues(alpha: 0.28),
              blurRadius: 30,
              spreadRadius: -8,
              offset: const Offset(0, 14),
            ),
          ],
        ),
        child: ClipRSuperellipse(
          borderRadius: radius,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: swatch.hero,
              ),
            ),
            child: Stack(
              children: [
                // The lit glass sheen along the top of the hero.
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: radius,
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.center,
                        colors: [
                          Colors.white.withValues(alpha: 0.22),
                          Colors.white.withValues(alpha: 0),
                        ],
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.xl),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            phase == null
                                ? AppIcons.partnerPair
                                : _phaseIcon(phase!),
                            size: 18,
                            color: ink.secondary,
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Expanded(
                            child: Text(
                              name,
                              style: AppTextStyles.body(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ).copyWith(color: ink.secondary),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        phase == null
                            ? 'Cycle update'
                            : '${phase!.label} phase',
                        style: AppTextStyles.heading(
                          fontSize: 32,
                        ).copyWith(color: ink.primary),
                      ),
                      if (cycleDay != null) ...[
                        const SizedBox(height: AppSpacing.xxs),
                        Text(
                          'Cycle day $cycleDay',
                          style: AppTextStyles.body(
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                          ).copyWith(color: ink.secondary),
                        ),
                      ],
                      if (phase != null) ...[
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          phaseMeaningFor(phase!),
                          style: AppTextStyles.body(
                            fontSize: 15,
                            height: 1.45,
                          ).copyWith(color: ink.primary),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static IconData _phaseIcon(CyclePhase phase) => switch (phase) {
    CyclePhase.menstrual => AppIcons.period,
    CyclePhase.follicular => AppIcons.basics,
    CyclePhase.ovulation => AppIcons.ovulation,
    CyclePhase.luteal => AppIcons.luteal,
  };
}

/// The next period as a range, with the plain-language countdown.
class _PeriodCard extends StatelessWidget {
  const _PeriodCard({required this.snapshot, required this.now});

  final PartnerSnapshot snapshot;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final s = snapshot;
    final swatch = PhaseColors.of(context).period;
    final today = DateTime(now.year, now.month, now.day);
    int daysTo(DateTime d) =>
        DateTime(d.year, d.month, d.day).difference(today).inDays;
    final String headline;
    final String detail;
    if (s.daysLate != null) {
      headline =
          'About ${s.daysLate} ${s.daysLate == 1 ? 'day' : 'days'} '
          'later than expected';
      detail = 'Cycles vary, and a late estimate is common.';
    } else if (s.nextPeriodEarliest != null && s.nextPeriodLatest != null) {
      final a = daysTo(s.nextPeriodEarliest!);
      final b = daysTo(s.nextPeriodLatest!);
      headline = b <= 0
          ? 'Likely around now'
          : a <= 0
          ? 'Likely within $b ${b == 1 ? 'day' : 'days'}'
          : 'Likely in $a–$b days';
      detail =
          '${DateFormat('d MMM').format(s.nextPeriodEarliest!)} – '
          '${DateFormat('d MMM').format(s.nextPeriodLatest!)} · an estimate '
          'from past cycles';
    } else {
      final days = daysTo(s.nextPeriod!);
      headline = days <= 0
          ? 'Expected about now'
          : days == 1
          ? 'Expected tomorrow'
          : 'In about $days days';
      detail =
          'Around ${DateFormat('EEE d MMM').format(s.nextPeriod!)} · '
          'an estimate, not a certainty';
    }
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Row(
        children: [
          _Tile(icon: AppIcons.period, swatch: swatch),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Next period',
                  style: AppTextStyles.body(
                    fontSize: 13,
                  ).copyWith(color: context.mutedColor),
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  headline,
                  style: AppTextStyles.heading(
                    fontSize: 22,
                  ).copyWith(color: context.inkColor),
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  detail,
                  style: AppTextStyles.body(
                    fontSize: 13,
                    height: 1.4,
                  ).copyWith(color: context.mutedColor),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A line from the owner, quoted — the only thing here a person wrote.
class _NoteCard extends StatelessWidget {
  const _NoteCard({required this.name, required this.note});

  final String name;
  final String note;

  @override
  Widget build(BuildContext context) {
    final accent = context.accent;
    return AppCard(
      emphasis: CardEmphasis.tinted,
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(AppIcons.quote, size: 18, color: accent.text),
              const SizedBox(width: AppSpacing.xs),
              Text(
                'From $name',
                style: AppTextStyles.body(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ).copyWith(color: accent.text),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            note,
            style: AppTextStyles.heading(
              fontSize: 20,
              height: 1.3,
            ).copyWith(color: context.inkColor),
          ),
        ],
      ),
    );
  }
}

/// Today's shared observations. Labelled as from the update day: feelings
/// change, and nothing here says how someone must feel now.
class _TodayCard extends StatelessWidget {
  const _TodayCard({required this.snapshot, required this.name});

  final PartnerSnapshot snapshot;
  final String name;

  @override
  Widget build(BuildContext context) {
    final s = snapshot;
    final rows = <(IconData, String, String)>[
      if (s.mood != null) (AppIcons.moodCalm, 'Mood', s.mood!),
      if (s.symptoms != null)
        (AppIcons.symptoms, 'Symptoms', s.symptoms!.join(', ')),
      if (s.painLevel != null)
        (AppIcons.pain, 'Pain', '${s.painLevel} out of 10'),
    ];
    return GlassGroup(
      // ListRow has no gutter of its own; the group supplies it.
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      dividerInset: 56,
      title: 'How they logged today',
      subtitle: 'What $name noted on the update day',
      children: [
        for (final (icon, label, value) in rows)
          ListRow(
            icon: icon,
            title: label,
            showDivider: false,
            trailing: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 200),
              child: Text(
                value,
                textAlign: TextAlign.end,
                style: AppTextStyles.body(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ).copyWith(color: context.inkColor),
              ),
            ),
          ),
      ],
    );
  }
}

/// Ways to support, for the shared phase.
class _TipsCard extends StatelessWidget {
  const _TipsCard({required this.phase, required this.fallback});

  final CyclePhase? phase;
  final String fallback;

  @override
  Widget build(BuildContext context) {
    final tips = phase == null ? [fallback] : partnerTipsFor(phase!);
    final accent = context.accent;
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(AppIcons.cuddle, size: 18, color: accent.text),
              const SizedBox(width: AppSpacing.xs),
              Text(
                'Ways to support',
                style: AppTextStyles.body(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ).copyWith(color: context.inkColor),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          for (final tip in tips)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 7),
                    child: Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: accent.fill,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      tip,
                      style: AppTextStyles.body(
                        fontSize: 15,
                        height: 1.45,
                      ).copyWith(color: context.inkColor),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Everyone is different. Asking is always better than assuming.',
            style: AppTextStyles.body(
              fontSize: 12,
            ).copyWith(color: context.mutedColor),
          ),
        ],
      ),
    );
  }
}

class _WindowRow extends StatelessWidget {
  const _WindowRow({
    required this.icon,
    required this.swatch,
    required this.title,
    required this.value,
    this.detail,
  });

  final IconData icon;
  final PhaseSwatch swatch;
  final String title;
  final String value;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Tile(icon: icon, swatch: swatch),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTextStyles.body(
                      fontSize: 13,
                    ).copyWith(color: context.mutedColor),
                  ),
                  Text(
                    value,
                    style: AppTextStyles.body(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ).copyWith(color: context.inkColor),
                  ),
                  if (detail != null)
                    Text(
                      detail!,
                      style: AppTextStyles.body(
                        fontSize: 12,
                      ).copyWith(color: context.mutedColor),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({required this.periods});

  final List<SharedPeriod> periods;

  @override
  Widget build(BuildContext context) {
    final f = DateFormat('d MMM');
    return GlassGroup(
      // ListRow has no gutter of its own; the group supplies it.
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      dividerInset: 56,
      title: 'Recorded periods',
      subtitle: 'Dates they logged and chose to share',
      children: [
        for (final p in periods)
          ListRow(
            icon: AppIcons.flow,
            iconColor: PhaseColors.of(context).period.text,
            iconBackground: PhaseColors.of(context).period.surface,
            title: p.end == null
                ? 'Started ${f.format(p.start)}'
                : '${f.format(p.start)} – ${f.format(p.end!)}',
            subtitle: p.end == null
                ? 'End not logged'
                : '${p.end!.difference(p.start).inDays + 1} days',
            showDivider: false,
          ),
      ],
    );
  }
}

class _SharedByNotice extends StatelessWidget {
  const _SharedByNotice({
    required this.name,
    required this.createdAt,
    required this.live,
  });

  final String name;
  final DateTime createdAt;
  final bool live;

  @override
  Widget build(BuildContext context) {
    final when = DateFormat('d MMM, HH:mm').format(createdAt.toLocal());
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      child: Column(
        children: [
          Icon(AppIcons.privacy, size: 18, color: context.mutedColor),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'Shared by $name. They choose what you see and can stop sharing '
            'at any time.',
            textAlign: TextAlign.center,
            style: AppTextStyles.body(
              fontSize: 13,
              height: 1.45,
            ).copyWith(color: context.mutedColor),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            live
                ? 'Updated $when'
                : 'Shared $when · a snapshot, it does not update',
            textAlign: TextAlign.center,
            style: AppTextStyles.body(
              fontSize: 12,
            ).copyWith(color: context.subtleColor),
          ),
        ],
      ),
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({required this.icon, required this.swatch});
  final IconData icon;
  final PhaseSwatch swatch;

  @override
  Widget build(BuildContext context) => Container(
    width: 40,
    height: 40,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: swatch.surface,
      borderRadius: BorderRadius.circular(AppRadii.compact + 2),
    ),
    child: Icon(icon, size: 20, color: swatch.text),
  );
}
