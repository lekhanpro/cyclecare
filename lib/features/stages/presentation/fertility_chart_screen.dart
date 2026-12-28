import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/platform/hand_out.dart';
import '../../../core/providers/app_settings_provider.dart';
import '../../../core/providers/today_provider.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/units.dart';
import '../../../widgets/swipe_pages.dart';
import '../../../widgets/widgets.dart';
import '../../pregnancy/presentation/care_widgets.dart';
import '../../system/domain/app_look.dart';
import '../../tracking/application/cycle_tracker_controller.dart';
import '../../tracking/application/life_stage_provider.dart';
import '../../tracking/application/log_preferences_controller.dart';
import '../../tracking/domain/life_stage.dart';
import '../domain/fertility_chart.dart';
import 'fertility_chart_painter.dart';
import 'stage_widgets.dart';

/// Whether the fertility chart belongs to the person's life right now.
/// Never in pregnancy, after a birth or loss, or in first period mode.
bool fertilityChartAllowed(EstimatePolicy policy) =>
    policy.pause != EstimatePause.pregnancy &&
    policy.pause != EstimatePause.postpartum &&
    !policy.firstPeriods;

/// Temperature, ovulation tests, mucus and sex on the same days, one cycle
/// per page. Swipe, or use the arrows, to move between cycles.
class FertilityChartScreen extends ConsumerStatefulWidget {
  const FertilityChartScreen({super.key});

  static const title = 'Fertility chart';

  @override
  ConsumerState<FertilityChartScreen> createState() =>
      _FertilityChartScreenState();
}

class _FertilityChartScreenState extends ConsumerState<FertilityChartScreen> {
  int? _index;
  int? _selected;
  bool _asList = false;
  bool _exporting = false;
  final _exportKey = GlobalKey(debugLabel: 'fertility-chart');

  void _go(int index, int count) => setState(() {
    _index = index.clamp(0, count - 1);
    _selected = null;
  });

