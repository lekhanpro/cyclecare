import 'dart:math' as math;

import 'package:cyclecare/core/theme/app_theme.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/cycle_phase_model.dart';
import 'package:cyclecare/features/tracking/domain/cycle_prediction_service.dart';
import 'package:cyclecare/features/tracking/domain/hormone_illustration.dart';
import 'package:cyclecare/features/tracking/presentation/home_cycle_dial.dart';
import 'package:cyclecare/features/tracking/presentation/home_hormone_chart.dart';
import 'package:cyclecare/features/tracking/presentation/home_status.dart';
import 'package:cyclecare/widgets/phase_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import '../shots/shot_harness.dart' show loadShotFonts;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// The design's fictional cycle: Oct 8 start, 28 days, today day 23.
CyclePhaseModel designModel({bool showFertileWindow = true, bool showOvulation = true}) {
  final today = DateTime(2025, 10, 30);
  final prediction = const CyclePredictionService().buildPrediction(
    periods: [
      for (var i = 0; i < 6; i++)
        CycleEvent(
          id: 'p$i',
          startDate: DateTime(2025, 10, 8 - 28 * i),
          endDate: DateTime(2025, 10, 12 - 28 * i),
        ),
    ],
    preferences: const CyclePreferences(averageCycleLength: 28, averagePeriodLength: 5),
    referenceDate: today,
  )!;
  return CyclePhaseModel.fromPrediction(
    prediction,
    today: today,
    showFertileWindow: showFertileWindow,
    showOvulation: showOvulation,
  );
}

Widget host(Widget child, {bool reducedMotion = false}) => MaterialApp(
      theme: AppTheme.light(const Color(0xFF793F58)),
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: reducedMotion),
          child: Scaffold(
            body: SingleChildScrollView(
              child: Padding(padding: const EdgeInsets.all(24), child: child),
            ),
          ),
        ),
      ),
    );

/// Parent that owns the shared selected day, like Home will.
class _Linked extends StatefulWidget {
  const _Linked({required this.model, this.dial = true, this.chart = false});

  final CyclePhaseModel model;
  final bool dial;
  final bool chart;

  @override
  State<_Linked> createState() => _LinkedState();
}

class _LinkedState extends State<_Linked> {
  late int day = widget.model.cycleDay;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          if (widget.dial)
            CycleDial(
              model: widget.model,
              status: const HomeStatus(
                moment: HomeMoment.ahead,
                before: 'Period in about',
                big: '6 days',
                detail: 'Estimated Nov 3 to 7',
                cycleDay: 23,
                canExplain: true,
              ),
              selectedDay: day == widget.model.dayToday ? null : day,
              onDayChanged: (d) =>
                  setState(() => day = d ?? widget.model.dayToday),
              onExplain: () {},
            ),
          if (widget.chart)
            HormoneChart(
              model: widget.model,
              selectedDay: day,
              onDayChanged: (d) => setState(() => day = d),
            ),
        ],
      );
}

