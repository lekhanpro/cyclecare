import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/services/haptics.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../application/look_controller.dart';
import '../domain/app_look.dart';
import 'home_stage.dart';
import 'look_picture.dart';

/// The app's icon, and the name it goes by on the home screen.
class DiscreetScreen extends ConsumerStatefulWidget {
  const DiscreetScreen({super.key});

  @override
  ConsumerState<DiscreetScreen> createState() => _DiscreetScreenState();
}

class _DiscreetScreenState extends ConsumerState<DiscreetScreen> {
  AppLook? _picked;
  bool _busy = false;

  Future<void> _use(AppLook look) async {
    setState(() => _busy = true);
    final done = await ref.read(appLookProvider.notifier).choose(look);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (done) _picked = null;
    });
    showAppToast(
      context,
      message: done
          ? look.discreet
                ? 'On your home screen it is now called ${look.appName}'
                : '${look.title} is on your home screen'
          : 'Your phone kept the icon it had',
      kind: done ? ToastKind.success : ToastKind.warning,
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = ref.watch(appLookProvider);
    final picked = _picked ?? now;
    void pick(AppLook look) => setState(() => _picked = look);
    return GlassPageScaffold(
      title: 'App icon',
      bottomBar: GlassButton(
        key: const ValueKey('use-look'),
        label: picked == now ? 'In use' : 'Use ${picked.title}',
        expand: true,
        state: _busy ? GlassButtonState.loading : GlassButtonState.idle,
        onPressed: picked == now || _busy ? null : () => _use(picked),
      ),
      children: [
        _Stage(look: picked),
        const SectionGap(large: true),
        const SectionHeader(title: 'CycleCare'),
        _Looks(looks: AppLook.named, picked: picked, onPick: pick),
        const SectionGap(large: true),
        const SectionHeader(
          title: 'Under another name',
          subtitle:
              'The name changes in reminders, widgets, shortcuts and your '
              'recent apps too. Widgets then show no details.',
        ),
        _Looks(looks: AppLook.hidden, picked: picked, onPick: pick),
        const SectionGap(large: true),
        const InlineBanner(
          title: 'The icon may move',
          message:
              'Some launchers take the old icon away and leave the new one in '
              'the app list. Look for it there and put it back where you like.',
        ),
        const SectionGap(),
        const InlineBanner(
          title: 'Where CycleCare is still written',
          message:
              'Android does not let an app change its name in the phone\'s '
              'settings, in the list of widgets, or in the small line above a '
              'notification.',
        ),
        const SectionGap(),
        GlassGroup(
          padding: EdgeInsets.zero,
          dividerInset: 72,
          children: [
            ListRow(
              icon: AppIcons.bellOff,
              title: 'Hide reminders on the lock screen',
              subtitle: 'Under "Privacy and quiet hours"',
              showDivider: false,
              showChevron: true,
              onTap: () => context.push(AppRoutes.reminders),
            ),
          ],
        ),
      ],
    );
  }
}

/// The picked icon among others, so it is judged as it will be seen.
class _Stage extends StatelessWidget {
  const _Stage({required this.look});

  final AppLook look;

  @override
  Widget build(BuildContext context) {
    final motion = Motion.of(context);
    return Semantics(
      image: true,
      label: '${look.title} on your home screen, called ${look.appName}',
      child: ExcludeSemantics(
        child: HomeStage(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxxl),
          child: SizedBox(
            width: double.infinity,
            child: AnimatedSwitcher(
              duration: motion(AppDurations.fast),
              child: Column(
                key: ValueKey(look),
                children: [
                  LookPicture(look, size: 92),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    look.appName,
                    style: AppTextStyles.body(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ).copyWith(
                      color: Theme.of(context).brightness == Brightness.dark
                          ? Colors.white
                          : AppColors.ink,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Looks extends StatelessWidget {
  const _Looks({
    required this.looks,
    required this.picked,
    required this.onPick,
  });

  final List<AppLook> looks;
  final AppLook picked;
  final ValueChanged<AppLook> onPick;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      const gap = AppSpacing.md;
      final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
      // Four fit in one row where the text is not large. Five look better as
      // three and two.
      final least = (looks.length == 4 ? 72 : 96) * scale.clamp(1, 1.5);
      final across = ((box.maxWidth + gap) / (least + gap)).floor().clamp(
        2,
        5,
      );
      final width = (box.maxWidth - gap * (across - 1)) / across;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final look in looks)
            SizedBox(
              width: width,
              child: _LookCard(
                look: look,
                selected: look == picked,
                onTap: () => onPick(look),
              ),
            ),
        ],
      );
    },
  );
}

class _LookCard extends StatelessWidget {
  const _LookCard({
    required this.look,
    required this.selected,
    required this.onTap,
  });

  final AppLook look;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final accent = context.accent;
    final radius = BorderRadius.circular(AppRadii.card);
    return SpringPressable(
      key: ValueKey('look-${look.id}'),
      onTap: () {
        Haptics.selection();
        onTap();
      },
      haptic: false,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      semanticLabel: look.title,
      excludeChildSemantics: true,
      growth: -4,
      borderRadius: radius,
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          GlassPanel(
            borderRadius: radius,
            padding: const EdgeInsets.fromLTRB(6, 16, 6, 12),
            child: Column(
              children: [
                LookPicture(look, size: 60),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  look.title,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.body(
                    fontSize: 14,
                    height: 1.2,
                    fontWeight: FontWeight.w600,
                  ).copyWith(color: context.inkColor),
                ),
              ],
            ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedOpacity(
                opacity: selected ? 1 : 0,
                duration: Motion.of(context)(AppDurations.fast),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: radius,
                    border: Border.all(color: accent.border, width: 2),
                  ),
                  child: Align(
                    alignment: AlignmentDirectional.topEnd,
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.sm),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: accent.fill,
                          shape: BoxShape.circle,
                        ),
                        child: SizedBox.square(
                          dimension: 20,
                          child: Icon(
                            AppIcons.check,
                            size: 13,
                            color: accent.onFill,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
