import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../application/courses_controller.dart';
import '../domain/course.dart';
import '../domain/course_progress.dart';
import 'course_screen.dart';
import 'fact_or_myth_card.dart';
import 'facts_screen.dart';

/// Short courses: a few small days each, read and done in about two minutes.
/// No streaks and no dates; start, stop and come back freely.
class CoursesScreen extends ConsumerWidget {
  const CoursesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final courses = ref.watch(offeredCoursesProvider);
    final book =
        ref.watch(courseProgressProvider).valueOrNull ??
        const CourseProgressBook();
    final facts = ref.watch(factsProvider);
    final going = [
      for (final course in courses)
        if (book.of(course.id)?.following ?? false) course,
    ];

    return GlassPageScaffold(
      title: 'Courses',
      children: [
        if (courses.isEmpty)
          AppCard(
            padding: const EdgeInsets.all(AppSpacing.xl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Courses are resting',
                  style: AppTextStyles.heading(
                    fontSize: 20,
                  ).copyWith(color: context.inkColor),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'They are all about periods, so they are put away for now. '
                  'Relax is still here whenever you want it.',
                  style: AppTextStyles.body(
                    fontSize: 15,
                  ).copyWith(color: context.mutedColor),
                ),
                const SizedBox(height: AppSpacing.md),
                GlassButton(
                  label: 'Open Relax',
                  kind: GlassButtonKind.tonal,
                  onPressed: () => context.push('/relax'),
                ),
              ],
            ),
          )
        else ...[
          if (going.isNotEmpty) ...[
            GlassGroup(
              title: 'Carry on',
              children: [
                for (final (i, course) in going.indexed)
                  ListRow(
                    key: ValueKey('carry-on-${course.id.key}'),
                    title: course.title,
                    subtitle: _place(course, book.of(course.id)!),
                    leading: _CourseDisc(course: course),
                    showChevron: true,
                    showDivider: i < going.length - 1,
                    onTap: () => CourseScreen.open(context, course),
                  ),
              ],
            ),
            const SectionGap(),
          ],
          PictureShelf(
            title: 'Courses',
            itemCount: courses.length,
            itemBuilder: (context, i) {
              final course = courses[i];
              final progress = book.of(course.id);
              return PictureCard(
                key: ValueKey('course-${course.id.key}'),
                eyebrow: '${course.days.length} small days',
                title: course.title,
                tone: course.tone,
                picture: PaperArt(course.scene, tone: course.tone),
                width: PictureShelf.width,
                height: PictureShelf.height,
                done:
                    progress != null &&
                    progress.ticked.length == course.days.length,
                onTap: () => CourseScreen.open(context, course),
              );
            },
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'About two minutes a day. Start, stop and come back whenever '
            'you like.',
            style: AppTextStyles.footnote.copyWith(color: context.mutedColor),
          ),
        ],
        if (facts.isNotEmpty) ...[
          const SectionGap(large: true),
          const SectionHeader(
            title: 'Fact or myth',
            subtitle: 'A new card each day. Nothing is scored.',
          ),
          const SizedBox(height: AppSpacing.sm),
          const FactOrMythCard(),
          const SizedBox(height: AppSpacing.sm),
          GlassGroup(
            children: [
              ListRow(
                key: const ValueKey('all-facts'),
                title: 'All ${facts.length} cards',
                icon: AppIcons.lightbulb,
                showChevron: true,
                showDivider: false,
                onTap: () => FactsScreen.open(context),
              ),
            ],
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        Text(
          'General information, not a diagnosis. Every day lists its sources.',
          textAlign: TextAlign.center,
          style: AppTextStyles.footnote.copyWith(color: context.mutedColor),
        ),
      ],
    );
  }
}

String _place(Course course, CourseProgress progress) =>
    'Day ${progress.day + 1} of ${course.days.length}';

class _CourseDisc extends StatelessWidget {
  const _CourseDisc({required this.course});

  final Course course;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      width: 44,
      height: 44,
      child: ClipOval(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: course.tone.of(context).wash),
          ),
          child: Padding(
            padding: const EdgeInsets.only(top: 6),
            child: PaperArt(course.scene, tone: course.tone),
          ),
        ),
      ),
    ),
  );
}
