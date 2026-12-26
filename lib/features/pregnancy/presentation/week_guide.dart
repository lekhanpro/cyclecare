import 'package:flutter/material.dart';

import '../../../core/services/haptics.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/swipe_pages.dart';
import '../../../widgets/widgets.dart';
import '../domain/week_object.dart';
import '../pregnancy_content.dart';
import 'care_widgets.dart';
import 'help_screen.dart';
import 'week_object_art.dart';

/// Every week, open: a row of weeks over pages to swipe, always on the same one.
class WeekGuide extends StatefulWidget {
  const WeekGuide({super.key, required this.currentWeek});

  /// Completed weeks today.
  final int currentWeek;

  @override
  State<WeekGuide> createState() => _WeekGuideState();
}

class _WeekGuideState extends State<WeekGuide> {
  static const _count = PregnancyContent.maxWeek - PregnancyContent.minWeek + 1;

  /// Null follows the current week.
  int? _picked;

  int get _current => widget.currentWeek.clamp(
    PregnancyContent.minWeek,
    PregnancyContent.maxWeek,
  );
  int get _week => _picked ?? _current;

  void _show(int week) =>
      setState(() => _picked = week == _current ? null : week);

  @override
  Widget build(BuildContext context) {
    final early = widget.currentWeek < PregnancyContent.minWeek;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Room for the link from the start, so the page does not jump when a
        // swipe brings it in.
        ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppLayout.minTouchTarget + 10,
          ),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: SectionHeader(
              title: _picked == null && !early ? 'This week' : 'Week $_week',
              subtitle: early && _picked == null
                  ? 'Weekly guides start at week 4'
                  : null,
              actionLabel: _picked == null ? null : 'Back to now',
              onAction: _picked == null ? null : () => _show(_current),
            ),
          ),
        ),
        _WeekRail(
          week: _week,
          current: early ? null : _current,
          onChanged: (week) {
            Haptics.selection();
            _show(week);
          },
        ),
        const SizedBox(height: AppSpacing.md),
        SwipePages(
          index: _week - PregnancyContent.minWeek,
          count: _count,
          onChanged: (i) => _show(i + PregnancyContent.minWeek),
          builder: (context, i) => WeekPage(week: i + PregnancyContent.minWeek),
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton(
            style: careLinkStyle,
            onPressed: () => showAppSheet<void>(
              context: context,
              title: 'Where this comes from',
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Weights are the 10th to 90th percentile. Your baby can '
                    'be outside them and be well. Your care team measures '
                    'growth over time.',
                  ),
                  SizedBox(height: AppSpacing.lg),
                  SourceLinks(sources: PregnancyContent.sources),
                ],
              ),
            ),
            child: const Text('Sources'),
          ),
        ),
      ],
    );
  }
}

/// Weeks 4 to 41 in a row. The chosen one is filled, and this week keeps a dot.
class _WeekRail extends StatefulWidget {
  const _WeekRail({
    required this.week,
    required this.current,
    required this.onChanged,
  });

  final int week;
  final int? current;
  final ValueChanged<int> onChanged;

  @override
  State<_WeekRail> createState() => _WeekRailState();
}

class _WeekRailState extends State<_WeekRail> {
  static const double _gap = AppSpacing.xs;
  ScrollController? _scroll;
  double _view = 0;
  double _cell = AppLayout.minTouchTarget;

  double _offsetOf(int week) {
    final i = week - PregnancyContent.minWeek;
    final all =
        (PregnancyContent.maxWeek - PregnancyContent.minWeek + 1) *
            (_cell + _gap) -
        _gap +
        _bleed * 2;
    final centred = _bleed + i * (_cell + _gap) + _cell / 2 - _view / 2;
    return centred.clamp(0.0, all > _view ? all - _view : 0.0);
  }

  double get _bleed =>
      _view < AppLayout.narrowWidth ? AppSpacing.lg : AppSpacing.xl;

  @override
  void didUpdateWidget(_WeekRail old) {
    super.didUpdateWidget(old);
    final scroll = _scroll;
    if (old.week == widget.week || scroll == null || !scroll.hasClients) return;
    final to = _offsetOf(widget.week);
    if (Motion.of(context).reduced) {
      scroll.jumpTo(to);
    } else {
      scroll.animateTo(to, duration: AppDurations.modal, curve: AppCurves.out);
    }
  }

  @override
  void dispose() {
    _scroll?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
      _cell = AppLayout.minTouchTarget * scale.clamp(1.0, 1.4);
      // The row runs through the margins on both sides.
      _view = constraints.maxWidth + AppSpacing.xl * 2;
      final scroll = _scroll ??= ScrollController(
        initialScrollOffset: _offsetOf(widget.week),
      );
      return Rail(
        height: _cell + 12,
        gap: _gap,
        bleed: _bleed,
        controller: scroll,
        semanticLabel: 'Weeks',
        itemCount: PregnancyContent.maxWeek - PregnancyContent.minWeek + 1,
        itemBuilder: (context, i) {
          final week = i + PregnancyContent.minWeek;
          return _WeekChip(
            key: ValueKey('week-chip-$week'),
            week: week,
            size: _cell,
            selected: week == widget.week,
            current: week == widget.current,
            onTap: () => widget.onChanged(week),
          );
        },
      );
    },
  );
}

