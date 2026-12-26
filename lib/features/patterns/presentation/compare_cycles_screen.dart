import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/today_provider.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../tracking/application/cycle_tracker_controller.dart';
import '../../tracking/application/life_stage_provider.dart';
import '../../tracking/application/log_preferences_controller.dart';
import '../../tracking/domain/cycle_models.dart';
import '../domain/cycle_compare.dart';
import '../domain/cycle_quiet.dart';
import 'pattern_symbols.dart';

/// The records behind the page. Null while they load.
final compareSourceProvider = Provider<CompareSource?>((ref) {
  final tracker = ref.watch(cycleTrackerControllerProvider).valueOrNull;
  if (tracker == null) return null;
  return CompareSource(
    periods: tracker.periods,
    logs: tracker.logs,
    preferences: tracker.preferences,
    today: ref.watch(todayProvider),
    includePrivate: !ref.watch(logPrivacyProvider),
  );
});

/// The first side is rose, the second blue, everywhere on the page.
const _firstTone = AppTone.rose;
const _secondTone = AppTone.blue;

String choiceLabel(CycleChoice choice) => switch (choice.kind) {
  CompareKind.current => 'This cycle',
  CompareKind.usual => 'Usual',
  CompareKind.finished => DateFormat.MMMd().format(choice.start!),
};

String _choiceSpoken(CycleChoice choice) => switch (choice.kind) {
  CompareKind.current =>
    'This cycle, from ${DateFormat.MMMMd().format(choice.start!)}, '
        'day ${choice.length} today',
  CompareKind.usual => 'Your usual, from finished cycles',
  CompareKind.finished =>
    'Cycle from ${DateFormat.yMMMMd().format(choice.start!)}, '
        '${choice.length} days',
};

/// Two cycles, or this one against the usual, side by side by cycle day.
class CompareCyclesScreen extends ConsumerStatefulWidget {
  const CompareCyclesScreen({super.key});

  @override
  ConsumerState<CompareCyclesScreen> createState() =>
      _CompareCyclesScreenState();
}

class _CompareCyclesScreenState extends ConsumerState<CompareCyclesScreen> {
  CycleChoice? _first;
  CycleChoice? _second;

  @override
  Widget build(BuildContext context) {
    final source = ref.watch(compareSourceProvider);
    final quiet = cyclesAreQuiet(ref.watch(estimatePolicyProvider));
    return GlassPageScaffold(
      title: 'Compare cycles',
      children: [
        if (quiet)
          const EmptyStateView(
            icon: AppIcons.pauseCircle,
            title: 'Resting for now',
            message:
                'Cycle comparisons rest while cycles are paused. Your '
                'records are kept.',
          )
        else if (source == null)
          const SkeletonListRows(semanticLabel: 'Loading your cycles')
        else
          ..._content(source),
      ],
    );
  }

  List<Widget> _content(CompareSource source) {
    final choices = source.choices;
    final defaults = choices.defaults;
    if (defaults == null) {
      return const [
        EmptyStateView(
          icon: AppIcons.compare,
          title: 'Two cycles to compare',
          message:
              'Once two periods are recorded, the cycle between them can be '
              'put beside this one, day by day.',
        ),
      ];
    }
    final all = choices.all;
    var first = all.contains(_first) ? _first! : defaults.$1;
    var second = all.contains(_second) ? _second! : defaults.$2;
    if (first == second) {
      second = all.firstWhere((c) => c != first, orElse: () => second);
    }
    final a = source.build(first);
    final b = source.build(second);
    return [
      Text(
        'Only what you recorded, by cycle day. Day 1 is the first day of a '
        'period.',
        style: AppTextStyles.body(
          fontSize: 15,
          height: 1.45,
        ).copyWith(color: context.mutedColor),
      ),
      const SectionGap(),
      _ChoiceRow(
        title: 'First',
        tone: _firstTone,
        choices: all,
        selected: first,
        onSelect: (c) => setState(() {
          if (c == second) _second = first;
          _first = c;
        }),
      ),
      const SizedBox(height: AppSpacing.md),
      _ChoiceRow(
        title: 'Second',
        tone: _secondTone,
        choices: all,
        selected: second,
        onSelect: (c) => setState(() {
          if (c == first) _first = second;
          _second = c;
        }),
      ),
      const SectionGap(),
      CompareSummary(a: a, b: b),
      const SectionGap(),
      if (a.temperatures.isNotEmpty || b.temperatures.isNotEmpty) ...[
        _TemperatureCard(a: a, b: b),
        const SectionGap(),
      ],
      _LabelDays(
        title: 'Symptoms',
        a: a.symptomDays,
        b: b.symptomDays,
        aName: choiceLabel(a.choice),
        bName: choiceLabel(b.choice),
        symbolOf: symptomSymbol,
      ),
      const SectionGap(),
      _LabelDays(
        title: 'Moods',
        a: a.moodDays,
        b: b.moodDays,
        aName: choiceLabel(a.choice),
        bName: choiceLabel(b.choice),
        symbolOf: moodSymbol,
      ),
      const SectionGap(),
      Semantics(header: true, child: const SectionHeader(title: 'Day by day')),
      for (var day = 1; day <= math.max(a.days.length, b.days.length); day++)
        _DayRow(day: day, a: a, b: b),
    ];
  }
}

