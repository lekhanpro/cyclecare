import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/platform/platform_parts.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../self_care/presentation/comfort_cards.dart'
    show positionsSuitProvider;
import '../../self_care/presentation/movement_screen.dart';
import '../application/relax_audio.dart';
import '../application/relax_controller.dart';
import '../domain/relax_mix.dart';
import '../domain/relax_sound.dart';

/// Relax: sounds to mix, a sleep timer, and the breathing and movement pages.
///
/// The sound plays in a service of its own, so leaving this page, locking the
/// phone or switching apps does not stop it. The notification pauses and
/// stops it; a call or another app's sound pauses it.
class RelaxScreen extends ConsumerWidget {
  const RelaxScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(relaxControllerProvider);
    final controller = ref.read(relaxControllerProvider.notifier);
    final mix = state.mix;
    final unavailable = state.available == false;
    // No player on an iPhone yet: show what does work there, and no dead tiles.
    final silent = unavailable && isIphone;
    final positions = ref.watch(positionsSuitProvider);

    void toggle(RelaxSound sound) {
      if (!controller.toggle(sound)) {
        showAppToast(
          context,
          message:
              'Three at a time. Take one out to add ${sound.title.toLowerCase()}.',
          kind: ToastKind.info,
        );
      }
    }

    final (label, icon) = switch (state.playback) {
      RelaxPlayback.playing => ('Pause', AppIcons.pause),
      RelaxPlayback.paused => ('Play again', AppIcons.play),
      RelaxPlayback.stopped => ('Play', AppIcons.play),
    };

    return GlassPageScaffold(
      title: 'Relax',
      bottomBar: silent ? null : PrimaryButton(
        key: const ValueKey('relax-play'),
        label: label,
        icon: icon,
        onPressed: unavailable || mix.isEmpty ? null : controller.playOrPause,
      ),
      children: [
        _NowPlaying(
          state: state,
          positions: positions,
          onStop: controller.stop,
        ),
        if (!silent) ...[
        const SectionGap(),
        const SectionHeader(
          title: 'Sounds',
          subtitle: 'Choose up to three. They loop without a gap.',
        ),
        const SizedBox(height: AppSpacing.sm),
        PictureGrid(
          itemCount: RelaxSound.values.length,
          itemBuilder: (context, i, width) {
            final sound = RelaxSound.values[i];
            return _SoundTile(
              sound: sound,
              width: width,
              selected: mix.contains(sound),
              onTap: () => toggle(sound),
            );
          },
        ),
        if (mix.layers.isNotEmpty) ...[
          const SectionGap(),
          GlassGroup(
            title: 'Mix',
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              for (final layer in mix.layers)
                _VolumeRow(
                  key: ValueKey('relax-volume-${layer.sound.id}'),
                  layer: layer,
                  onChanged: (v) => controller.setVolume(layer.sound, v),
                  onChangeEnd: (_) => controller.commit(),
                ),
            ],
          ),
        ],
        const SectionGap(),
        SectionHeader(
          title: 'Sleep timer',
          subtitle: mix.timer == null
              ? 'Plays until you stop it.'
              : 'Fades out slowly over the last '
                    '${_minutes(sleepFadeFor(mix.timer!))}, then stops.',
        ),
        const SizedBox(height: AppSpacing.sm),
        SegmentedTabs<int?>(
          semanticLabel: 'Sleep timer',
          segments: [
            for (final minutes in kSleepTimerMinutes)
              SegmentOption(
                value: minutes,
                label: minutes == null ? 'Off' : '$minutes min',
                semanticLabel: minutes == null
                    ? 'No sleep timer'
                    : '$minutes minutes',
              ),
          ],
          value: mix.timerMinutes,
          onChanged: controller.setTimer,
        ),
        ],
        const SectionGap(large: true),
        GlassGroup(
          title: 'Also calming',
          children: [
            ListRow(
              title: 'Breathing',
              subtitle: 'Slow, paced breaths for 1 to 5 minutes',
              leading: const AppSymbol('breathing', size: 44),
              showChevron: true,
              showDivider: positions,
              onTap: () => context.push(AppRoutes.selfCare),
            ),
            if (positions)
              ListRow(
                title: 'Gentle movement',
                subtitle: 'Four easy positions, a minute each',
                leading: const AppSymbol('gentle_movement', size: 44),
                showChevron: true,
                showDivider: false,
                onTap: () => MovementScreen.open(context),
              ),
          ],
        ),
        if (!silent) ...[
          const SizedBox(height: AppSpacing.lg),
          Text(
            isWebApp
                ? 'Goes on when you lock the phone or open another app. A call '
                      'pauses it. Closing CycleCare stops it.'
                : 'Keeps playing with the screen off. Pause or stop it from the '
                      'notification. A call or another app’s sound pauses it.',
            textAlign: TextAlign.center,
            style: AppTextStyles.footnote.copyWith(color: context.mutedColor),
          ),
        ],
      ],
    );
  }
}

/// "Rain", "Rain and waves", "Rain, waves and soft hum": sentence case.
String relaxMixName(RelaxMix mix) {
  final words = [
    for (final (i, layer) in mix.layers.indexed)
      i == 0 ? layer.sound.title : layer.sound.title.toLowerCase(),
  ];
  if (words.length < 2) return words.join();
  return '${words.sublist(0, words.length - 1).join(', ')} and ${words.last}';
}

String _minutes(Duration d) =>
    d.inMinutes == 1 ? 'minute' : '${d.inMinutes} minutes';

class _NowPlaying extends StatelessWidget {
  const _NowPlaying({
    required this.state,
    required this.positions,
    required this.onStop,
  });