void main() {
  testWidgets('compact enlarged chart range and cycle heading remain readable', (tester) async {
    await tester.runAsync(loadShotFonts);
    tester.view.physicalSize = const Size(320, 1400);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await tester.pumpWidget(host(_Linked(model: designModel(), chart: true), reducedMotion: true));
    await tester.pumpAndSettle();
    for (final label in ['Period in about', 'Full cycle', 'This phase']) {
      final text = find.text(label);
      expect(text, findsOneWidget);
      final paragraph = tester.renderObject<RenderParagraph>(text);
      expect(paragraph.didExceedMaxLines, isFalse, reason: label);
      expect(paragraph.size.height, greaterThan(0), reason: label);
      final widget = tester.widget<Text>(text);
      final longest = label.split(' ').reduce((a, b) => a.length >= b.length ? a : b);
      final word = TextPainter(text: TextSpan(text: longest, style: widget.style),
        textDirection: TextDirection.ltr, textScaler: const TextScaler.linear(2))..layout();
      expect(paragraph.size.width, greaterThanOrEqualTo(word.width - 1),
        reason: '$label must fit a complete word');
      word.dispose();
    }
    expect(tester.takeException(), isNull);
  });

  group('PhaseBar', () {
    testWidgets('segment widths follow the model fractions', (tester) async {
      final model = designModel();
      await tester.pumpWidget(host(SizedBox(width: 310, child: PhaseBar(model: model))));
      final widths = PhaseBar.segmentWidths(model, 310);
      const available = 310 - PhaseBar.segmentGap * 3;
      for (var i = 0; i < model.segments.length; i++) {
        final seg = model.segments[i];
        final size = tester.getSize(find.byKey(ValueKey('phase-bar-${seg.phase.name}')));
        expect(size.width, closeTo(widths[i], 0.01));
        expect(size.height, PhaseBar.trackHeight);
        if (seg.phase != CyclePhase.ovulation) {
          // The ovulation floor borrows only from the widest (luteal) segment.
          if (seg.phase != CyclePhase.luteal) {
            expect(size.width, closeTo(seg.fractionWidth * available, 0.01));
          }
        } else {
          expect(size.width, greaterThanOrEqualTo(PhaseBar.ovulationFloor));
        }
      }
    });

    testWidgets('hiding the fertile window removes its lane bar', (tester) async {
      await tester.pumpWidget(
          host(SizedBox(width: 310, child: PhaseBar(model: designModel()))));
      expect(find.byKey(const ValueKey('phase-lane-fertile')), findsOneWidget);
      expect(find.byKey(const ValueKey('phase-lane-pms')), findsOneWidget);

      await tester.pumpWidget(host(SizedBox(
          width: 310, child: PhaseBar(model: designModel(showFertileWindow: false)))));
      expect(find.byKey(const ValueKey('phase-lane-fertile')), findsNothing);
      expect(find.byKey(const ValueKey('phase-lane-pms')), findsOneWidget);
    });

    testWidgets('ovulation callout hides when ovulation is not shown', (tester) async {
      await tester.pumpWidget(host(SizedBox(
          width: 310, child: PhaseBar(model: designModel(showOvulation: false)))));
      expect(find.byKey(const ValueKey('phase-bar-ovulation-callout')), findsNothing);
    });

    testWidgets('one semantics label carries the spoken summary', (tester) async {
      final model = designModel();
      await tester.pumpWidget(host(SizedBox(width: 310, child: PhaseBar(model: model))));
      expect(find.bySemanticsLabel(model.spokenSummary), findsOneWidget);
    });

    testWidgets('tabs report selection and call back', (tester) async {
      final model = designModel();
      CyclePhase? tapped;
      await tester.pumpWidget(host(PhaseTabs(
        model: model,
        selected: CyclePhase.luteal,
        onSelected: (p) => tapped = p,
      )));
      await tester.tap(find.byKey(const ValueKey('phase-tab-follicular')));
      expect(tapped, CyclePhase.follicular);
      final luteal = tester.getSemantics(find.byKey(const ValueKey('phase-tab-luteal')));
      expect(luteal, containsSemantics(isSelected: true, isButton: true));
      expect(tester.getSize(find.byKey(const ValueKey('phase-tab-luteal'))).height,
          greaterThanOrEqualTo(54));
    });
  });

  group('CycleDial', () {
    CycleDialPainter painter(WidgetTester tester) => tester
        .widget<CustomPaint>(find.byKey(const ValueKey('cycle-dial-paint')))
        .painter! as CycleDialPainter;
    double angleOf(int day) => (day - 0.5) / 28 * 2 * math.pi;
    double angle(WidgetTester tester) =>
        painter(tester).angle.value % (2 * math.pi);

    /// Where the ring is at [day], on screen.
    Offset at(WidgetTester tester, int day) {
      final ring = find.byKey(const ValueKey('cycle-dial-ring'));
      final size = tester.getSize(ring).width;
      final a = angleOf(day) - math.pi / 2;
      return tester.getCenter(ring) +
          Offset(math.cos(a), math.sin(a)) *
              (CycleDialPainter.radius * size / CycleDialPainter.box);
    }

    testWidgets('the knob follows the finger and settles on the day', (tester) async {
      await tester.pumpWidget(host(_Linked(model: designModel())));
      expect(find.text('6 days'), findsOneWidget);

      final gesture = await tester.startGesture(at(tester, 23));
      await gesture.moveTo(at(tester, 14));
      await tester.pump();
      expect(find.text('Day 14'), findsOneWidget);
      // Exactly under the finger, with nothing to catch up on.
      expect(angle(tester), closeTo(angleOf(14), 0.01));
      await gesture.moveTo(at(tester, 8));
      await gesture.up();
      await tester.pumpAndSettle();
      expect(find.text('Day 8'), findsOneWidget);
      expect(angle(tester), closeTo(angleOf(8), 0.01));

      await tester.tap(find.byKey(const ValueKey('cycle-dial-today')));
      await tester.pumpAndSettle();
      expect(find.text('6 days'), findsOneWidget);
      expect(angle(tester), closeTo(angleOf(23), 0.01));
    });

    testWidgets('a vertical drag that misses the knob scrolls the page', (tester) async {
      tester.view.physicalSize = const Size(390, 500);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(host(Column(children: [
        _Linked(model: designModel()),
        const SizedBox(height: 900),
      ])));
      final scroll = tester.state<ScrollableState>(find.byType(Scrollable).first);
      // Along the side of the ring, where it used to be caught.
      await tester.dragFrom(at(tester, 8), const Offset(0, -120));
      await tester.pumpAndSettle();
      expect(scroll.position.pixels, greaterThan(60));
      expect(find.text('6 days'), findsOneWidget);

      scroll.position.jumpTo(0);
      await tester.pump();
      await tester.dragFrom(at(tester, 23), const Offset(0, -60));
      await tester.pumpAndSettle();
      expect(scroll.position.pixels, 0, reason: 'the knob keeps its touch');
    });

    testWidgets('a tap on the ring jumps there, keys step', (tester) async {
      await tester.pumpWidget(host(_Linked(model: designModel())));
      await tester.tapAt(at(tester, 5));
      await tester.pumpAndSettle();
      expect(find.text('Day 5'), findsOneWidget);
      final grab = await tester.startGesture(at(tester, 5));
      await grab.up();
      for (final (key, day) in [
        (LogicalKeyboardKey.home, 1),
        (LogicalKeyboardKey.arrowRight, 2),
        (LogicalKeyboardKey.end, 28),
      ]) {
        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
        expect(find.text('Day $day'), findsOneWidget);
      }
    });

    testWidgets('a screen reader hears the sentence first, then the ring', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(host(_Linked(model: designModel())));
      expect(
        find.bySemanticsLabel(RegExp('^Period in about 6 days. Estimated Nov 3 to 7')),
        findsOneWidget,
      );
      final ring = tester.getSemantics(find.bySemanticsLabel('Look at another cycle day'));
      expect(ring.value, contains('Day 23, Oct 30, luteal phase'));
      semantics.dispose();
    });

    testWidgets('reduced motion moves the knob at once', (tester) async {
      await tester.pumpWidget(host(_Linked(model: designModel()), reducedMotion: true));
      await tester.tapAt(at(tester, 10));
      await tester.pump();
      expect(angle(tester), closeTo(angleOf(10), 0.01));
    });

    testWidgets('otherwise the knob springs there', (tester) async {
      await tester.pumpWidget(host(_Linked(model: designModel())));
      await tester.tapAt(at(tester, 10));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 20));
      expect((angle(tester) - angleOf(10)).abs(), greaterThan(0.01));
      await tester.pumpAndSettle();
      expect(angle(tester), closeTo(angleOf(10), 0.01));
    });
  });

  group('HormoneChart', () {
    HormoneChartPainter painter(WidgetTester tester) => tester
        .widget<CustomPaint>(find.byKey(const ValueKey('hormone-chart-paint')))
        .painter! as HormoneChartPainter;

    testWidgets('focusing a hormone mutes the others and All resets', (tester) async {
      await tester.pumpWidget(host(_Linked(model: designModel(), dial: false, chart: true)));
      expect(painter(tester).focus, isNull);

      await tester.ensureVisible(find.byKey(const ValueKey('hormone-readout-lh')));
      await tester.tap(find.byKey(const ValueKey('hormone-readout-lh')));
      await tester.pumpAndSettle();
      final p = painter(tester);
      expect(p.focus, HormoneKind.lh);
      expect(p.isMuted(HormoneKind.estrogen), isTrue);
      expect(p.isMuted(HormoneKind.lh), isFalse);
      expect(find.text('LH pattern'), findsOneWidget);
      final lh = tester.getSemantics(find.byKey(const ValueKey('hormone-readout-lh')));
      expect(lh, containsSemantics(isSelected: true, isButton: true));

      await tester.ensureVisible(find.byKey(const ValueKey('hormone-all')));
      await tester.tap(find.byKey(const ValueKey('hormone-all')));
      await tester.pumpAndSettle();
      expect(painter(tester).focus, isNull);
      expect(find.text('Luteal phase'), findsOneWidget);
    });

    testWidgets('scrubbing the plot follows the pointer at once', (tester) async {
      await tester.pumpWidget(host(_Linked(model: designModel(), dial: false, chart: true)));
      final stage = find.byKey(const ValueKey('hormone-chart-stage'));
      final rect = tester.getRect(stage);
      // Day 1 sits at x = 35 / 336 of the width.
      await tester.tapAt(Offset(rect.left + rect.width * 35 / 336 + 1, rect.center.dy));
      await tester.pump();
      expect(painter(tester).day, 1);
      expect(find.text('Day 1 · Menstrual'), findsOneWidget);
    });

    testWidgets('dial and chart share the selected day', (tester) async {
      await tester.pumpWidget(host(_Linked(model: designModel(), chart: true)));
      // The dial is a painted ring now, not a Slider: report day 16 the way
      // dragging it does.
      tester.widget<CycleDial>(find.byType(CycleDial)).onDayChanged!(16);
      await tester.pumpAndSettle();
      // Ovulation is the next start (Nov 5) minus the typical 13-day luteal
      // phase: Oct 23, cycle day 16.
      expect(painter(tester).day, 16);
      expect(find.text('Day 16 · Ovulation'), findsOneWidget);
    });

    testWidgets('never renders a unit or a concentration number', (tester) async {
      await tester.pumpWidget(host(_Linked(model: designModel(), dial: false, chart: true)));
      final unit = RegExp(r'\b(pg|ng|ml|iu|miu|nmol|pmol)\b|/(ml|l)\b|%',
          caseSensitive: false);
      final readouts = <String>[];
      for (final k in HormoneKind.values) {
        final node =
            tester.getSemantics(find.byKey(ValueKey('hormone-readout-${k.name}')));
        readouts.add(node.label);
        expect(node.label, isNot(matches(RegExp(r'\d'))));
      }
      for (final t in tester.widgetList<Text>(find.byType(Text))) {
        expect(t.data ?? '', isNot(matches(unit)), reason: t.data);
      }
      for (final r in readouts) {
        expect(r, contains('in the illustration'));
      }
      expect(find.text('Educational illustration, not your measured hormone levels.'),
          findsOneWidget);
    });

    testWidgets('This phase zoom narrows the plot to the selected phase',
        (tester) async {
      await tester.pumpWidget(host(_Linked(model: designModel(), dial: false, chart: true)));
      await tester.tap(find.text('This phase'));
      await tester.pumpAndSettle();
      final p = painter(tester);
      // Today (day 23) is luteal, which runs from the day after ovulation
      // (day 16 with the 13-day luteal default) to day 28; the zoom keeps
      // the ovulation day as its leading edge.
      expect(p.from, 16);
      expect(p.to, 28);
    });
  });
}