class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({
    required this.title,
    required this.tone,
    required this.choices,
    required this.selected,
    required this.onSelect,
  });

  final String title;
  final AppTone tone;
  final List<CycleChoice> choices;
  final CycleChoice selected;
  final ValueChanged<CycleChoice> onSelect;

  @override
  Widget build(BuildContext context) {
    final gutter = AppLayout.pageGutterFor(MediaQuery.sizeOf(context).width);
    return Semantics(
      container: true,
      label: '$title cycle',
      explicitChildNodes: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _Dot(tone: tone),
              const SizedBox(width: AppSpacing.sm),
              Text(
                title,
                style: AppTextStyles.body(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ).copyWith(color: context.inkColor),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          // Sideways, the last chip cut by the edge, like any rail.
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            padding: EdgeInsetsDirectional.only(end: gutter),
            child: Row(
              children: [
                for (final choice in choices) ...[
                  ItemPill(
                    label: choice.kind == CompareKind.finished
                        ? '${choiceLabel(choice)}, ${choice.length} days'
                        : choiceLabel(choice),
                    tone: tone,
                    selected: choice == selected,
                    exclusive: true,
                    semanticLabel: _choiceSpoken(choice),
                    onTap: () => onSelect(choice),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.tone, this.size = 12});
  final AppTone tone;
  final double size;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: tone.of(context).solid,
      shape: BoxShape.circle,
    ),
    child: SizedBox.square(dimension: size),
  );
}

/// True when two columns side by side would be too tight: a narrow screen
/// or large text. The two sides are then stacked.
bool _stack(BuildContext context, double width) =>
    width < 270 || MediaQuery.textScalerOf(context).scale(10) > 13;

/// Two values for one thing, side by side, or one above the other when
/// there is no room.
class _Pair extends StatelessWidget {
  const _Pair({
    required this.aName,
    required this.bName,
    required this.a,
    required this.b,
  });

  final String aName;
  final String bName;
  final Widget a;
  final Widget b;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      Widget side(AppTone tone, String name, Widget child) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 5),
            child: _Dot(tone: tone, size: 10),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: AppTextStyles.body(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ).copyWith(color: context.mutedColor),
                ),
                child,
              ],
            ),
          ),
        ],
      );
      final first = side(_firstTone, aName, a);
      final second = side(_secondTone, bName, b);
      if (_stack(context, constraints.maxWidth)) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            first,
            const SizedBox(height: AppSpacing.sm),
            second,
          ],
        );
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: first),
          const SizedBox(width: AppSpacing.md),
          Expanded(child: second),
        ],
      );
    },
  );
}

/// Length, period days, days logged and the highest pain, for both sides.
class CompareSummary extends StatelessWidget {
  const CompareSummary({super.key, required this.a, required this.b});

  final ComparedCycle a;
  final ComparedCycle b;

  static String length(ComparedCycle c) => switch (c.choice.kind) {
    CompareKind.current => 'Day ${c.length} so far',
    CompareKind.usual => 'About ${c.length} days',
    CompareKind.finished => '${c.length} days',
  };

