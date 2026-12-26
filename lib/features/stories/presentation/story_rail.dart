import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../widgets/widgets.dart';
import '../application/stories_provider.dart';
import 'story_art.dart';
import 'story_reader.dart';

/// "For you today": the day's cards, side by side.
class StoryRail extends ConsumerWidget {
  const StoryRail({
    super.key,
    required this.bleed,
    this.title = 'For you today',
  });

  final String title;
  final double bleed;

  static const double _width = 138;
  static const double _height = 178;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stories = ref.watch(storiesProvider);
    if (stories.isEmpty) return const SizedBox.shrink();
    final read = ref.watch(storiesReadProvider);
    final scale = MediaQuery.textScalerOf(context).scale(15) / 15;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(title: title),
        Rail(
          key: const ValueKey('story-rail'),
          height: _height * scale.clamp(1.0, 1.7),
          bleed: bleed,
          semanticLabel: title,
          itemCount: stories.length,
          itemBuilder: (context, i) {
            final story = stories[i];
            return PictureCard(
              key: ValueKey('story-${story.id}'),
              eyebrow: story.eyebrow,
              title: story.title,
              tone: story.tone,
              width: _width,
              height: _height,
              picture: StoryPicture(art: story.art, tone: story.tone),
              done: read.contains(story.id),
              onTap: () => openStory(context, ref, story),
            );
          },
        ),
      ],
    );
  }
}
