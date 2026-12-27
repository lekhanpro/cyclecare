import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/today_provider.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/calendar_day.dart';
import '../../../widgets/widgets.dart';
import '../application/premenstrual_controller.dart';
import '../domain/premenstrual_checkin.dart';
import '../domain/urgent_advice.dart';
import 'get_help_sheet.dart';
import 'health_widgets.dart';

/// Eight taps a day, then a comparison of the week before and after periods.
class PremenstrualScreen extends ConsumerStatefulWidget {
  const PremenstrualScreen({super.key});

  @override
  ConsumerState<PremenstrualScreen> createState() => _PremenstrualScreenState();
}

class _PremenstrualScreenState extends ConsumerState<PremenstrualScreen> {
  late DateTime _day = ref.read(todayProvider);

  /// Null until the person changes something, so stored ratings show through.
  Map<CheckInItem, int>? _draft;
  bool _saving = false;

  void _move(int days) => setState(() {
    _day = addCalendarDays(_day, days);
    _draft = null;
  });

  Future<void> _save(Map<CheckInItem, int> ratings) async {
    setState(() => _saving = true);
    try {
      await ref.read(checkInsProvider.notifier).save(_day, ratings);
      if (!mounted) return;
      setState(() => _draft = null);
      showAppToast(context, message: 'Check-in saved');
    } catch (_) {
      if (!mounted) return;
      showAppToast(
        context,
        message: 'Could not save. Your ratings are still here.',
        kind: ToastKind.error,
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(todayProvider);
    final checkIns = ref.watch(checkInsProvider);
    final stored = checkIns.valueOrNull?[_day]?.ratings ?? const {};
    final ratings = _draft ?? stored;
    final report = ref.watch(checkInReportProvider);

    return GlassPageScaffold(
      title: 'Premenstrual check-in',
      bottomBar: PrimaryButton(
        key: const ValueKey('save-check-in'),
        label: stored.isEmpty ? 'Save check-in' : 'Update check-in',
        icon: AppIcons.check,
        loading: _saving,
        onPressed: _saving || _draft == null || !checkIns.hasValue
            ? null
            : () => _save(_draft!),
      ),
      children: [
        Text('How was today?', style: AppTextStyles.heading(fontSize: 28)),
        const SizedBox(height: AppSpacing.xs),
        Text(
          '0 is not at all, 4 is extremely. Skip anything you like.',
          style: healthBody(context, muted: true),
        ),
        const SizedBox(height: AppSpacing.md),
        Row(
          children: [
            IconButton(
              tooltip: 'Previous day',
              onPressed: () => _move(-1),
              icon: const Icon(AppIcons.back),
            ),
            Expanded(
              child: Text(
                _day == today
                    ? 'Today'
                    : DateFormat('EEEE d MMMM').format(_day),
                textAlign: TextAlign.center,
                style: healthBody(
                  context,
                ).copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            IconButton(
              tooltip: 'Next day',
              onPressed: _day.isBefore(today) ? () => _move(1) : null,
              icon: const Icon(AppIcons.forward),
            ),
          ],
        ),
        if (checkIns.hasError)
          const InfoBanner(
            icon: AppIcons.error,
            tone: AppColors.error,
            message:
                'Earlier check-ins could not be read, so saving is off to '
                'protect them.',
          ),
        for (final item in CheckInItem.values)
          _RatingRow(
            item: item,
            value: ratings[item],
            onChanged: (value) => setState(() {
              final next = {...ratings};
              if (value == null) {
                next.remove(item);
              } else {
                next[item] = value;
              }
              _draft = next;
            }),
          ),
        const SizedBox(height: AppSpacing.md),
        ActionTile(
          symbol: 'help_now',
          title: 'If things feel too much',
          subtitle: 'Numbers you can call now',
          onTap: () => showGetHelpSheet(context, reason: UrgentReason.selfHarm),
        ),
        const SectionGap(),
        const SectionHeader(title: 'Before and after your period'),
        _Comparison(report: report),
      ],
    );
  }
}

class _RatingRow extends StatelessWidget {
  const _RatingRow({
    required this.item,
    required this.value,
    required this.onChanged,
  });

  final CheckInItem item;
  final int? value;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.lg),
    child: Semantics(
      container: true,
      explicitChildNodes: true,
      label: item.prompt,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(
            child: Row(
              children: [
                AppSymbol(item.symbol, size: 36),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.prompt,
                        style: healthBody(
                          context,
                        ).copyWith(fontWeight: FontWeight.w600, height: 1.3),
                      ),
                      if (value != null)
                        Text(checkInScale[value!], style: healthNote(context)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              for (var i = 0; i < checkInScale.length; i++) ...[
                if (i > 0) const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Pressable(
                    onTap: () => onChanged(value == i ? null : i),
                    selected: value == i,
                    inMutuallyExclusiveGroup: true,
                    semanticLabel: '$i, ${checkInScale[i]}',
                    excludeChildSemantics: true,
                    borderRadius: BorderRadius.circular(AppRadii.control),
                    child: Container(
                      constraints: const BoxConstraints(
                        minHeight: AppLayout.minTouchTarget,
                      ),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: value == i
                            ? context.accent.fill
                            : context.cardColor,
                        borderRadius: BorderRadius.circular(AppRadii.control),
                        border: Border.all(color: context.lineColor),
                      ),
                      child: Text(
                        '$i',
                        style: healthBody(context).copyWith(
                          fontWeight: FontWeight.w700,
                          color: value == i
                              ? context.accent.onFill
                              : context.inkColor,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    ),
  );
}

class _Comparison extends StatelessWidget {
  const _Comparison({required this.report});
  final CheckInReport report;

  @override
  Widget build(BuildContext context) {
    if (!report.ready || report.items.isEmpty) {
      return Text(
        'After 2 periods with at least 3 rated days in the week before and '
        'the week after, your averages appear here. '
        '${report.usableCycles} of 2 so far.',
        style: healthBody(context, muted: true),
      );
    }
    final different = report.items.any((c) => c.clearlyHigherBefore);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final item in report.items) _ComparisonBar(item: item),
        const SizedBox(height: AppSpacing.md),
        if (different)
          for (final item in report.items)
            if (item.clearlyHigherBefore)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: Text(report.sentence(item), style: healthBody(context)),
              ),
        if (!different)
          Text(
            'Your ratings were similar before and after your periods. That is '
            'useful to share too.',
            style: healthBody(context),
          ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          '${report.coverage} This describes your ratings. It is not a '
          'diagnosis. A clinician also checks for other causes.',
          style: healthNote(context),
        ),
      ],
    );
  }
}

/// Two bars on a 0 to 4 scale, with the numbers written beside them.
class _ComparisonBar extends StatelessWidget {
  const _ComparisonBar({required this.item});
  final CheckInComparison item;

  @override
  Widget build(BuildContext context) {
    Widget bar(String label, double value, Color color) => Row(
      children: [
        Expanded(flex: 2, child: Text(label, style: healthNote(context))),
        Expanded(
          flex: 4,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadii.pill),
            child: LinearProgressIndicator(
              value: value / 4,
              minHeight: 8,
              color: color,
              backgroundColor: context.lineColor,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Text(
          value.toStringAsFixed(1),
          style: healthNote(context).copyWith(color: context.inkColor),
        ),
      ],
    );

    return Semantics(
      container: true,
      label:
          '${item.item.noun}. Before a period ${item.before.toStringAsFixed(1)}, '
          'after ${item.after.toStringAsFixed(1)}, out of 4',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(item.item.noun, style: healthBody(context)),
            const SizedBox(height: AppSpacing.xs),
            bar('Before', item.before, context.accent.fill),
            const SizedBox(height: AppSpacing.xs),
            bar('After', item.after, context.mutedColor),
          ],
        ),
      ),
    );
  }
}