  static String periodDays(ComparedCycle c) => c.periodDays == 0
      ? 'None recorded'
      : '${c.periodDays} ${c.periodDays == 1 ? 'day' : 'days'}';

  static String pain(ComparedCycle c) =>
      c.highestPain == null ? 'Not logged' : '${c.highestPain} out of 10';

  static String logged(ComparedCycle c) => '${c.loggedDays} of ${c.length}';

  @override
  Widget build(BuildContext context) {
    final rows = [
      ('Length', length),
      ('Period days', periodDays),
      ('Days logged', logged),
      ('Strongest pain', pain),
    ];
    final value = AppTextStyles.body(
      fontSize: 17,
      fontWeight: FontWeight.w700,
    ).copyWith(color: context.inkColor);
    final aName = choiceLabel(a.choice), bName = choiceLabel(b.choice);
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, (label, of)) in rows.indexed) ...[
            if (i > 0) const SizedBox(height: AppSpacing.md),
            Semantics(
              container: true,
              label: '$label. $aName: ${of(a)}. $bName: ${of(b)}.',
              excludeSemantics: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    label,
                    style: AppTextStyles.body(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.4,
                    ).copyWith(color: context.mutedColor),
                  ),
                  const SizedBox(height: 4),
                  _Pair(
                    aName: aName,
                    bName: bName,
                    a: Text(of(a), style: value),
                    b: Text(of(b), style: value),
                  ),
                ],
              ),
            ),
          ],
          if (b.choice.kind == CompareKind.usual ||
              a.choice.kind == CompareKind.usual) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              'Usual is the middle of '
              '${(a.choice.kind == CompareKind.usual ? a : b).cyclesUsed} '
              'finished cycles, and what was logged on a day in at least '
              'half of them.',
              style: AppTextStyles.body(
                fontSize: 13,
                height: 1.4,
              ).copyWith(color: context.mutedColor),
            ),
          ],
        ],
      ),
    );
  }
}

/// Each symptom or mood with its picture and the cycle days it came, on
/// both sides.
class _LabelDays extends StatelessWidget {
  const _LabelDays({
    required this.title,
    required this.a,
    required this.b,
    required this.aName,
    required this.bName,
    required this.symbolOf,
  });

  final String title;
  final Map<String, List<int>> a;
  final Map<String, List<int>> b;
  final String aName;
  final String bName;
  final String? Function(String) symbolOf;

  static String days(List<int>? days) {
    if (days == null || days.isEmpty) return 'Not logged';
    // Runs of days read as ranges: "days 1 to 3, 7".
    final parts = <String>[];
    var start = days.first, prev = days.first;
    void close() => parts.add(start == prev ? '$start' : '$start to $prev');
    for (final d in days.skip(1)) {
      if (d == prev + 1) {
        prev = d;
        continue;
      }
      close();
      start = prev = d;
    }
    close();
    return '${days.length == 1 ? 'Day' : 'Days'} ${parts.join(', ')}';
  }

