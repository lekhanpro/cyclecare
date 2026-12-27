import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/app_settings_provider.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/calendar_day.dart';
import '../../../widgets/widgets.dart';
import '../../tracking/application/cycle_tracker_controller.dart';
import '../application/companion_providers.dart';
import '../domain/companion_day.dart';
import '../domain/garden.dart';
import '../domain/sky.dart';
import 'baked_scenery.dart';
import 'bed_painter.dart';
import 'garden_art.dart';
import 'scene_palette.dart';

String _date(DateTime day, DateTime today) =>
    DateFormat(day.year == today.year ? 'd MMMM' : 'd MMMM y').format(day);

/// Every bed: swipe for the ones before, tap a plant for its day, or read the
/// same days as a list.
class GardenScreen extends ConsumerStatefulWidget {
  const GardenScreen({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(
    context,
    rootNavigator: true,
  ).push(MaterialPageRoute<void>(builder: (_) => const GardenScreen()));

  @override
  ConsumerState<GardenScreen> createState() => _GardenScreenState();
}

class _GardenScreenState extends ConsumerState<GardenScreen> {
  final _pages = PageController();
  int _page = 0;
  bool? _list;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  void _turn(int to) {
    final motion = Motion.of(context);
    if (motion.reduced) {
      _pages.jumpToPage(to);
    } else {
      _pages.animateToPage(
        to,
        duration: AppDurations.modal,
        curve: AppCurves.inOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final beds = ref.watch(gardenProvider);
    final day = ref.watch(companionDayProvider);
    // A screen reader starts with the list: a picture cannot be read.
    final list = _list ?? MediaQuery.accessibleNavigationOf(context);
    final page = _page.clamp(0, beds.isEmpty ? 0 : beds.length - 1);
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: const GlassAppBar(title: Text('Your garden')),
      body: day == null || beds.isEmpty
          ? const Padding(
              padding: EdgeInsets.all(AppSpacing.xxl),
              child: SkeletonListRows(),
            )
          : LayoutBuilder(
              builder: (context, box) {
                final gutter = AppLayout.pageGutterFor(box.maxWidth);
                return Column(
                  children: [
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        gutter,
                        AppSpacing.sm,
                        gutter,
                        AppSpacing.sm,
                      ),
                      child: SegmentedTabs<bool>(
                        semanticLabel: 'Show as',
                        segments: const [
                          SegmentOption(value: false, label: 'Garden'),
                          SegmentOption(value: true, label: 'List'),
                        ],
                        value: list,
                        onChanged: (v) => setState(() => _list = v),
                      ),
                    ),
                    if (list)
                      Expanded(
                        child: _DayList(beds: beds, day: day, gutter: gutter),
                      )
                    else ...[
                      _Turner(
                        bed: beds[page],
                        onEarlier: page < beds.length - 1
                            ? () => _turn(page + 1)
                            : null,
                        onLater: page > 0 ? () => _turn(page - 1) : null,
                      ),
                      Expanded(
                        child: PageView.builder(
                          controller: _pages,
                          // The newest bed is on the right, and the past to
                          // its left, as on a calendar.
                          reverse: true,
                          itemCount: beds.length,
                          onPageChanged: (i) => setState(() => _page = i),
                          itemBuilder: (context, i) =>
                              _BedPage(bed: beds[i], day: day, gutter: gutter),
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
    );
  }
}

class _Turner extends StatelessWidget {
  const _Turner({
    required this.bed,
    required this.onEarlier,
    required this.onLater,
  });
  final GardenBed bed;
  final VoidCallback? onEarlier;
  final VoidCallback? onLater;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
    child: Row(
      children: [
        GlassIconButton(
          icon: AppIcons.back,
          semanticLabel: 'Earlier bed',
          onTap: onEarlier,
        ),
        Expanded(
          child: Semantics(
            liveRegion: true,
            child: Column(
              children: [
                Text(
                  bed.title,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.title3.copyWith(
                    fontFamily: AppFonts.serif,
                    color: context.inkColor,
                  ),
                ),
                Text(
                  bed.dates,
                  textAlign: TextAlign.center,
                  style: AppTextStyles.footnote.copyWith(
                    color: context.mutedColor,
                  ),
                ),
              ],
            ),
          ),
        ),
        GlassIconButton(
          icon: AppIcons.forward,
          semanticLabel: 'Later bed',
          onTap: onLater,
        ),
      ],
    ),
  );
}

class _BedPage extends ConsumerStatefulWidget {
  const _BedPage({required this.bed, required this.day, required this.gutter});
  final GardenBed bed;
  final CompanionDay day;
  final double gutter;

  @override
  ConsumerState<_BedPage> createState() => _BedPageState();
}

class _BedPageState extends ConsumerState<_BedPage> with UsesGardenArt {
  @override
  Widget build(BuildContext context) {
    final bed = widget.bed;
    final fact = bed.isCurrent ? gardenFact(widget.day) : null;
    // Always by daylight: this is where the records are read.
    final palette = ScenePalette.of(SkyBand.day, dark: context.isDark);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        widget.gutter,
        AppSpacing.md,
        widget.gutter,
        AppSpacing.xxl + MediaQuery.paddingOf(context).bottom,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (fact != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.md),
                  child: Text(
                    fact,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.subheadline.copyWith(
                      color: context.inkColor,
                    ),
                  ),
                ),
              LayoutBuilder(
                builder: (context, box) {
                  final layout = BedLayout(box.maxWidth, bed.length);
                  final n = bed.plants.length;
                  return Semantics(
                    container: true,
                    label:
                        '${bed.title}, $n ${n == 1 ? 'plant' : 'plants'}. '
                        'Choose List above to read them.',
                    child: ExcludeSemantics(
                      child: SizedBox(
                        height: layout.height,
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: BakedScenery(
                                painter: BedPainter(
                                  bed: bed,
                                  day: widget.day,
                                  palette: palette,
                                  phases: PhaseColors.of(context),
                                  art: art,
                                  layout: layout,
                                ),
                              ),
                            ),
                            for (final plant in bed.plants)
                              Positioned.fromRect(
                                rect: Rect.fromCenter(
                                  center:
                                      layout.plantAt(plant) -
                                      const Offset(0, 28),
                                  width: 64,
                                  height: 76,
                                ),
                                child: GestureDetector(
                                  key: ValueKey(
                                    'plant-${plant.date.month}-'
                                    '${plant.date.day}',
                                  ),
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () => showGardenDay(
                                    context,
                                    ref,
                                    plant,
                                    widget.day,
                                    bed,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The recorded days of every bed as rows, newest first.
class _DayList extends ConsumerWidget {
  const _DayList({required this.beds, required this.day, required this.gutter});
  final List<GardenBed> beds;
  final CompanionDay day;
  final double gutter;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = <(GardenBed, GardenPlant?)>[
      for (final bed in beds) ...[
        (bed, null),
        for (final plant in bed.plants.reversed) (bed, plant),
      ],
    ];
    return ListView.builder(
      padding: EdgeInsets.fromLTRB(
        gutter,
        0,
        gutter,
        AppSpacing.xxl + MediaQuery.paddingOf(context).bottom,
      ),
      itemCount: items.length,
      itemBuilder: (context, i) {
        final (bed, plant) = items[i];
        if (plant == null) {
          return MergeSemantics(
            child: Semantics(
              header: true,
              child: Padding(
                padding: const EdgeInsets.only(top: AppSpacing.lg),
                child: SectionHeader(title: bed.title, subtitle: bed.dates),
              ),
            ),
          );
        }
        return ListRow(
          title: bed.isCycle
              ? 'Day ${plant.day}, ${_date(plant.date, day.today)}'
              : _date(plant.date, day.today),
          subtitle: plant.record.describe(
            volume: ref.watch(appSettingsSyncProvider).units.volume,
          ),
          leading: GardenPicture.plant(plant.kind),
          onTap: () => showGardenDay(context, ref, plant, day, bed),
        );
      },
    );
  }
}

/// One day of the garden, and the way to its log.
Future<void> showGardenDay(
  BuildContext context,
  WidgetRef ref,
  GardenPlant plant,
  CompanionDay day,
  GardenBed bed,
) async {
  final phase = plant.phase;
  final open = await showAppSheet<bool>(
    context: context,
    title: bed.isCycle
        ? 'Day ${plant.day}, ${_date(plant.date, day.today)}'
        : _date(plant.date, day.today),
    child: Builder(
      builder: (sheet) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(child: GardenPicture.plant(plant.kind, size: 132)),
          const SizedBox(height: AppSpacing.md),
          Text(
            plant.record.describe(
              volume: ref.read(appSettingsSyncProvider).units.volume,
            ),
            textAlign: TextAlign.center,
            style: AppTextStyles.bodyText.copyWith(color: sheet.inkColor),
          ),
          if (phase != null)
            Text(
              '${phase.label} phase, estimated',
              textAlign: TextAlign.center,
              style: AppTextStyles.footnote.copyWith(color: sheet.mutedColor),
            ),
          const SizedBox(height: AppSpacing.xl),
          GlassButton(
            key: const ValueKey('garden-open-day'),
            label: 'Open this day',
            expand: true,
            onPressed: () => Navigator.pop(sheet, true),
          ),
        ],
      ),
    ),
  );
  if (open != true || !context.mounted) return;
  final router = GoRouter.of(context);
  try {
    await ref
        .read(cycleTrackerControllerProvider.notifier)
        .selectDate(calendarDay(plant.date));
  } catch (_) {
    if (context.mounted) {
      showAppToast(
        context,
        message: 'Could not open that day. Please try again.',
        kind: ToastKind.error,
      );
    }
    return;
  }
  if (!context.mounted) return;
  Navigator.of(context, rootNavigator: true).pop();
  router.go(AppRoutes.log);
}
