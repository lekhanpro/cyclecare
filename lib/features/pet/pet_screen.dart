import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/platform/system_appearance_sync.dart';
import '../../core/providers/today_provider.dart';
import '../../core/router/app_router.dart';
import '../../core/theme/cyclecare_theme.dart';
import '../../widgets/widgets.dart';
import '../settings/presentation/companion_settings_page.dart';
import '../tracking/application/cycle_tracker_controller.dart';
import 'application/companion_providers.dart';
import 'domain/companion_day.dart';
import 'domain/companion_notes.dart';
import 'domain/found_things.dart';
import 'domain/sky.dart';
import 'domain/temper.dart';
import 'pet_models.dart';
import 'pet_provider.dart';
import 'presentation/baked_scenery.dart';
import 'presentation/breathe_screen.dart';
import 'presentation/check_in_sheet.dart';
import 'presentation/companion_picker.dart';
import 'presentation/found_things.dart';
import 'presentation/garden_art.dart';
import 'presentation/garden_scene.dart';
import 'presentation/garden_screen.dart';
import 'presentation/pet_actor.dart';
import 'presentation/pet_controller.dart';
import 'presentation/scene_palette.dart';
import 'presentation/scenery_painter.dart';
import 'rig/pet_rig_engine.dart' show PetMood;

// ─────────────────────────────────────────────────────────────────────────────
// Care
//
// The garden, the companion that lives in it, and one thing to do: say how
// today is. The garden is a view of the records, so nothing here is a score,
// nothing runs out, and nothing is missing on a day without one.
//
// With the companion hidden the same tab holds the check-in, breathing and
// comfort, with no character and no garden.
// ─────────────────────────────────────────────────────────────────────────────

class PetScreen extends ConsumerWidget {
  const PetScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(petProvider);
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: switch (state.valueOrNull) {
        // Read from the phone in a few milliseconds: no spinner for that.
        null when state.isLoading => const SizedBox.expand(),
        null => const _CareWithCompanion(state: CompanionState()),
        final state when state.visible => _CareWithCompanion(state: state),
        _ => const _CareAlone(),
      },
    );
  }
}

/// Opens the check-in, and what follows from it.
Future<void> _checkIn(BuildContext context, WidgetRef ref) async {
  final result = await showCheckIn(context);
  if (!context.mounted || result == null) return;
  switch (result) {
    case CheckInResult.saved:
      showAppToast(context, message: 'Saved to today.');
    case CheckInResult.openLog:
      await _openLog(context, ref);
  }
}

Future<void> _openLog(BuildContext context, WidgetRef ref) async {
  try {
    await ref
        .read(cycleTrackerControllerProvider.notifier)
        .selectDate(ref.read(todayProvider));
  } catch (_) {
    // The log opens on the day it was last on.
  }
  if (context.mounted) context.go(AppRoutes.log);
}

Future<void> _save(BuildContext context, Future<void> Function() change) async {
  try {
    await change();
  } catch (_) {
    if (context.mounted) {
      showAppToast(
        context,
        message: 'Could not save. Please try again.',
        kind: ToastKind.error,
      );
    }
  }
}

class _CareWithCompanion extends ConsumerStatefulWidget {
  const _CareWithCompanion({required this.state});
  final CompanionState state;

  @override
  ConsumerState<_CareWithCompanion> createState() => _CareWithCompanionState();
}