  final RelaxState state;

  /// Whether gentle movement is offered on this page.
  final bool positions;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final mix = state.mix;
    final first = mix.layers.isEmpty ? null : mix.layers.first.sound;
    final tone = first?.tone ?? AppTone.blue;
    final names = relaxMixName(mix);
    final time = MaterialLocalizations.of(context);
    final ends = state.endsAt;

    final String title;
    final String line;
    if (state.available == false && isIphone) {
      title = 'No sounds on iPhone yet';
      line = positions
          ? 'Breathing and gentle movement work here.'
          : 'Breathing works here.';
    } else if (state.available == false) {
      title = 'Sounds play on Android';
      line =
          'This version can play them on an Android phone. '
          '${positions ? 'Breathing and gentle movement work' : 'Breathing works'} here.';
    } else if (mix.isEmpty) {
      title = 'Pick a sound';
      line = 'Rain, waves or a low hum, on their own or together.';
    } else {
      title = names;
      line = switch (state.playback) {
        RelaxPlayback.playing when ends != null =>
          'Playing. Fades out by ${time.formatTimeOfDay(TimeOfDay.fromDateTime(ends), alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context))}.',
        RelaxPlayback.playing => 'Playing.',
        RelaxPlayback.paused => switch (state.interruption) {
          RelaxInterruption.otherAudio =>
            'Paused while a call or another app plays sound.',
          RelaxInterruption.headphones =>
            'Paused when the headphones came out.',
          _ => 'Paused.',
        },
        RelaxPlayback.stopped => switch (state.interruption) {
          RelaxInterruption.timer => 'The sleep timer ended. Sleep well.',
          RelaxInterruption.otherAudio => 'Stopped for another app’s sound.',
          _ => 'Ready when you are.',
        },
      };
    }

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadii.hero),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: tone.of(context).wash,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 132,
            child: Padding(
              padding: const EdgeInsets.only(top: AppSpacing.lg),
              child: PaperArt(first?.scene ?? ArtScene.moonHills, tone: tone),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.lg,
              AppSpacing.lg,
            ),
            child: Semantics(
              liveRegion: true,
              container: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTextStyles.heading(
                      fontSize: 22,
                    ).copyWith(color: context.inkColor),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    line,
                    key: const ValueKey('relax-status'),
                    style: AppTextStyles.body(
                      fontSize: 15,
                    ).copyWith(color: context.mutedColor),
                  ),
                ],
              ),
            ),
          ),
          if (state.playback != RelaxPlayback.stopped)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                0,
                AppSpacing.md,
                AppSpacing.md,
              ),
              child: GlassButton(
                key: const ValueKey('relax-stop'),
                label: 'Stop',
                icon: AppIcons.stop,
                kind: GlassButtonKind.tonal,
                onPressed: onStop,
              ),
            ),
        ],
      ),
    );
  }
}

class _SoundTile extends StatelessWidget {
  const _SoundTile({
    required this.sound,
    required this.width,
    required this.selected,
    required this.onTap,
  });

  final RelaxSound sound;
  final double width;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final roles = sound.tone.of(context);
    final scale = MediaQuery.textScalerOf(context).scale(15) / 15;
    final radius = BorderRadius.circular(22);
    final grown = scale.clamp(1.0, 1.5);
    return SpringPressable(
      key: ValueKey('relax-sound-${sound.id}'),
      onTap: onTap,
      growth: -4,
      selected: selected,
      semanticLabel: '${sound.title}. ${sound.description}',
      semanticHint: selected ? 'Takes it out of the mix' : 'Adds it to the mix',
      excludeChildSemantics: true,
      borderRadius: radius,
      child: AnimatedContainer(
        duration: Motion.of(context)(AppDurations.fast),
        width: width * grown,
        height: 150 * scale.clamp(1.0, 1.8),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: radius,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: roles.wash,
          ),
          border: Border.all(
            color: selected ? context.accent.fill : Colors.transparent,
            width: 2.5,
          ),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              top: 150 * scale.clamp(1.0, 1.8) * 0.45,
              child: PaperArt(sound.scene, tone: sound.tone),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.xxxl,
                0,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    sound.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.body(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      height: 1.2,
                    ).copyWith(color: context.inkColor),
                  ),
                ],
              ),
            ),
            Positioned(
              top: AppSpacing.sm,
              right: AppSpacing.sm,
              child: AnimatedOpacity(
                opacity: selected ? 1 : 0,
                duration: Motion.of(context)(AppDurations.fast),
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: context.accent.fill,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    AppIcons.check,
                    size: 15,
                    color: context.accent.onFill,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VolumeRow extends StatelessWidget {
  const _VolumeRow({
    super.key,
    required this.layer,
    required this.onChanged,
    required this.onChangeEnd,
  });

  final RelaxLayer layer;
  final ValueChanged<double> onChanged;
  final ValueChanged<double> onChangeEnd;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
    child: Row(
      children: [
        ExcludeSemantics(
          child: SizedBox(
            width: 40,
            height: 40,
            child: ClipOval(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: layer.sound.tone.of(context).wash,
                  ),
                ),
                child: PaperArt(layer.sound.scene, tone: layer.sound.tone),
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(
                child: Text(
                  layer.sound.title,
                  style: AppTextStyles.body(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ).copyWith(color: context.inkColor),
                ),
              ),
              GlassSlider(
                value: layer.volume,
                divisions: 20,
                semanticLabel: '${layer.sound.title} volume',
                semanticValue: (v) => NumberFormat.percentPattern().format(v),
                onChanged: onChanged,
                onChangeEnd: onChangeEnd,
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