class _WeekChip extends StatelessWidget {
  const _WeekChip({
    super.key,
    required this.week,
    required this.size,
    required this.selected,
    required this.current,
    required this.onTap,
  });

  final int week;
  final double size;
  final bool selected;
  final bool current;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = context.accent;
    return SpringPressable(
      onTap: selected ? null : onTap,
      enabled: true,
      haptic: false,
      selected: selected,
      semanticLabel: current ? 'Week $week, now' : 'Week $week',
      excludeChildSemantics: true,
      growth: 4,
      borderRadius: BorderRadius.circular(AppRadii.pill),
      child: Column(
        children: [
          AnimatedContainer(
            duration: Motion.of(context)(AppDurations.fast),
            curve: AppCurves.out,
            width: size,
            height: size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: selected
                  ? accent.fill
                  : context.cardColor.withValues(alpha: 0.7),
            ),
            child: Text(
              '$week',
              style: AppTextStyles.body(
                fontSize: 16,
                height: 1,
                fontWeight: selected || current
                    ? FontWeight.w700
                    : FontWeight.w500,
              ).copyWith(color: selected ? accent.onFill : context.inkColor),
            ),
          ),
          const SizedBox(height: 5),
          DecoratedBox(
            decoration: BoxDecoration(
              color: current ? accent.fill : null,
              shape: BoxShape.circle,
            ),
            child: const SizedBox.square(dimension: 6),
          ),
        ],
      ),
    );
  }
}

/// One week. When to call comes first, in front of the picture.
class WeekPage extends StatelessWidget {
  const WeekPage({super.key, required this.week});

  final int week;

  @override
  Widget build(BuildContext context) {
    final entry = PregnancyContent.forWeek(week);
    final size = PregnancyContent.sizeFor(week);
    return Column(
      key: ValueKey('pregnancy-week-$week'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (entry.callNote != null) ...[
          InfoBanner(
            icon: AppIcons.medicalInfo,
            tone: AppColors.warning,
            title: 'When this needs a call',
            message: entry.callNote!,
            actionLabel: 'When to get help',
            onAction: () => openHelp(context),
          ),
          const SizedBox(height: AppSpacing.md),
        ],
        if (size != null) ...[
          WeekPictureCard(size: size),
          const SizedBox(height: AppSpacing.md),
        ],
        CareCard(
          icon: AppIcons.baby,
          tone: AppTone.peach,
          title: 'Your baby',
          lines: [entry.babyUpdate],
        ),
        const SizedBox(height: AppSpacing.md),
        CareCard(
          icon: AppIcons.person,
          tone: AppTone.violet,
          title: 'Your body',
          lines: [entry.bodyUpdate],
        ),
        const SizedBox(height: AppSpacing.md),
        CareCard(
          icon: AppIcons.lightbulb,
          tone: AppTone.honey,
          title: 'Worth knowing',
          lines: [entry.tip],
        ),
      ],
    );
  }
}

/// An everyday thing about as long as the baby, and the measured length.
class WeekPictureCard extends StatelessWidget {
  const WeekPictureCard({super.key, required this.size});

  final PregnancySize size;

  @override
  Widget build(BuildContext context) {
    final roles = AppTone.peach.of(context);
    final object = WeekObject.of(size);
    final weight = size.weightLabel;
    final large = MediaQuery.textScalerOf(context).scale(10) > 13;
    final picture = WeekObjectArt(object: object, ink: roles.ink);
    final words = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          size.lengthLabel,
          style: AppTextStyles.heading(
            fontSize: 30,
            height: 1.15,
          ).copyWith(color: context.inkColor),
        ),
        Text(
          size.measuredLabel,
          style: careBody(context).copyWith(color: context.inkColor),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(object.phrase, style: careTitle(context, size: 15)),
        if (weight != null) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            // The unit stays with its number.
            'Most weigh ${weight.replaceFirst(RegExp(r' (?=k?g$)'), '\u00a0')}',
            style: careBody(
              context,
              size: 13,
            ).copyWith(color: context.inkColor),
          ),
        ],
      ],
    );
    return MergeSemantics(
      child: Container(
        key: const ValueKey('week-picture'),
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadii.card),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: roles.wash,
          ),
        ),
        child: large
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  picture,
                  const SizedBox(height: AppSpacing.md),
                  words,
                ],
              )
            : Row(
                children: [
                  Expanded(flex: 12, child: picture),
                  const SizedBox(width: AppSpacing.lg),
                  Expanded(flex: 10, child: words),
                ],
              ),
      ),
    );
  }
}