  @override
  Widget build(BuildContext context) {
    final policy = ref.watch(estimatePolicyProvider);
    if (!fertilityChartAllowed(policy)) {
      return const StageUnavailable();
    }
    if (ref.watch(logPrivacyProvider)) {
      return const GlassPageScaffold(
        title: FertilityChartScreen.title,
        children: [
          SectionGap(),
          CareCard(
            title: 'Hidden while private sections are hidden',
            lines: [
              'Fertility signs, tests and sex are private sections. Turn off '
                  '"Hide private" in the log to see this chart.',
            ],
          ),
        ],
      );
    }
    final tracker = ref.watch(cycleTrackerControllerProvider).valueOrNull;
    final today = ref.watch(todayProvider);
    final fahrenheit =
        ref.watch(appSettingsSyncProvider.select((s) => s.units)).temperature ==
        TemperatureUnit.fahrenheit;
    final cycles = tracker == null
        ? const <FertilityChartCycle>[]
        : buildFertilityCycles(
            periods: tracker.periods,
            logs: tracker.logs,
            today: today,
          );
    if (cycles.isEmpty) {
      return const GlassPageScaffold(
        title: FertilityChartScreen.title,
        children: [
          StageHeader(
            scene: ArtScene.notebook,
            tone: AppTone.teal,
            intro: 'Record a period to start your first chart.',
          ),
        ],
      );
    }
    final index = (_index ?? cycles.length - 1).clamp(0, cycles.length - 1);
    final cycle = cycles[index];
    final showShift = policy.fertility;
    final format = DateFormat.MMMd();

    return GlassPageScaffold(
      title: FertilityChartScreen.title,
      actions: [
        IconButton(
          tooltip: 'Share this chart as a picture',
          onPressed: _exporting ? null : () => _export(cycle),
          icon: const Icon(AppIcons.share),
        ),
      ],
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Earlier cycle',
              onPressed: index == 0
                  ? null
                  : () => _go(index - 1, cycles.length),
              icon: const Icon(AppIcons.back),
            ),
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Text(
                  '${format.format(cycle.start)} to ${format.format(cycle.end)}'
                  '${cycle.complete ? '' : ', so far'}',
                  textAlign: TextAlign.center,
                  style: careTitle(context, size: 15),
                ),
              ),
            ),
            IconButton(
              tooltip: 'Later cycle',
              onPressed: index == cycles.length - 1
                  ? null
                  : () => _go(index + 1, cycles.length),
              icon: const Icon(AppIcons.forward),
            ),
          ],
        ),
        Text(
          'Cycle ${index + 1} of ${cycles.length}, ${cycle.length} days',
          textAlign: TextAlign.center,
          style: careBody(context, size: 13),
        ),
        const SizedBox(height: AppSpacing.md),
        SegmentedTabs<bool>(
          semanticLabel: 'Show this cycle as',
          segments: const [
            SegmentOption(value: false, label: 'Chart'),
            SegmentOption(value: true, label: 'List'),
          ],
          value: _asList,
          onChanged: (v) => setState(() => _asList = v),
        ),
        const SizedBox(height: AppSpacing.md),
        if (_asList)
          _DayList(cycle: cycle, fahrenheit: fahrenheit)
        else
          SwipePages(
            index: index,
            count: cycles.length,
            onChanged: (i) => _go(i, cycles.length),
            builder: (context, i) => _ChartCard(
              boundaryKey: i == index ? _exportKey : null,
              cycle: cycles[i],
              showShift: showShift,
              fahrenheit: fahrenheit,
              selected: i == index ? _selected : null,
              onSelect: (day) => setState(() => _selected = day),
            ),
          ),
        const SizedBox(height: AppSpacing.md),
        if (!_asList)
          Text(
            _selected == null
                ? 'Tap a day to read it.'
                : 'Day $_selected: ${cycle.days.where((d) => d.cycleDay == _selected).firstOrNull?.describe(fahrenheit: fahrenheit) ?? 'nothing recorded'}.',
            style: careBody(context, size: 13),
          ),
        const SectionGap(),
        CareCard(
          title: 'What this cycle shows',
          lines: [
            if (showShift)
              ...chartReading(cycle)
            else
              'Fertility estimates are off, so the cover line and shift are '
                  'not drawn. Your records are all here.',
          ],
        ),
        const SectionGap(),
        _Key(showShift: showShift),
        const SectionGap(),
        Text(
          'A chart describes what you recorded. It cannot confirm ovulation '
          'and is not a way to prevent pregnancy.',
          style: careBody(context, size: 13),
        ),
        const SectionGap(),
        GlassGroup(
          padding: EdgeInsets.zero,
          dividerInset: AppSpacing.lg,
          children: [
            ListRow(
              title: 'The two weeks before a period',
              subtitle: 'What is known, and when a test is reliable',
              leading: const AppSymbol('pregnancy_test_not_taken', size: 36),
              showChevron: true,
              showDivider: false,
              onTap: () => context.push('/two-week-wait'),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _export(FertilityChartCycle cycle) async {
    // The chart must be on screen to be captured.
    if (_asList) setState(() => _asList = false);
    setState(() => _exporting = true);
    try {
      await WidgetsBinding.instance.endOfFrame;
      final boundary =
          _exportKey.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;
      if (boundary == null) throw StateError('No chart');
      final image = await boundary.toImage(pixelRatio: 3);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (bytes == null) throw StateError('No picture');
      final name =
          '${CurrentLook.value.fileName}-chart-${DateFormat('yyyy-MM-dd').format(cycle.start)}.png';
      if (kIsWeb) {
        await HandOut.file(
          bytes.buffer.asUint8List(),
          name: name,
          mime: 'image/png',
        );
        return;
      }
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}${Platform.pathSeparator}$name');
      await file.writeAsBytes(bytes.buffer.asUint8List(), flush: true);
      // Nothing leaves the phone unless the person picks where it goes.
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'image/png', name: name)],
          subject: 'Fertility chart',
        ),
      );
    } catch (_) {
      if (mounted) {
        showAppToast(
          context,
          message: 'Could not make the picture. Try again.',
          kind: ToastKind.error,
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }
}

/// The chart on a solid card, so an exported picture reads on its own.
class _ChartCard extends StatelessWidget {
  const _ChartCard({
    this.boundaryKey,
    required this.cycle,
    required this.showShift,
    required this.fahrenheit,
    required this.selected,
    required this.onSelect,
  });

  final GlobalKey? boundaryKey;
  final FertilityChartCycle cycle;
  final bool showShift;
  final bool fahrenheit;
  final int? selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final style = FertilityChartStyle.of(context, fahrenheit: fahrenheit);
    final format = DateFormat.yMMMd();
    return RepaintBoundary(
      key: boundaryKey,
      child: Container(
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: style.surface,
          borderRadius: BorderRadius.circular(AppRadii.card),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Cycle from ${format.format(cycle.start)}, ${cycle.length} days',
              style: careTitle(context, size: 14),
            ),
            const SizedBox(height: AppSpacing.sm),
            LayoutBuilder(
              builder: (context, box) => Semantics(
                image: true,
                label:
                    'Chart of this cycle, ${cycle.days.length} days recorded. '
                    '${showShift && cycle.hasShift ? 'Temperature shift from day ${cycle.shiftStart}. ' : ''}'
                    'Use the list for each day.',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (d) {
                    final plot = box.maxWidth - style.axis;
                    final day =
                        ((d.localPosition.dx - style.axis) /
                                plot *
                                cycle.length)
                            .floor() +
                        1;
                    onSelect(day.clamp(1, cycle.length));
                  },
                  child: CustomPaint(
                    size: Size(box.maxWidth, style.height),
                    painter: FertilityChartPainter(
                      cycle: cycle,
                      style: style,
                      showShift: showShift,
                      selected: selected,
                    ),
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

class _DayList extends StatelessWidget {
  const _DayList({required this.cycle, required this.fahrenheit});

  final FertilityChartCycle cycle;
  final bool fahrenheit;

  @override
  Widget build(BuildContext context) {
    if (cycle.isEmpty) {
      return Text('Nothing recorded in this cycle.', style: careBody(context));
    }
    final format = DateFormat.MMMd();
    return GlassGroup(
      dividerInset: 0,
      children: [
        for (final d in cycle.days.reversed)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
            child: Text(
              'Day ${d.cycleDay}, ${format.format(d.date)}: '
              '${d.describe(fahrenheit: fahrenheit)}'
              '${cycle.shiftDays.contains(d.cycleDay) ? ', part of the shift' : ''}',
              style: careBody(context).copyWith(color: context.inkColor),
            ),
          ),
      ],
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({required this.showShift});

  final bool showShift;

  @override
  Widget build(BuildContext context) => CareCard(
    title: 'Reading the chart',
    children: [
      const SymbolLine(
        symbol: 'temperature',
        text: 'Filled dots: temperature in usual conditions.',
        detail: 'Hollow dots were unusual or not noted, and do not count.',
      ),
      if (showShift)
        const SymbolLine(
          symbol: 'insights',
          text:
              'Dashed line: the cover line, on the highest of the six '
              'readings before a rise.',
          detail:
              'Ringed dots: three readings in a row at least 0.1 °C '
              'above it, the shift.',
        ),
      const SymbolLine(
        symbol: 'ovulation_test_positive',
        text: 'Triangle: positive ovulation test. Dash: other result.',
      ),
      const SymbolLine(
        symbol: 'discharge_egg_white',
        text: 'Bars: mucus, taller from dry to egg-white.',
      ),
      const SymbolLine(symbol: 'intimacy_partnered', text: 'Dot: sex.'),
    ],
  );
}