  @override
  Widget build(BuildContext context) {
    final labels = {...a.keys, ...b.keys}.toList()
      ..sort(
        (x, y) => ((b[y]?.length ?? 0) + (a[y]?.length ?? 0)).compareTo(
          (b[x]?.length ?? 0) + (a[x]?.length ?? 0),
        ),
      );
    final value = AppTextStyles.body(
      fontSize: 15,
      height: 1.35,
    ).copyWith(color: context.inkColor);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(header: true, child: SectionHeader(title: title)),
        AppCard(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: labels.isEmpty
              ? Text(
                  'None logged in either.',
                  style: value.copyWith(color: context.mutedColor),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, label) in labels.indexed) ...[
                      if (i > 0)
                        Divider(
                          height: AppSpacing.xl,
                          color: context.subtleColor.withValues(alpha: 0.3),
                        ),
                      Semantics(
                        container: true,
                        label:
                            '$label. $aName: ${days(a[label])}. '
                            '$bName: ${days(b[label])}.',
                        excludeSemantics: true,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _SymbolOr(symbol: symbolOf(label), size: 40),
                            const SizedBox(width: AppSpacing.md),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    label,
                                    style: value.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  _Pair(
                                    aName: aName,
                                    bName: bName,
                                    a: Text(days(a[label]), style: value),
                                    b: Text(days(b[label]), style: value),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}

class _SymbolOr extends StatelessWidget {
  const _SymbolOr({required this.symbol, required this.size});
  final String? symbol;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (symbol != null && AppSymbol.has(symbol)) {
      return AppSymbol(symbol!, size: size);
    }
    final roles = AppTone.neutral.of(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: roles.surface, shape: BoxShape.circle),
      child: Icon(AppIcons.tag, size: size * 0.5, color: roles.ink),
    );
  }
}

/// One cycle day, both sides.
class _DayRow extends StatelessWidget {
  const _DayRow({required this.day, required this.a, required this.b});

  final int day;
  final ComparedCycle a;
  final ComparedCycle b;

  static String spoken(ComparedDay? d) {
    if (d == null) return 'No such day';
    final parts = [
      if (d.flow case final f? when f != FlowIntensity.none)
        '${f.label} flow'
      else if (d.inPeriod)
        'Period'
      else if (d.flow == FlowIntensity.none)
        'No flow',
      if (d.pain case final p?) 'pain $p out of 10',
      ...d.symptoms,
      ...d.moods,
      if (d.temperature case final t?) '${t.toStringAsFixed(2)} degrees',
    ];
    if (parts.isEmpty) return d.logged ? 'Logged' : 'Not logged';
    return parts.join(', ');
  }

  Widget _side(BuildContext context, ComparedDay? d) {
    final muted = AppTextStyles.body(
      fontSize: 14,
    ).copyWith(color: context.mutedColor);
    if (d == null) return Text('No such day', style: muted);
    final symbols = <Widget>[
      if (d.flow case final f? when f != FlowIntensity.none)
        _SymbolOr(symbol: flowSymbol(f), size: 30)
      else if (d.inPeriod)
        const _SymbolOr(symbol: 'period', size: 30),
      if (d.pain case final p?) _SymbolOr(symbol: painSymbol(p), size: 30),
      for (final s in d.symptoms) _SymbolOr(symbol: symptomSymbol(s), size: 30),
      for (final m in d.moods) _SymbolOr(symbol: moodSymbol(m), size: 30),
    ];
    final words = spoken(d);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (symbols.isNotEmpty) ...[
          const SizedBox(height: 4),
          Wrap(spacing: 4, runSpacing: 4, children: symbols),
        ],
        const SizedBox(height: 4),
        Text(
          words,
          style: symbols.isEmpty
              ? muted
              : AppTextStyles.body(
                  fontSize: 14,
                  height: 1.35,
                ).copyWith(color: context.inkColor),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final da = a.dayAt(day), db = b.dayAt(day);
    final aName = choiceLabel(a.choice), bName = choiceLabel(b.choice);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Semantics(
        container: true,
        label: 'Day $day. $aName: ${spoken(da)}. $bName: ${spoken(db)}.',
        excludeSemantics: true,
        child: AppCard(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Day $day',
                style: AppTextStyles.body(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ).copyWith(color: context.inkColor),
              ),
              _Pair(
                aName: aName,
                bName: bName,
                a: _side(context, da),
                b: _side(context, db),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Two temperature lines by cycle day: the first solid, the second dashed,
/// so they differ by more than colour.
class _TemperatureCard extends StatelessWidget {
  const _TemperatureCard({required this.a, required this.b});

  final ComparedCycle a;
  final ComparedCycle b;

  static String spoken(String name, ComparedCycle c) {
    final t = c.temperatures;
    if (t.isEmpty) return '$name: no temperature logged.';
    final values = t.map((e) => e.celsius);
    final low = values.reduce(math.min), high = values.reduce(math.max);
    return '$name: ${t.length} ${t.length == 1 ? 'day' : 'days'} logged, '
        'from ${low.toStringAsFixed(2)} to ${high.toStringAsFixed(2)} '
        'degrees Celsius.';
  }

  @override
  Widget build(BuildContext context) {
    final aName = choiceLabel(a.choice), bName = choiceLabel(b.choice);
    final days = math.max(a.days.length, b.days.length);
    final legend = AppTextStyles.body(
      fontSize: 13,
      fontWeight: FontWeight.w600,
    ).copyWith(color: context.mutedColor);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: const SectionHeader(title: 'Temperature'),
        ),
        AppCard(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                label:
                    'Temperature by cycle day. ${spoken(aName, a)} '
                    '${spoken(bName, b)}',
                image: true,
                child: SizedBox(
                  height: 160,
                  child: CustomPaint(
                    painter: _TemperaturePainter(
                      a: a.temperatures,
                      b: b.temperatures,
                      days: days,
                      first: _firstTone.of(context).solid,
                      second: _secondTone.of(context).solid,
                      grid: context.subtleColor.withValues(alpha: 0.35),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              ExcludeSemantics(
                child: Wrap(
                  spacing: AppSpacing.lg,
                  runSpacing: AppSpacing.xs,
                  children: [
                    _Key(
                      name: aName,
                      tone: _firstTone,
                      dashed: false,
                      style: legend,
                    ),
                    _Key(
                      name: bName,
                      tone: _secondTone,
                      dashed: true,
                      style: legend,
                    ),
                    Text('Day 1 to $days, °C', style: legend),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _TemperaturePainter extends CustomPainter {
  _TemperaturePainter({
    required this.a,
    required this.b,
    required this.days,
    required this.first,
    required this.second,
    required this.grid,
  });

  final List<({int day, double celsius})> a;
  final List<({int day, double celsius})> b;
  final int days;
  final Color first;
  final Color second;
  final Color grid;

  @override
  void paint(Canvas canvas, Size size) {
    final all = [...a, ...b].map((e) => e.celsius);
    if (all.isEmpty || days < 1) return;
    var low = all.reduce(math.min), high = all.reduce(math.max);
    if (high - low < 0.4) {
      final mid = (high + low) / 2;
      low = mid - 0.2;
      high = mid + 0.2;
    }
    Offset at(int day, double c) => Offset(
      days == 1 ? size.width / 2 : (day - 1) / (days - 1) * size.width,
      size.height - 6 - (c - low) / (high - low) * (size.height - 12),
    );
    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var i = 0; i <= 2; i++) {
      final y = 6 + i * (size.height - 12) / 2;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }
    void line(
      List<({int day, double celsius})> points,
      Color color,
      bool dash,
    ) {
      if (points.isEmpty) return;
      final paint = Paint()
        ..color = color
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round;
      final dot = Paint()..color = color;
      for (var i = 0; i < points.length; i++) {
        final p = at(points[i].day, points[i].celsius);
        canvas.drawCircle(p, 3.5, dot);
        if (i == 0) continue;
        final q = at(points[i - 1].day, points[i - 1].celsius);
        // Only neighbouring days are joined; a gap stays a gap.
        if (points[i].day - points[i - 1].day > 2) continue;
        if (!dash) {
          canvas.drawLine(q, p, paint);
          continue;
        }
        final d = p - q;
        final length = d.distance;
        for (var s = 0.0; s < length; s += 9) {
          final e = math.min(s + 5, length);
          canvas.drawLine(q + d * (s / length), q + d * (e / length), paint);
        }
      }
    }

    line(a, first, false);
    line(b, second, true);
  }

  @override
  bool shouldRepaint(_TemperaturePainter old) =>
      old.a != a || old.b != b || old.first != first || old.second != second;
}

/// A line sample and a name, for the temperature legend.
class _Key extends StatelessWidget {
  const _Key({
    required this.name,
    required this.tone,
    required this.dashed,
    required this.style,
  });

  final String name;
  final AppTone tone;
  final bool dashed;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final color = tone.of(context).solid;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < (dashed ? 3 : 1); i++) ...[
          Container(
            width: dashed ? 6 : 22,
            height: 3,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          if (dashed && i < 2) const SizedBox(width: 2),
        ],
        const SizedBox(width: AppSpacing.xs),
        Text(name, style: style),
      ],
    );
  }
}
