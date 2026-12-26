import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/today_provider.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/calendar_day.dart';
import '../../../widgets/widgets.dart';
import '../../health/domain/urgent_advice.dart';
import '../../health/presentation/get_help_sheet.dart';
import '../../health/presentation/urgent_advice_card.dart';
import '../../pregnancy/presentation/care_widgets.dart';
import '../application/pain_map_controller.dart';
import 'body_canvas.dart';
import 'pain_map_history.dart';

/// Mark where it hurts on a drawn body, and look back over the days marked.
class PainMapScreen extends ConsumerStatefulWidget {
  const PainMapScreen({super.key});

  @override
  ConsumerState<PainMapScreen> createState() => _PainMapScreenState();
}

class _PainMapScreenState extends ConsumerState<PainMapScreen> {
  bool _history = false;
  BodySide _side = BodySide.front;

  /// Null follows today, over midnight too.
  DateTime? _picked;

  /// What the strength and the kind below the body are about.
  Set<String> _chosen = const {};
  int _strength = 2;
  Set<PainKind> _kinds = const {};

  DateTime get _day => _picked ?? ref.read(todayProvider);

  Map<String, PainMark> get _marks =>
      (ref.read(painMapProvider).valueOrNull ?? const [])
          .where((d) => d.day == _day)
          .firstOrNull
          ?.marks ??
      const {};

  Future<void> _edit(
    Map<String, PainMark> Function(Map<String, PainMark>) change,
  ) => trySave(
    context,
    () => ref.read(painMapProvider.notifier).edit(_day, change),
  );

  /// First mild, medium or strong as last chosen; then one stronger with each
  /// tap; after strong it is gone.
  void _tap(BodyPlace place) {
    final old = _marks[place.id];
    if (old != null && !_chosen.contains(place.id)) {
      setState(() {
        _chosen = {place.id};
        _strength = old.strength;
        _kinds = old.kinds;
      });
      return;
    }
    if (old == null) {
      _draw({place.id});
    } else if (old.strength == 3) {
      _remove({place.id});
    } else {
      _setStrength(old.strength + 1);
    }
  }

  void _draw(Set<String> places) {
    setState(() => _chosen = places);
    final mark = PainMark(_strength, _kinds);
    _edit((marks) => {...marks, for (final id in places) id: mark});
  }

  void _remove(Set<String> places) {
    setState(() {
      _chosen = const {};
      _kinds = const {};
      _strength = 2;
    });
    _edit((marks) => {...marks}..removeWhere((id, _) => places.contains(id)));
  }

  void _setStrength(int strength) {
    setState(() => _strength = strength);
    _changeChosen((mark) => PainMark(strength, mark.kinds));
  }

  void _toggleKind(PainKind kind) {
    final kinds = {..._kinds};
    if (!kinds.remove(kind)) kinds.add(kind);
    setState(() => _kinds = kinds);
    _changeChosen((mark) => PainMark(mark.strength, kinds));
  }

  void _changeChosen(PainMark Function(PainMark) change) {
    final chosen = _chosen;
    if (chosen.isEmpty) return;
    _edit(
      (marks) => {
        for (final entry in marks.entries)
          entry.key: chosen.contains(entry.key)
              ? change(entry.value)
              : entry.value,
      },
    );
  }