class _CareWithCompanionState extends ConsumerState<_CareWithCompanion>
    with WidgetsBindingObserver {
  final _pet = PetController();
  bool _inView = false;
  DateTime? _visited;

  /// The last saved record the companion has answered.
  int _answered = 0;
  int _growth = 0;
  double _sinceLook = 0;
  late DateTime _now = ref.read(clockProvider)();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // The sky follows the hour without a timer of its own.
    _pet.onTick = (dt) {
      _sinceLook += dt;
      if (_sinceLook < 30) return;
      _sinceLook = 0;
      _look();
    };
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _look();
  }

  void _look() {
    final now = ref.read(clockProvider)();
    if (!mounted || now.hour == _now.hour) return;
    setState(() => _now = now);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Off on the other tabs, and while a page covers this one.
    final inView = TickerMode.valuesOf(context).enabled;
    if (inView && !_inView) {
      _visited = null;
      _now = ref.read(clockProvider)();
    }
    _inView = inView;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pet.dispose();
    super.dispose();
  }

  /// Once each time the tab comes into view, and when the day turns.
  void _arrive(CompanionDay day) {
    if (!_inView || _visited == day.today) return;
    _visited = day.today;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(petProvider.notifier).visit(day).catchError((Object _) {});
    });
  }

  void _answer(int saved, CompanionDay day) {
    if (!_inView || saved == _answered) return;
    _answered = saved;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _pet.answerRecord(gentle: day.gentle);
      if (day.loggedToday && !day.loss) setState(() => _growth++);
    });
  }

  void _openMenu(CompanionState state) {
    showAppSheet<void>(
      context: context,
      title: state.name,
      child: Builder(
        builder: (sheet) => GlassGroup(
          dividerInset: 56,
          children: [
            ListRow(
              key: const ValueKey('care-change'),
              icon: AppIcons.paw,
              title: 'Change companion',
              onTap: () {
                Navigator.pop(sheet);
                _change(state);
              },
            ),
            ListRow(
              icon: AppIcons.edit,
              title: 'Rename',
              onTap: () async {
                Navigator.pop(sheet);
                final name = await askCompanionName(context, state.name);
                if (name == null || !mounted) return;
                await _save(
                  context,
                  () => ref.read(petProvider.notifier).setPetName(name),
                );
              },
            ),
            ListRow(
              key: const ValueKey('care-found'),
              icon: AppIcons.box,
              title: 'Found things',
              onTap: () {
                Navigator.pop(sheet);
                Navigator.of(context, rootNavigator: true).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const FoundThingsScreen(),
                  ),
                );
              },
            ),
            ListRow(
              key: const ValueKey('care-options'),
              icon: AppIcons.sliders,
              title: 'Companion settings',
              onTap: () {
                Navigator.pop(sheet);
                CompanionSettingsPage.open(context);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _change(CompanionState state) async {
    final type = await showAppSheet<PetType>(
      context: context,
      title: 'Change companion',
      child: Builder(
        builder: (sheet) => CompanionPortraits(
          selected: state.type,
          onChanged: (type) => Navigator.pop(sheet, type),
        ),
      ),
    );
    if (type == null || !mounted) return;
    await _save(context, () => ref.read(petProvider.notifier).setPetType(type));
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final tracker = ref.watch(cycleTrackerControllerProvider);
    final day = ref.watch(companionDayProvider);
    final beds = ref.watch(gardenProvider);
    final saved = ref.watch(savedRecordProvider);
    final still = companionHoldsStill(context, state.motion);
    final band = SkyBand.at(_now);
    final mood = restingMood(day, _now);
    _pet.rest(mood, quiet: day?.loss ?? false);
    if (day != null) {
      _arrive(day);
      _answer(saved, day);
    }

    final find = day == null || day.loss
        ? null
        : foundThingsById[state.pendingFind];
    _pet.holding = find != null;

    final palette = ScenePalette.of(
      band,
      dark: context.isDark,
      gentle: day?.gentle ?? false,
    );
    final media = MediaQuery.of(context);
    final large = media.textScaler.scale(14) / 14 >= 1.5;
    final inset = media.padding.top;
    final sceneHeight =
        (large ? 300.0 : (media.size.height * .52).clamp(360.0, 520.0)) +
        inset * .6;
    const overlap = 30.0;
    final phase = day?.phase;

    return StatusBarScrim(
      // The sky carries its own light ink, so nothing fades in over it.
      clearUntil: sceneHeight * .5,
      child: ListView(
        padding: EdgeInsets.only(bottom: AppSpacing.xxl + media.padding.bottom),
        children: [
          SizedBox(
            height: sceneHeight - (large ? 0 : overlap),
            child: _SceneBars(
              palette: palette,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    height: sceneHeight,
                    child: GardenScene(
                      key: const ValueKey('care-scene'),
                      type: state.type,
                      controller: _pet,
                      band: band,
                      still: still,
                      gentle: day?.gentle ?? false,
                      tint: phase == null
                          ? null
                          : PhaseColors.of(context).phase(phase).fill,
                      plants: beds.isEmpty ? const [] : beds.first.plants,
                      today: day?.today,
                      growth: _growth,
                      placed: state.placed,
                      // Beside the companion, clear of a large name.
                      sun: large ? const Offset(.80, .46) : null,
                      held: find?.id,
                      semanticLabel: _spoken(state, day, mood),
                      semanticActions: {
                        const CustomSemanticsAction(label: 'Greet'): _pet.greet,
                        const CustomSemanticsAction(label: 'Open garden'): () =>
                            GardenScreen.open(context),
                        const CustomSemanticsAction(label: 'Breathe'): () =>
                            BreatheScreen.open(context),
                      },
                      onTapGround: () => GardenScreen.open(context),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    child: SafeArea(
                      bottom: false,
                      child: _SceneHeader(
                        name: state.name,
                        ink: palette.ink,
                        still: still,
                        onMotion: () => _save(
                          context,
                          () => ref
                              .read(petProvider.notifier)
                              .setMotion(
                                still
                                    ? CompanionMotion.play
                                    : CompanionMotion.pause,
                              ),
                        ),
                        onMenu: () => _openMenu(state),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          _Page(
            children: [
              if (large) const SizedBox(height: AppSpacing.lg),
              if (!state.introSeen)
                _Intro(state: state)
              else if (find != null)
                _BroughtBack(thing: find, name: state.name)
              else
                const _NoteCard(),
              if (tracker.hasError && day == null) ...[
                const SizedBox(height: AppSpacing.lg),
                InfoBanner(
                  icon: AppIcons.warning,
                  tone: AppColors.error,
                  message: 'Could not load your garden. Your records are safe.',
                  actionLabel: 'Try again',
                  onAction: () =>
                      ref.invalidate(cycleTrackerControllerProvider),
                ),
              ],
              if (day != null) ...[
                const SizedBox(height: AppSpacing.md),
                _DayLine(day: day),
                const SizedBox(height: AppSpacing.xs),
                ..._actions(state, day),
              ],
            ],
          ),
        ],
      ),
    );
  }

  List<Widget> _actions(CompanionState state, CompanionDay day) => [
    _CheckInButton(logged: day.loggedToday),
    const SizedBox(height: AppSpacing.md),
    // On a hard day or a period, comfort comes before anything else.
    if (day.gentle) ...[
      GlassButton(
        key: const ValueKey('care-comfort-first'),
        label: 'Comfort ideas',
        icon: AppIcons.hotFlash,
        kind: GlassButtonKind.tonal,
        expand: true,
        onPressed: () => context.push(AppRoutes.selfCare),
      ),
      const SizedBox(height: AppSpacing.md),
    ],
    GlassButton(
      key: const ValueKey('care-breathe'),
      label: 'Breathe with ${state.name}',
      icon: AppIcons.breath,
      kind: GlassButtonKind.tonal,
      expand: true,
      onPressed: () => BreatheScreen.open(context),
    ),
    _SmallThingCard(day: day, state: state),
    const SectionGap(large: true),
    _CareLinks(comfort: !day.gentle),
  ];

  static String _spoken(CompanionState state, CompanionDay? day, PetMood mood) {
    final doing = switch (mood) {
      PetMood.asleep => 'asleep',
      PetMood.sleepy => 'getting sleepy',
      _ => 'resting',
    };
    final label = day?.label;
    return '${state.name}, $doing in the garden.'
        '${label == null ? '' : ' $label.'}';
  }
}

/// Status bar icons that can be read on this sky. They go with the scene when
/// it is scrolled away. The bar at the foot of the screen lies over the page,
/// not the scene, so it keeps the app's own.
class _SceneBars extends StatelessWidget {
  const _SceneBars({required this.palette, required this.child});
  final ScenePalette palette;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final sky = SystemAppearanceSync.styleFor(dark: palette.isDark);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemAppearanceSync.styleFor(dark: context.isDark).copyWith(
        statusBarIconBrightness: sky.statusBarIconBrightness,
        statusBarBrightness: sky.statusBarBrightness,
      ),
      child: child,
    );
  }
}

/// Keeps a control apart for a screen reader. Without it the title and the
/// buttons beside it were read as one, as large as the scene.
class _OwnNode extends StatelessWidget {
  const _OwnNode({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Semantics(container: true, child: child);
}

/// The reading column under the scene.
class _Page extends StatelessWidget {
  const _Page({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: AppLayout.pageGutterFor(box.maxWidth),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      ),
    ),
  );
}

class _SceneHeader extends StatelessWidget {
  const _SceneHeader({
    required this.name,
    required this.ink,
    required this.still,
    required this.onMotion,
    required this.onMenu,
  });

  final String name;
  final Color ink;
  final bool still;
  final VoidCallback onMotion;
  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      AppLayout.pageGutterFor(MediaQuery.sizeOf(context).width),
      AppSpacing.xs,
      AppSpacing.md,
      0,
    ),
    child: Row(
      children: [
        Expanded(
          child: Semantics(
            container: true,
            header: true,
            child: Text(
              name,
              textScaler: MediaQuery.textScalerOf(
                context,
              ).clamp(maxScaleFactor: 1.3),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.heading(
                fontSize: 32,
              ).copyWith(fontFamily: AppFonts.serif, color: ink),
            ),
          ),
        ),
        _OwnNode(
          child: GlassIconButton(
            key: const ValueKey('care-motion'),
            icon: still ? AppIcons.play : AppIcons.pause,
            semanticLabel: still ? 'Play motion' : 'Pause motion',
            material: GlassMaterial.thick,
            onTap: onMotion,
          ),
        ),
        _OwnNode(
          child: GlassIconButton(
            key: const ValueKey('care-menu'),
            icon: AppIcons.sliders,
            semanticLabel: '$name, options',
            material: GlassMaterial.thick,
            onTap: onMenu,
          ),
        ),
      ],
    ),
  );
}

/// The slip of paper at the companion's feet.
class _Slip extends StatelessWidget {
  const _Slip({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => GlassPanel(
    material: GlassMaterial.thick,
    elevation: GlassElevation.resting,
    borderRadius: BorderRadius.circular(AppRadii.card),
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.xl,
      vertical: AppSpacing.lg,
    ),
    child: child,
  );
}

class _NoteCard extends ConsumerWidget {
  const _NoteCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final note = ref.watch(companionNoteProvider);
    if (note == null) return const SizedBox(height: 30);
    return _Slip(
      child: BlurSwap(
        child: Text(
          note.text,
          key: ValueKey(note.text),
          textAlign: TextAlign.center,
          style: AppTextStyles.heading(fontSize: 18).copyWith(
            fontFamily: AppFonts.serif,
            fontWeight: FontWeight.w400,
            height: 1.4,
            letterSpacing: 0,
            color: context.inkColor,
          ),
        ),
      ),
    );
  }
}

/// Something to pick up. It waits for as long as it takes.
class _BroughtBack extends ConsumerWidget {
  const _BroughtBack({required this.thing, required this.name});
  final FoundThing thing;
  final String name;

  @override
  Widget build(BuildContext context, WidgetRef ref) => _Slip(
    child: Column(
      children: [
        Text(
          '$name brought you something.',
          textAlign: TextAlign.center,
          style: AppTextStyles.subheadline.copyWith(color: context.mutedColor),
        ),
        const SizedBox(height: AppSpacing.sm),
        GardenPicture.thing(thing.id, size: 84),
        const SizedBox(height: AppSpacing.sm),
        Text(
          thing.name,
          textAlign: TextAlign.center,
          style: AppTextStyles.title3.copyWith(
            fontFamily: AppFonts.serif,
            color: context.inkColor,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          thing.line,
          textAlign: TextAlign.center,
          style: AppTextStyles.subheadline.copyWith(color: context.inkColor),
        ),
        const SizedBox(height: AppSpacing.md),
        GlassButton(
          key: const ValueKey('care-keep'),
          label: 'Keep it',
          kind: GlassButtonKind.tonal,
          compact: true,
          onPressed: () =>
              _save(context, () => ref.read(petProvider.notifier).keepFind()),
        ),
      ],
    ),
  );
}

/// Once, for someone who had a companion before: who they have, the other
/// three, and what is new. Nothing is changed without being asked.
class _Intro extends ConsumerWidget {
  const _Intro({required this.state});
  final CompanionState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pet = ref.read(petProvider.notifier);
    // The first version called everybody Luna.
    final misnamed = state.name == 'Luna' && state.type != PetType.bunny;
    final body = AppTextStyles.subheadline.copyWith(color: context.inkColor);
    return _Slip(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              'There is a garden now',
              style: AppTextStyles.title3.copyWith(
                fontFamily: AppFonts.serif,
                color: context.inkColor,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Each day you record grows a plant. Levels are gone. Your '
            'companion, its name and your records are still here.',
            style: body,
          ),
          const SizedBox(height: AppSpacing.lg),
          CompanionPortraits(
            selected: state.type,
            onChanged: (t) => _save(context, () => pet.setPetType(t)),
          ),
          if (misnamed) ...[
            const SizedBox(height: AppSpacing.lg),
            Text('Still called Luna?', style: body),
            const SizedBox(height: AppSpacing.xs),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: GlassButton(
                key: const ValueKey('intro-rename'),
                label: 'Call them ${state.type.defaultName}',
                kind: GlassButtonKind.tonal,
                compact: true,
                onPressed: () => _save(
                  context,
                  () => pet.setPetName(state.type.defaultName),
                ),
              ),
            ),
          ],
          if (state.found.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.lg),
            Text('${state.name} brought these from before.', style: body),
            const SizedBox(height: AppSpacing.sm),
            MergeSemantics(
              child: Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final id in state.found)
                    Semantics(
                      label: foundThingsById[id]?.name,
                      child: GardenPicture.thing(id, size: 44),
                    ),
                ],
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.lg),
          GlassButton(
            key: const ValueKey('intro-done'),
            label: 'Done',
            kind: GlassButtonKind.tonal,
            expand: true,
            onPressed: () => _save(context, pet.finishIntro),
          ),
        ],
      ),
    );
  }
}

class _DayLine extends StatelessWidget {
  const _DayLine({required this.day});
  final CompanionDay day;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      if (day.label case final label?)
        Text(
          label,
          style: AppTextStyles.subheadline.copyWith(color: context.mutedColor),
        )
      else
        const SizedBox.shrink(),
      GlassButton(
        key: const ValueKey('care-garden'),
        label: 'Your garden',
        kind: GlassButtonKind.quiet,
        compact: true,
        onPressed: () => GardenScreen.open(context),
      ),
    ],
  );
}

