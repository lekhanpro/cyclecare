import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../application/courses_controller.dart';
import '../domain/course.dart';
import 'course_day_screen.dart';

/// One course: its days, where you are, and start, carry on or stop.
class CourseScreen extends ConsumerWidget {
  const CourseScreen({super.key, required this.course});

  final Course course;

  static Future<void> open(BuildContext context, Course course) =>
      Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(builder: (_) => CourseScreen(course: course)),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(courseProgressProvider.notifier);
    final progress = ref
        .watch(courseProgressProvider)
        .valueOrNull
        ?.of(course.id);
    final following = progress?.following ?? false;
    final day = progress?.day ?? 0;

    Future<void> openDay(int index, {int page = 0}) async {
      await notifier.follow(course.id);
      if (!context.mounted) return;
      await CourseDayScreen.open(context, course, index, page: page);
    }

    return GlassPageScaffold(
      title: course.title,
      bottomBar: PrimaryButton(
        key: const ValueKey('course-go'),
        label: progress == null
            ? 'Start day 1'
            : 'Carry on with day ${day + 1}',
        icon: AppIcons.play,
        onPressed: () => openDay(day, page: progress?.page ?? 0),
      ),
      children: [
        PictureHeader(scene: course.scene, tone: course.tone, height: 168),
        const SizedBox(height: AppSpacing.lg),
        Text(
          course.summary,
          style: AppTextStyles.body(fontSize: 16)
              .copyWith(color: context.inkColor),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          '${course.days.length} small days, about two minutes each. Go in '
          'any order and at any pace.',
          style: AppTextStyles.footnote.copyWith(color: context.mutedColor),
        ),
        const SectionGap(),
        GlassGroup(
          title: 'Days',
          children: [
            for (final (i, item) in course.days.indexed)
              ListRow(
                key: ValueKey('course-day-$i'),
                title: item.title,
                subtitle: 'Day ${i + 1}',
                value: progress?.ticked.contains(i) ?? false ? 'Done' : null,
                showChevron: true,
                showDivider: i < course.days.length - 1,
                onTap: () => openDay(i),
              ),
          ],
        ),
        if (progress != null) ...[
          const SectionGap(),
          Wrap(
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.sm,
            children: [
              if (following)
                GlassButton(
                  key: const ValueKey('course-stop'),
                  label: 'Stop for now',
                  kind: GlassButtonKind.tonal,
                  onPressed: () {
                    notifier.stop(course.id);
                    showAppToast(
                      context,
                      message: 'Stopped. Your place is kept.',
                      kind: ToastKind.info,
                    );
                  },
                ),
              GlassButton(
                key: const ValueKey('course-restart'),
                label: 'Start again',
                kind: GlassButtonKind.tonal,
                onPressed: () {
                  final before = progress;
                  notifier.restart(course.id);
                  showUndoToast(
                    context,
                    message: 'Back to day 1',
                    onUndo: () => notifier.restore(course.id, before),
                  );
                },
              ),
            ],
          ),
        ],
      ],
    );
  }
}