  void _go(int days) => setState(() {
    final next = addCalendarDays(_day, days);
    _picked = next == ref.read(todayProvider) ? null : next;
    _chosen = const {};
    _kinds = const {};
    _strength = 2;
  });

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(todayProvider);
    ref.watch(painMapProvider);
    final marks = _marks;
    return GlassPageScaffold(
      title: 'Pain map',
      bottomBar: _history
          ? null
          : _StrengthBar(
              title: _chosenTitle,
              strength: _strength,
              onChanged: _setStrength,
              onRemove: _chosen.isEmpty ? null : () => _remove(_chosen),
            ),
      children: [
        SegmentedTabs<bool>(
          semanticLabel: 'Pain map',
          segments: const [
            SegmentOption(value: false, label: 'Mark'),
            SegmentOption(value: true, label: 'Look back'),
          ],
          value: _history,
          onChanged: (v) => setState(() => _history = v),
        ),
        const SizedBox(height: AppSpacing.lg),
        if (_history)
          const PainMapHistory()
        else ...[
          _dayRow(today),
          const SizedBox(height: AppSpacing.sm),
          _bodyCard(marks),
          const SizedBox(height: AppSpacing.lg),
          if (_advice(marks) case final advice?) ...[
            UrgentAdviceCard(
              advice: advice,
              onDismiss: () => ref
                  .read(dismissedAdviceProvider.notifier)
                  .dismiss(_day, advice.reason),
            ),
            const SizedBox(height: AppSpacing.lg),
          ],
          _kindCard(),
          for (final area in BodyArea.values) ..._placesCard(area, marks),
          const SizedBox(height: AppSpacing.lg),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: ListRow(
              leading: const AppSymbol('help_now', size: 44),
              title: 'Sudden or severe pain',
              subtitle: 'What to do and who to call',
              showDivider: false,
              onTap: () =>
                  showGetHelpSheet(context, reason: UrgentReason.severePain),
            ),
          ),
        ],
      ],
    );
  }

  /// Pain in the chest is never only a mark on a drawing.
  UrgentAdvice? _advice(Map<String, PainMark> marks) {
    if (!marks.containsKey('chest')) return null;
    final advice = urgentAdvice(UrgentReason.breathingOrChest);
    return ref
            .watch(dismissedAdviceProvider)
            .contains(DismissedAdviceNotifier.id(_day, advice.reason))
        ? null
        : advice;
  }

  String get _chosenTitle => switch (_chosen.length) {
    0 => 'How strong is it?',
    1 => BodyPlace.byId(_chosen.first)!.label,
    final n => '$n places',
  };

  Widget _dayRow(DateTime today) => Row(
    children: [
      GlassIconButton(
        icon: AppIcons.back,
        semanticLabel: 'The day before',
        onTap: () => _go(-1),
      ),
      Expanded(
        child: Semantics(
          liveRegion: true,
          child: Text(
            _day == today
                ? 'Today, ${DateFormat.MMMd().format(_day)}'
                : DateFormat.MMMEd().format(_day),
            textAlign: TextAlign.center,
            style: careTitle(context),
          ),
        ),
      ),
      GlassIconButton(
        icon: AppIcons.forward,
        semanticLabel: 'The day after',
        onTap: _day == today ? null : () => _go(1),
      ),
    ],
  );

  Widget _bodyCard(Map<String, PainMark> marks) {
    final note = careBody(context, size: 13);
    // Her left is on the right of the page from the front.
    final hands = _side == BodySide.front
        ? const ['Right', 'Left']
        : const ['Left', 'Right'];
    return AppCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        children: [
          SegmentedTabs<BodySide>(
            semanticLabel: 'Side of the body',
            segments: [
              for (final side in BodySide.values)
                SegmentOption(value: side, label: side.label),
            ],
            value: _side,
            onChanged: (side) => setState(() {
              _side = side;
              _chosen = const {};
            }),
          ),
          const SizedBox(height: AppSpacing.md),
          LayoutBuilder(
            builder: (context, box) => Stack(
              alignment: Alignment.topCenter,
              children: [
                BodyCanvas(
                  key: const ValueKey('body-canvas'),
                  side: _side,
                  marks: marks,
                  chosen: _chosen,
                  height: (box.maxWidth * 1.45).clamp(380, 560),
                  onTap: _tap,
                  onDraw: _draw,
                ),
                PositionedDirectional(
                  start: AppSpacing.xs,
                  top: 0,
                  child: ExcludeSemantics(
                    child: Text(hands.first, style: note),
                  ),
                ),
                PositionedDirectional(
                  end: AppSpacing.xs,
                  top: 0,
                  child: ExcludeSemantics(child: Text(hands.last, style: note)),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Tap where it hurts, and again if it is stronger. Hold and draw '
            'for a larger area.',
            textAlign: TextAlign.center,
            style: note,
          ),
        ],
      ),
    );
  }

  Widget _kindCard() => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text('What is it like?', style: careTitle(context)),
        ),
        const SizedBox(height: AppSpacing.md),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          children: [
            for (final kind in PainKind.values)
              ItemPill(
                key: ValueKey('kind-${kind.name}'),
                label: kind.label,
                symbol: kind.symbol,
                tone: AppTone.violet,
                selected: _kinds.contains(kind),
                onTap: () => _toggleKind(kind),
              ),
          ],
        ),
      ],
    ),
  );

  /// The same places as words, for anybody who would rather read than aim.
  List<Widget> _placesCard(BodyArea area, Map<String, PainMark> marks) {
    final places = [
      for (final place in bodyPlaces)
        if (place.side == _side && place.area == area) place,
    ];
    if (places.isEmpty) return const [];
    return [
      const SizedBox(height: AppSpacing.lg),
      AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(area.label, style: careTitle(context)),
            ),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [
                for (final place in places)
                  ItemPill(
                    key: ValueKey('place-${place.id}'),
                    label: place.label,
                    tone: AppTone.rose,
                    selected: marks.containsKey(place.id),
                    strength: marks[place.id]?.strength ?? 0,
                    onTap: () => _tap(place),
                  ),
              ],
            ),
          ],
        ),
      ),
    ];
  }
}

/// How strong, kept in reach while a finger is on the body.
class _StrengthBar extends StatelessWidget {
  const _StrengthBar({
    required this.title,
    required this.strength,
    required this.onChanged,
    required this.onRemove,
  });

  final String title;
  final int strength;
  final ValueChanged<int> onChanged;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) => AppCard(
    emphasis: CardEmphasis.floating,
    padding: const EdgeInsets.fromLTRB(
      AppSpacing.md,
      AppSpacing.xs,
      AppSpacing.md,
      AppSpacing.md,
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            children: [
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  child: Text(title, style: careTitle(context, size: 16)),
                ),
              ),
              if (onRemove != null)
                GlassButton(
                  key: const ValueKey('pain-remove'),
                  label: 'Remove',
                  kind: GlassButtonKind.quiet,
                  compact: true,
                  onPressed: onRemove,
                ),
            ],
          ),
        ),
        SegmentedTabs<int>(
          semanticLabel: 'How strong the pain is',
          segments: [
            for (var i = 1; i <= 3; i++)
              SegmentOption(value: i, label: painStrengthLabel(i)),
          ],
          value: strength,
          onChanged: onChanged,
        ),
      ],
    ),
  );
}
