import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/providers/today_provider.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../partner/application/partner_together.dart';
import '../application/together_access.dart';
import '../application/together_controller.dart';
import '../domain/together_records.dart';
import 'plans_screen.dart' show planLine;
import 'together_ask.dart';
import 'together_kit.dart';
import 'together_paths.dart';

/// The way into Together, for any page that wants to hold it: a large card for
/// Time for two, a row of the rest, what is coming up, and what they kept.
///
/// Works with no partner connected. [name] is the name they typed for the other
/// person, or empty. It draws nothing at all where Together does not exist, see
/// [togetherOpenProvider].
///
/// Put it straight into a page with the usual gutter: the row of cards runs out
/// to the edges of the screen by itself.
class TogetherSection extends ConsumerWidget {
  const TogetherSection({super.key, required this.name});

  final String name;

  static const _rest = [
    (
      'Cards for two',
      'Five decks',
      ArtScene.cardFan,
      AppTone.magenta,
      TogetherPaths.cards,
    ),
    (
      'Guess me',
      'Pass the phone',
      ArtScene.hiddenCard,
      AppTone.honey,
      TogetherPaths.guess,
    ),
    (
      'Tonight?',
      'Only what you both like',
      ArtScene.lightsOut,
      AppTone.blue,
      TogetherPaths.tonight,
    ),
    (
      'Hands and breath',
      'One minute',
      ArtScene.twoCircles,
      AppTone.teal,
      TogetherPaths.hands,
    ),
    (
      'Ten minutes each',
      'Talk, then swap',
      ArtScene.twoChairs,
      AppTone.clay,
      TogetherPaths.listen,
    ),
    (
      'Massage and warmth',
      'Ask first',
      ArtScene.warmTowels,
      AppTone.peach,
      TogetherPaths.warmth,
    ),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(togetherOpenProvider)) return const SizedBox.shrink();
    final hold = ref.watch(togetherHoldProvider);
    if (hold == TogetherHold.ask) return const TogetherAsk();
    // Not known yet: the way in is there, and nothing of what is kept.
    final records = hold == TogetherHold.loading
        ? const TogetherRecords()
        :
        ref.watch(togetherProvider).valueOrNull ?? const TogetherRecords();
    final today = ref.watch(todayProvider);
    final ahead = records.comingUp(today).take(2).toList();
    final who = name.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _TimeCard(name: who),
        const SectionGap(large: true),
        PictureShelf(
          title: 'For the two of you',
          itemCount: _rest.length,
          itemBuilder: (context, i) {
            final (title, line, scene, tone, path) = _rest[i];
            return PictureCard(
              key: ValueKey('together-go-$path'),
              title: title,
              eyebrow: line,
              tone: tone,
              picture: PaperArt(scene, tone: tone),
              width: PictureShelf.width,
              height: PictureShelf.height,
              semanticLabel: '$title. $line',
              onTap: () => context.push(path),
            );
          },
        ),
        const SectionGap(large: true),
        GlassGroup(
          title: ahead.isEmpty ? null : 'Coming up',
          children: [
            for (final plan in ahead)
              ListRow(
                key: ValueKey('together-ahead-${plan.id}'),
                symbol: AppSymbol.has(plan.symbol)
                    ? plan.symbol
                    : 'party_popper',
                title: plan.name,
                subtitle: planLine(plan, today),
                showDivider: false,
                onTap: () => context.push(TogetherPaths.plans),
              ),
            ListRow(
              key: const ValueKey('together-plans'),
              symbol: 'suitcase',
              title: 'Our plans',
              subtitle: ahead.isEmpty
                  ? 'Ideas, and days you are looking forward to'
                  : null,
              showDivider: false,
              showChevron: true,
              onTap: () => context.push(TogetherPaths.plans),
            ),
            ListRow(
              key: const ValueKey('together-kept'),
              symbol: 'keepsake_box',
              title: 'Kept',
              subtitle: records.kept.isEmpty
                  ? 'Lines and cards worth keeping'
                  : records.kept.first.text,
              showDivider: false,
              showChevron: true,
              onTap: () => context.push(TogetherPaths.kept),
            ),
          ],
        ),
      ],
    );
  }
}

/// The one everything starts with.
class _TimeCard extends StatelessWidget {
  const _TimeCard({required this.name});
  final String name;

  @override
  Widget build(BuildContext context) {
    final roles = AppTone.peach.of(context);
    final radius = BorderRadius.circular(AppRadii.hero);
    final who = name.isEmpty ? 'You two' : 'You and $name';
    return SpringPressable(
      key: const ValueKey('together-go-time'),
      onTap: () => context.push(TogetherPaths.time),
      growth: -4,
      semanticLabel:
          'Time for two. $who. A few cards to talk, do and laugh at. '
          'Works on this one phone.',
      excludeChildSemantics: true,
      borderRadius: radius,
      child: LiquidBox(
        decoration: tonedGlass(context, AppTone.peach, radius),
        child: ClipRRect(
          borderRadius: radius,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.xl,
                  AppSpacing.xl,
                  AppSpacing.xl,
                  0,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      who,
                      style: AppTextStyles.headline.copyWith(color: roles.ink),
                    ),
                    const SizedBox(height: AppSpacing.xxs),
                    WholeWords(
                      'Time for two',
                      style: AppTextStyles.largeTitle.copyWith(
                        color: context.inkColor,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Ten minutes or a whole evening. The phone deals a few '
                      'cards, then gets out of the way.',
                      style: AppTextStyles.callout.copyWith(
                        color: context.inkColor.withValues(alpha: .78),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(
                height: 168,
                child: PaperArt(ArtScene.twoMugs, tone: AppTone.peach),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Together as a page of its own.
class TogetherScreen extends StatelessWidget {
  const TogetherScreen({super.key, this.name = ''});
  final String name;

  @override
  Widget build(BuildContext context) => GlassPageScaffold(
    title: 'Together',
    children: [
      TogetherSection(name: name),
      const SizedBox(height: AppSpacing.lg),
      const SmallPrint(
        'All of this works on one phone, side by side, without a connection. '
        'It never looks at anything you track.',
      ),
    ],
  );
}

/// Lets a page of Together open only where Together exists. An old link lands
/// on a page that says so and nothing else.
class TogetherGate extends ConsumerWidget {
  const TogetherGate({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(togetherOpenProvider)) {
      return GlassPageScaffold(
        title: 'Together',
        children: [
          EmptyState(
            symbol: 'compass',
            title: 'Not part of the app right now',
            message: 'This page is not here with the settings on this phone.',
            actionLabel: 'Go back',
            onAction: () => leaveTogether(context),
          ),
        ],
      );
    }
    // The first page asks by itself, see [TogetherSection].
    if (child is TogetherScreen) return child;
    return switch (ref.watch(togetherHoldProvider)) {
      TogetherHold.none => child,
      TogetherHold.ask => const GlassPageScaffold(
        title: 'Together',
        children: [TogetherAsk()],
      ),
      TogetherHold.loading => const GlassPageScaffold(
        title: 'Together',
        children: [SkeletonListRows()],
      ),
    };
  }
}
