import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/today_provider.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/date_helpers.dart';
import '../../../widgets/widgets.dart';
import '../application/cycle_tracker_controller.dart';
import '../domain/cycle_models.dart';
import '../domain/log_symbols.g.dart';
import 'log_tiles.dart' show LogWrap;
import 'period_start_prompt.dart';

/// Two fields side by side stop being readable on a small screen or at large
/// text, so they stack.
bool _stacksAt(BuildContext context, double width, double minimumItemWidth) {
  final scale = MediaQuery.textScalerOf(context).scale(15) / 15;
  return width < (minimumItemWidth * 2 + AppSpacing.md) * scale;
}

const _minFieldWidth = 132.0;

/// Edits one recorded period: its dates, usual flow, and whether it counts
/// toward estimates.
Future<void> openPeriodEditor(
  BuildContext context,
  WidgetRef ref,
  CycleEvent existing,
) async {
  final controller = ref.read(cycleTrackerControllerProvider.notifier);
  final today = ref.read(todayProvider);
  final result = await showAppSheet<_PeriodRange>(
    context: context,
    title: 'Period details',
    child: _PeriodEditor(existing: existing, today: today),
  );
  if (result == null) return;

  final change = await controller.upsertPeriod(
    existingId: existing.id,
    startDate: result.start,
    endDate: result.end,
    flow: result.flow,
    symptoms: existing.symptoms,
    notes: existing.notes,
    excludeFromPredictions: result.excluded,
    predictionExclusionReason: result.reason,
  );

  if (!context.mounted) return;
  showPeriodChangeToast(context, controller, change);
}

class _PeriodRange {
  const _PeriodRange(
    this.start,
    this.end,
    this.flow,
    this.excluded,
    this.reason,
  );

  final DateTime start;
  final DateTime? end;
  final FlowIntensity flow;
  final bool excluded;
  final String? reason;
}

/// An end that nobody recorded stays unknown here. Guessing one is fine for an
/// estimate and wrong for a record the estimates are then worked out from.
class _PeriodEditor extends StatefulWidget {
  const _PeriodEditor({required this.existing, required this.today});

  final CycleEvent existing;
  final DateTime today;

  @override
  State<_PeriodEditor> createState() => _PeriodEditorState();
}

class _PeriodEditorState extends State<_PeriodEditor> {
  late DateTime _start;
  late DateTime _end;
  late bool _endRecorded;
  FlowIntensity _flow = FlowIntensity.medium;
  bool _excluded = false;
  late final TextEditingController _reason;

  @override
  void initState() {
    super.initState();
    final period = widget.existing;
    _start = dateOnly(period.startDate);
    _end = period.lastRecordedDay;
    _endRecorded = period.endDate != null;
    _flow = period.flow;
    _excluded = period.excludeFromPredictions;
    _reason = TextEditingController(
      text: period.predictionExclusionReason ?? '',
    );
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _pick({required bool isStart}) async {
    final initial = isStart ? _start : _end;
    final today = widget.today;
    final picked = await showDatePicker(
      context: context,
      // An older version could save dates ahead. They can be read and brought
      // back, never set again.
      initialDate: initial.isAfter(today) ? today : initial,
      firstDate: DateTime(1970),
      lastDate: today,
    );
    if (picked == null) return;

    setState(() {
      if (isStart) {
        _start = dateOnly(picked);
        // Keeping end >= start here avoids an invalid range ever reaching the
        // controller, where it would be silently clamped instead of corrected.
        if (_end.isBefore(_start)) _end = _start;
      } else {
        _end = dateOnly(picked);
        if (_end.isBefore(_start)) _start = _end;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final days = calendarDaysBetween(_start, _end) + 1;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final started = _DateField(
              label: 'Started',
              value: _start,
              onTap: () => _pick(isStart: true),
            );
            if (!_endRecorded) return started;
            final ended = _DateField(
              label: 'Ended',
              value: _end,
              onTap: () => _pick(isStart: false),
            );

            if (_stacksAt(context, constraints.maxWidth, _minFieldWidth)) {
              return Column(
                children: [
                  started,
                  const SizedBox(height: AppSpacing.sm),
                  ended,
                ],
              );
            }
            return Row(
              children: [
                Expanded(child: started),
                const SizedBox(width: AppSpacing.md),
                Expanded(child: ended),
              ],
            );
          },
        ),
        SwitchRow(
          title: 'End date recorded',
          description: 'Turn on only when you know when bleeding ended.',
          showDivider: false,
          value: _endRecorded,
          onChanged: (value) => setState(() => _endRecorded = value),
        ),
        const SizedBox(height: AppSpacing.md),
        Text(
          !_endRecorded
              ? 'Length not known yet'
              : days == 1
              ? '1 day'
              : '$days days',
          style: textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.w700,
            color: context.mutedColor,
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        Semantics(
          header: true,
          child: Text(
            'Typical flow',
            style: textTheme.titleSmall?.copyWith(color: context.inkColor),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        LogWrap(
          children: [
            for (final flow in FlowIntensity.values)
              // Spotting is not a period, and "none" is not a flow.
              if (flow.intensity > FlowIntensity.spotting.intensity)
                ItemPill(
                  label: flow.label,
                  symbol: logSymbols['flow|${flow.label}'],
                  tone: AppTone.rose,
                  selected: _flow == flow,
                  exclusive: true,
                  onTap: () => setState(() => _flow = flow),
                ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        SwitchRow(
          title: 'Exclude this cycle from estimates',
          description: 'For a cycle that was not typical. The record stays.',
          showDivider: false,
          value: _excluded,
          onChanged: (value) => setState(() => _excluded = value),
        ),
        if (_excluded)
          TextField(
            controller: _reason,
            maxLength: 200,
            decoration: const InputDecoration(labelText: 'Reason (optional)'),
          ),
        const SizedBox(height: AppSpacing.xxl),
        PrimaryButton(
          label: 'Save',
          icon: AppIcons.check,
          onPressed: () => Navigator.of(context).pop(
            _PeriodRange(
              _start,
              _endRecorded ? _end : null,
              _flow,
              _excluded,
              _excluded && _reason.text.trim().isNotEmpty
                  ? _reason.text.trim()
                  : null,
            ),
          ),
        ),
      ],
    );
  }
}

class _DateField extends StatelessWidget {
  const _DateField({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final DateTime value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final formatted = DateFormat('MMM d, yyyy').format(value);
    final radius = BorderRadius.circular(AppRadii.control);

    return Pressable(
      onTap: onTap,
      scale: 0.97,
      borderRadius: radius,
      semanticLabel: '$label $formatted',
      semanticHint: 'Change date',
      excludeChildSemantics: true,
      child: Container(
        padding: AppInsets.control,
        decoration: BoxDecoration(
          color: context.cardColor,
          borderRadius: radius,
          border: Border.all(color: context.lineColor),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              style: textTheme.labelSmall?.copyWith(color: context.mutedColor),
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              formatted,
              style: textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: context.inkColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
