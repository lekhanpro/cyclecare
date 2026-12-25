// The input controls and indicators: values, semantics and large text.

import 'package:cyclecare/core/theme/cyclecare_theme.dart';
import 'package:cyclecare/widgets/widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(
  Widget child, {
  double textScale = 1,
  bool reduced = false,
  bool dark = false,
}) => MaterialApp(
  theme: dark
      ? AppTheme.dark(AppPalette.pinkRose.seed)
      : AppTheme.light(AppPalette.pinkRose.seed),
  home: Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(
        textScaler: TextScaler.linear(textScale),
        disableAnimations: reduced,
      ),
      child: Scaffold(body: Center(child: child)),
    ),
  ),
);

/// Holds a value for a control under test.
class _Holder<T> extends StatefulWidget {
  const _Holder(this.initial, this.builder);
  final T initial;
  final Widget Function(T value, ValueChanged<T> set) builder;

  @override
  State<_Holder<T>> createState() => _HolderState<T>();
}

class _HolderState<T> extends State<_Holder<T>> {
  late T value = widget.initial;
  @override
  Widget build(BuildContext context) =>
      widget.builder(value, (v) => setState(() => value = v));
}

void main() {
  group('GlassSlider', () {
    Widget slider(List<double> seen) => _host(
      SizedBox(
        width: 326,
        child: _Holder<double>(
          5,
          (value, set) => GlassSlider(
            value: value,
            max: 10,
            divisions: 10,
            semanticLabel: 'Pain',
            semanticValue: (v) => '${v.round()} of 10',
            onChanged: (v) {
              seen.add(v);
              set(v);
            },
          ),
        ),
      ),
    );

    testWidgets('steps through each division as it is dragged', (tester) async {
      final seen = <double>[];
      await tester.pumpWidget(slider(seen));
      final centre = tester.getCenter(find.byType(GlassSlider));
      final gesture = await tester.startGesture(centre);
      for (var i = 0; i < 9; i++) {
        await gesture.moveBy(const Offset(10, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await gesture.up();
      await tester.pumpAndSettle();
      expect(seen, [6, 7, 8]);
    });

    testWidgets('jumps to a tapped point', (tester) async {
      final seen = <double>[];
      await tester.pumpWidget(slider(seen));
      await tester.tapAt(
        tester.getTopLeft(find.byType(GlassSlider)) + const Offset(43, 24),
      );
      await tester.pumpAndSettle();
      expect(seen, [1]);
    });

    testWidgets('speaks its value and steps for a screen reader', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final seen = <double>[];
      await tester.pumpWidget(slider(seen));
      expect(
        tester.getSemantics(find.byType(GlassSlider)),
        matchesSemantics(
          label: 'Pain',
          value: '5 of 10',
          increasedValue: '6 of 10',
          decreasedValue: '4 of 10',
          isSlider: true,
          hasEnabledState: true,
          isEnabled: true,
          hasIncreaseAction: true,
          hasDecreaseAction: true,
        ),
      );
      semantics.dispose();
    });
  });

  group('NumberStepper', () {
    Widget stepper(List<num> seen, {num? initial}) => _host(
      _Holder<num?>(
        initial,
        (value, set) => NumberStepper(
          value: value,
          min: 0,
          max: 12,
          initial: 6,
          semanticLabel: 'Glasses of water',
          onChanged: (v) {
            seen.add(v);
            set(v);
          },
        ),
      ),
    );

    testWidgets('an unset value reads as not set, never as zero', (
      tester,
    ) async {
      final seen = <num>[];
      await tester.pumpWidget(stepper(seen));
      expect(find.text('Not set'), findsOneWidget);
      expect(find.text('0'), findsNothing);
      await tester.tap(find.byIcon(AppIcons.plus));
      await tester.pumpAndSettle();
      expect(seen, [6]);
    });

    testWidgets('holding runs, and stops at the end of the range', (
      tester,
    ) async {
      final seen = <num>[];
      await tester.pumpWidget(stepper(seen, initial: 8));
      final gesture = await tester.startGesture(
        tester.getCenter(find.byIcon(AppIcons.plus)),
      );
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      await gesture.up();
      await tester.pumpAndSettle();
      expect(seen, [9, 10, 11, 12]);
    });

    testWidgets('letting go stops the run', (tester) async {
      final seen = <num>[];
      await tester.pumpWidget(stepper(seen, initial: 0));
      final gesture = await tester.startGesture(
        tester.getCenter(find.byIcon(AppIcons.plus)),
      );
      await tester.pump(const Duration(milliseconds: 700));
      await gesture.up();
      await tester.pump();
      final count = seen.length;
      expect(count, greaterThan(0));
      await tester.pump(const Duration(seconds: 2));
      expect(seen, hasLength(count));
      await tester.pumpAndSettle();
    });
  });

  group('ChoiceChipGroup', () {
    const flow = [
      Choice('light', 'Light', icon: AppIcons.flow, level: 0.33),
      Choice('medium', 'Medium', icon: AppIcons.flow, level: 0.66),
      Choice('heavy', 'Heavy', icon: AppIcons.flow, level: 1),
    ];

    testWidgets('single choice replaces, and can be taken back', (
      tester,
    ) async {
      final seen = <Set<String>>[];
      await tester.pumpWidget(
        _host(
          _Holder<Set<String>>(
            const {},
            (value, set) => ChoiceChipGroup<String>(
              single: true,
              columns: 3,
              choices: flow,
              selected: value,
              onChanged: (v) {
                seen.add(v);
                set(v);
              },
            ),
          ),
        ),
      );
      await tester.tap(find.text('Light'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Heavy'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Heavy'));
      await tester.pumpAndSettle();
      expect(seen, [
        {'light'},
        {'heavy'},
        <String>{},
      ]);
    });

    testWidgets('tiles use fewer columns for larger text', (tester) async {
      tester.view.physicalSize = const Size(320, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _host(
          ChoiceChipGroup<String>(
            columns: 4,
            choices: flow,
            selected: const {'light'},
            onChanged: (_) {},
          ),
          textScale: 2,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        tester.getTopLeft(find.text('Heavy')).dy,
        greaterThan(tester.getTopLeft(find.text('Medium')).dy),
      );
    });
  });

  group('GlassButton', () {
    testWidgets('a busy button keeps its place and ignores taps', (
      tester,
    ) async {
      var taps = 0;
      Widget button(GlassButtonState state) => _host(
        GlassButton(label: 'Save', state: state, onPressed: () => taps++),
      );
      await tester.pumpWidget(button(GlassButtonState.idle));
      final size = tester.getSize(find.byType(GlassButton));
      await tester.tap(find.text('Save'));
      expect(taps, 1);

      await tester.pumpWidget(button(GlassButtonState.loading));
      await tester.pump(const Duration(seconds: 1));
      expect(tester.getSize(find.byType(GlassButton)), size);
      await tester.tap(find.byType(GlassButton), warnIfMissed: false);
      expect(taps, 1);

      await tester.pumpWidget(button(GlassButtonState.success));
      await tester.pumpAndSettle();
      expect(find.byIcon(AppIcons.check), findsOneWidget);
      expect(tester.getSize(find.byType(GlassButton)), size);
    });

    testWidgets('every kind fits 200% text on a narrow phone', (tester) async {
      tester.view.physicalSize = const Size(320, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        _host(
          Column(
            children: [
              for (final kind in GlassButtonKind.values)
                GlassButton(
                  label: 'Save my check-in',
                  icon: AppIcons.check,
                  kind: kind,
                  expand: true,
                  onPressed: () {},
                ),
            ],
          ),
          textScale: 2,
        ),
      );
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('a number is never split over two lines', (tester) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      _host(
        const Row(
          children: [
            for (var i = 0; i < 4; i++)
              Expanded(
                child: StatTile(label: 'Days', value: '143'),
              ),
          ],
        ),
        textScale: 2,
      ),
    );
    for (final element in find.text('143').evaluate()) {
      final text = element.renderObject! as RenderParagraph;
      expect(
        text
            .getBoxesForSelection(
              const TextSelection(baseOffset: 0, extentOffset: 3),
            )
            .map((b) => b.top)
            .toSet(),
        hasLength(1),
      );
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('a stat grid uses fewer columns for larger text', (tester) async {
    Future<double> dy(double scale) async {
      await tester.pumpWidget(
        _host(
          const SizedBox(
            width: 340,
            child: StatGrid(
              columns: 3,
              children: [
                StatTile(label: 'Average cycle', value: '28', unit: 'days'),
                StatTile(label: 'Average period', value: '5', unit: 'days'),
                StatTile(label: 'Variation', value: 'Not enough yet'),
              ],
            ),
          ),
          textScale: scale,
        ),
      );
      expect(tester.takeException(), isNull);
      return tester.getTopLeft(find.text('Variation')).dy -
          tester.getTopLeft(find.text('Average cycle')).dy;
    }

    expect(await dy(1), 0);
    expect(await dy(2), greaterThan(50));
  });

  testWidgets('undo stays for six seconds and then goes', (tester) async {
    var undone = 0;
    await tester.pumpWidget(
      _host(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showUndoToast(
              context,
              message: 'Entry deleted',
              onUndo: () => undone++,
            ),
            child: const Text('Delete'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Delete'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 5));
    expect(find.text('Undo'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(undone, 1);
    expect(find.text('Undo'), findsNothing);

    await tester.tap(find.text('Delete'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    expect(find.text('Undo'), findsNothing);
    expect(undone, 1);
  });

  testWidgets('a shimmer is still under reduced motion', (tester) async {
    Widget page({required bool reduced}) => _host(
      const SkeletonShimmer(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [ShimmerBlock(width: 120), LoadingSkeleton(width: 80)],
        ),
      ),
      reduced: reduced,
    );
    await tester.pumpWidget(page(reduced: false));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.binding.hasScheduledFrame, isTrue);
    await tester.pumpWidget(page(reduced: true));
    await tester.pumpAndSettle();
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('a ring and a range say themselves in words', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      _host(
        const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ProgressRing(
              value: null,
              semanticLabel: 'Not enough data yet',
              child: Text('?'),
            ),
            RangeBar(
              start: 0.4,
              end: 0.6,
              likely: 0.5,
              startLabel: 'Dec 14',
              endLabel: 'Dec 18',
              semanticLabel: 'Estimated between December 14 and 18',
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Not enough data yet'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Estimated between December 14 and 18'),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('the slider takes arrow keys', (tester) async {
    double value = 5;
    await tester.pumpWidget(
      _host(
        SizedBox(
          width: 300,
          child: GlassSlider(
            value: value,
            max: 10,
            divisions: 10,
            semanticLabel: 'Pain',
            onChanged: (v) => value = v,
          ),
        ),
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    expect(value, 6);
  });
}
