import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/services/haptics.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/swipe_pages.dart';
import '../../../widgets/widgets.dart';
import '../../pregnancy/presentation/care_widgets.dart' show SourceLinks;
import '../application/courses_controller.dart';
import '../domain/course.dart';

/// One small day: pages to swipe, then one thing to do that can be ticked.
/// The place is remembered page by page.
class CourseDayScreen extends ConsumerStatefulWidget {
  const CourseDayScreen({
    super.key,
    required this.course,
    required this.day,
    this.page = 0,
  });

  final Course course;
  final int day;
  final int page;

  static Future<void> open(
    BuildContext context,
    Course course,
    int day, {
    int page = 0,
  }) => Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(
      builder: (_) => CourseDayScreen(course: course, day: day, page: page),
    ),
  );

  @override
  ConsumerState<CourseDayScreen> createState() => _CourseDayScreenState();
}

class _CourseDayScreenState extends ConsumerState<CourseDayScreen> {
  late int _page = widget.page.clamp(0, _count - 1);

  CourseDay get _day => widget.course.days[widget.day];

  /// The pages, then the activity.
  int get _count => _day.pages.length + 1;

  bool get _last => widget.day == widget.course.days.length - 1;

  @override
  void initState() {
    super.initState();
    _remember();
  }

  void _remember() => ref
      .read(courseProgressProvider.notifier)
      .visit(widget.course.id, widget.day, _page);

  void _go(int page) {
    if (page == _page) return;
    Haptics.selection();
    setState(() => _page = page);
    _remember();
  }

  void _next() {
    if (_page < _count - 1) {
      _go(_page + 1);
      return;
    }
    if (_last) {
      Navigator.of(context).pop();
      return;
    }
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) =>
            CourseDayScreen(course: widget.course, day: widget.day + 1),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final course = widget.course;
    final ticked =
        ref
            .watch(courseProgressProvider)
            .valueOrNull
            ?.of(course.id)
            ?.ticked
            .contains(widget.day) ??
        false;
    final onActivity = _page == _count - 1;

    return GlassPageScaffold(
      title: 'Day ${widget.day + 1} of ${course.days.length}',
      bottomBar: Row(
        children: [
          if (_page > 0) ...[
            GlassIconButton(
              key: const ValueKey('day-back'),
              icon: AppIcons.back,
              semanticLabel: 'Previous page',
              onTap: () => _go(_page - 1),
            ),
            const SizedBox(width: AppSpacing.md),
          ],
          Expanded(
            child: PrimaryButton(
              key: const ValueKey('day-next'),
              label: !onActivity
                  ? 'Next'
                  : _last
                  ? 'Finish'
                  : 'Next day',
              icon: AppIcons.arrowForward,
              onPressed: _next,
            ),
          ),
        ],
      ),
      children: [
        Text(
          _day.title,
          style: AppTextStyles.heading(
            fontSize: 24,
          ).copyWith(color: context.inkColor),
        ),
        const SizedBox(height: AppSpacing.md),
        SwipePages(
          index: _page,
          count: _count,
          onChanged: _go,
          builder: (context, i) => i < _day.pages.length
              ? _PageView(page: _day.pages[i], tone: course.tone)
              : _ActivityView(
                  activity: _day.activity,
                  tone: course.tone,
                  ticked: ticked,
                  onChanged: (value) => ref
                      .read(courseProgressProvider.notifier)
                      .setTicked(course.id, widget.day, value),
                ),
        ),
        const SizedBox(height: AppSpacing.md),
        _Dots(index: _page, count: _count),
        const SectionGap(),
        SourceLinks(
          sources: [
            for (final source in _day.sources)
              ('${source.publisher}: ${source.title}', source.url),
          ],
        ),
      ],
    );
  }
}

class _Picture extends StatelessWidget {
  const _Picture({required this.tone, required this.child});

  final AppTone tone;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    height: 176,
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(AppRadii.hero),
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: tone.of(context).wash,
      ),
    ),
    child: child,
  );
}

class _PageView extends StatelessWidget {
  const _PageView({required this.page, required this.tone});

  final CoursePage page;
  final AppTone tone;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _Picture(
        tone: tone,
        child: page.scene != null
            ? Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xl),
                child: PaperArt(page.scene!, tone: tone),
              )
            : Center(child: AppSymbol(page.symbol!, size: 112)),
      ),
      const SizedBox(height: AppSpacing.lg),
      Text(
        page.text,
        style: AppTextStyles.body(
          fontSize: 18,
          height: 1.4,
        ).copyWith(color: context.inkColor),
      ),
    ],
  );
}

class _ActivityView extends StatelessWidget {
  const _ActivityView({
    required this.activity,
    required this.tone,
    required this.ticked,
    required this.onChanged,
  });

  final String activity;
  final AppTone tone;
  final bool ticked;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _Picture(
        tone: tone,
        child: Padding(
          padding: const EdgeInsets.only(top: AppSpacing.xl),
          child: PaperArt(ArtScene.notebook, tone: tone),
        ),
      ),
      const SizedBox(height: AppSpacing.lg),
      Text(
        'One small thing',
        style: AppTextStyles.body(
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ).copyWith(color: tone.of(context).ink),
      ),
      const SizedBox(height: AppSpacing.xs),
      Text(
        activity,
        style: AppTextStyles.body(
          fontSize: 18,
          height: 1.4,
        ).copyWith(color: context.inkColor),
      ),
      const SizedBox(height: AppSpacing.md),
      GlassGroup(
        children: [
          ListRow(
            key: const ValueKey('day-tick'),
            title: ticked ? 'Done' : 'Tick when done',
            selected: ticked,
            showDivider: false,
            semanticLabel: 'Done: $activity',
            onTap: () => onChanged(!ticked),
          ),
        ],
      ),
      const SizedBox(height: AppSpacing.xs),
      Text(
        'Skipping it is fine too.',
        style: AppTextStyles.footnote.copyWith(color: context.mutedColor),
      ),
    ],
  );
}

class _Dots extends StatelessWidget {
  const _Dots({required this.index, required this.count});

  final int index;
  final int count;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Page ${index + 1} of $count',
    excludeSemantics: true,
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < count; i++)
          AnimatedContainer(
            duration: Motion.of(context)(AppDurations.fast),
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: i == index ? 18 : 7,
            height: 7,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadii.pill),
              color: i == index
                  ? context.accent.fill
                  : context.mutedColor.withValues(alpha: 0.35),
            ),
          ),
      ],
    ),
  );
}