class _CheckInButton extends ConsumerWidget {
  const _CheckInButton({required this.logged});
  final bool logged;

  @override
  Widget build(BuildContext context, WidgetRef ref) => GlassButton(
    key: const ValueKey('care-check-in'),
    label: logged ? 'Add to today' : 'How are you today?',
    expand: true,
    onPressed: () => _checkIn(context, ref),
  );
}

/// One suggestion, to take, swap or ignore.
class _SmallThingCard extends ConsumerWidget {
  const _SmallThingCard({required this.day, required this.state});
  final CompanionDay day;
  final CompanionState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final done = state.questDay == dayKey(day.today) && state.questDone;
    final thing = smallThingToday(day, state);
    if (thing == null && !done) return const SizedBox.shrink();
    if (day.highPain || day.loss) return const SizedBox.shrink();
    final pet = ref.read(petProvider.notifier);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.xl),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'One small thing',
              style: AppTextStyles.footnote.copyWith(color: context.mutedColor),
            ),
            const SizedBox(height: AppSpacing.xs),
            Semantics(
              liveRegion: true,
              child: Text(
                done ? 'Done for today.' : '${thing!.text}.',
                style: AppTextStyles.headline.copyWith(color: context.inkColor),
              ),
            ),
            if (!done) ...[
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: AppSpacing.sm,
                children: [
                  GlassButton(
                    key: const ValueKey('small-thing-done'),
                    label: 'Did it',
                    kind: GlassButtonKind.tonal,
                    compact: true,
                    onPressed: () =>
                        _save(context, () => pet.didSmallThing(day)),
                  ),
                  if (nextSmallThing(day, state) != null)
                    GlassButton(
                      key: const ValueKey('small-thing-another'),
                      label: 'Another',
                      kind: GlassButtonKind.quiet,
                      compact: true,
                      onPressed: () =>
                          _save(context, () => pet.anotherSmallThing(day)),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _CareLinks extends StatelessWidget {
  const _CareLinks({this.comfort = true});
  final bool comfort;

  @override
  Widget build(BuildContext context) => GlassGroup(
    children: [
      if (comfort)
        ListRow(
          key: const ValueKey('care-comfort'),
          icon: AppIcons.hotFlash,
          title: 'Comfort ideas',
          showChevron: true,
          onTap: () => context.push(AppRoutes.selfCare),
        ),
      ListRow(
        icon: AppIcons.journal,
        title: 'Journal',
        showChevron: true,
        onTap: () => context.push(AppRoutes.journal),
      ),
      ListRow(
        icon: AppIcons.story,
        title: 'Past cycles',
        showChevron: true,
        onTap: () => context.push(AppRoutes.cycleReview),
      ),
    ],
  );
}

/// The tab without a companion: a view, the check-in, breathing and comfort.
class _CareAlone extends ConsumerStatefulWidget {
  const _CareAlone();

  @override
  ConsumerState<_CareAlone> createState() => _CareAloneState();
}

class _CareAloneState extends ConsumerState<_CareAlone> {
  @override
  Widget build(BuildContext context) {
    final day = ref.watch(companionDayProvider);
    final state = ref.watch(petProvider).valueOrNull ?? const CompanionState();
    final media = MediaQuery.of(context);
    final palette = ScenePalette.of(
      SkyBand.at(ref.read(clockProvider)()),
      dark: context.isDark,
      gentle: day?.gentle ?? false,
    );
    final height = 190.0 + media.padding.top;
    return ListView(
      padding: EdgeInsets.only(bottom: AppSpacing.xxl + media.padding.bottom),
      children: [
        SizedBox(
          height: height,
          child: _SceneBars(
            palette: palette,
            child: Stack(
              children: [
                Positioned.fill(
                  child: ExcludeSemantics(
                    child: BakedScenery(
                      painter: SceneryPainter(
                        palette: palette,
                        art: GardenArt.drawn,
                        horizon: .62,
                        sun: const Offset(.56, .40),
                      ),
                    ),
                  ),
                ),
                SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      AppLayout.pageGutterFor(media.size.width),
                      AppSpacing.xs,
                      AppSpacing.md,
                      0,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Semantics(
                            container: true,
                            header: true,
                            child: Text(
                              'Care',
                              textScaler: MediaQuery.textScalerOf(
                                context,
                              ).clamp(maxScaleFactor: 1.3),
                              style: AppTextStyles.heading(fontSize: 32)
                                  .copyWith(
                                    fontFamily: AppFonts.serif,
                                    color: palette.ink,
                                  ),
                            ),
                          ),
                        ),
                        _OwnNode(
                          child: GlassIconButton(
                            key: const ValueKey('care-options'),
                            icon: AppIcons.sliders,
                            semanticLabel: 'Care options',
                            material: GlassMaterial.thick,
                            onTap: () => CompanionSettingsPage.open(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        _Page(
          children: [
            const SizedBox(height: AppSpacing.lg),
            if (day?.label case final label?) ...[
              Text(
                label,
                style: AppTextStyles.subheadline.copyWith(
                  color: context.mutedColor,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
            ],
            _CheckInButton(logged: day?.loggedToday ?? false),
            const SizedBox(height: AppSpacing.md),
            GlassButton(
              label: 'Breathing and comfort',
              icon: AppIcons.breath,
              kind: GlassButtonKind.tonal,
              expand: true,
              onPressed: () => context.push(AppRoutes.selfCare),
            ),
            if (day != null) _SmallThingCard(day: day, state: state),
            const SectionGap(large: true),
            const _CareLinks(comfort: false),
          ],
        ),
      ],
    );
  }
}
