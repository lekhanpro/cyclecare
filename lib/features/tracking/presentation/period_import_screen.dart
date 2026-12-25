import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/today_provider.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../application/cycle_tracker_controller.dart';
import '../domain/period_csv_import.dart';

/// Lets the person choose a file and returns its text, or null when they
/// close the picker. Replaceable in tests.
final csvTextPickerProvider = Provider<Future<String?> Function()>(
  (_) => () async {
    // Any type: many file apps do not label a .csv as one.
    final picked = await FilePicker.platform.pickFiles(withData: true);
    final bytes = picked?.files.firstOrNull?.bytes;
    return bytes == null ? null : utf8.decode(bytes, allowMalformed: true);
  },
);

/// Marks periods an import added, so the last import can be undone later,
/// even after a restart. No separate record is kept.
const importedPeriodPrefix = 'import-';

/// Period dates from a CSV file: choose, check, add, undo.
class PeriodImportScreen extends ConsumerStatefulWidget {
  const PeriodImportScreen({super.key});

  @override
  ConsumerState<PeriodImportScreen> createState() => _PeriodImportScreenState();
}

class _PeriodImportScreenState extends ConsumerState<PeriodImportScreen> {
  String? _source;
  PeriodCsvResult? _result;
  bool _busy = false;
  String? _error;

  Future<void> _choose() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final text = await ref.read(csvTextPickerProvider)();
      if (!mounted) return;
      if (text != null) {
        _source = text;
        _parse(null);
      }
    } catch (_) {
      _error = 'Could not open that file. Try another one.';
    }
    if (mounted) setState(() => _busy = false);
  }

  void _parse(DateOrder? order) => setState(
    () => _result = parsePeriodCsv(
      _source!,
      today: ref.read(todayProvider),
      order: order,
    ),
  );

  Future<void> _add(List<ImportedPeriod> periods) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final controller = ref.read(cycleTrackerControllerProvider.notifier);
    final batch =
        '$importedPeriodPrefix${DateTime.now().millisecondsSinceEpoch}';
    var added = 0;
    try {
      for (final (index, period) in periods.indexed) {
        await controller.upsertPeriod(
          startDate: period.start,
          endDate: period.end,
          existingId: '$batch-$index',
        );
        added++;
      }
      if (!mounted) return;
      setState(() {
        _result = null;
        _source = null;
      });
      showAppToast(
        context,
        message: '$added ${added == 1 ? 'period' : 'periods'} added',
      );
    } catch (_) {
      _error =
          'Only $added of ${periods.length} periods were added. You can undo '
          'the import or try again.';
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _undo(List<String> ids) async {
    final confirmed = await confirmAction(
      context,
      title: 'Undo the last import?',
      message:
          '${ids.length} imported ${ids.length == 1 ? 'period' : 'periods'} '
          'will be removed, with any changes you made to them. Daily logs '
          'stay.',
      confirmLabel: 'Undo import',
    );
    if (!confirmed || !mounted) return;
    setState(() => _busy = true);
    try {
      final controller = ref.read(cycleTrackerControllerProvider.notifier);
      for (final id in ids) {
        await controller.deletePeriod(id);
      }
      if (mounted) showAppToast(context, message: 'Import undone');
    } catch (_) {
      _error = 'Could not remove every imported period. Please try again.';
    }
    if (mounted) setState(() => _busy = false);
  }

  /// Ids of the most recent import still recorded.
  List<String> _lastImport(CycleTrackerState data) {
    final batches = <String, List<String>>{};
    for (final period in data.periods) {
      final parts = period.id.split('-');
      if (parts.length == 3 && '${parts[0]}-' == importedPeriodPrefix) {
        batches.putIfAbsent(parts[1], () => []).add(period.id);
      }
    }
    if (batches.isEmpty) return const [];
    final latest = batches.keys.reduce(
      (a, b) => (int.tryParse(a) ?? 0) >= (int.tryParse(b) ?? 0) ? a : b,
    );
    return batches[latest]!;
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(cycleTrackerControllerProvider).valueOrNull;
    final result = _result;
    final plan = data == null || result == null
        ? null
        : ImportPlan(result.periods, data.periods);
    final adding = plan?.toAdd.length ?? 0;
    final last = data == null ? const <String>[] : _lastImport(data);
    final muted = AppTextStyles.body(
      fontSize: 15,
      height: 1.45,
    ).copyWith(color: context.mutedColor);

    return GlassPageScaffold(
      title: 'Import period dates',
      bottomBar: adding > 0
          ? PrimaryButton(
              key: const ValueKey('import-add'),
              label: 'Add $adding ${adding == 1 ? 'period' : 'periods'}',
              icon: AppIcons.check,
              loading: _busy,
              onPressed: _busy ? null : () => _add(plan!.toAdd),
            )
          : PrimaryButton(
              key: const ValueKey('import-choose'),
              label: 'Choose a CSV file',
              icon: AppIcons.upload,
              loading: _busy,
              onPressed: _busy || data == null ? null : _choose,
            ),
      children: [
        Text('Bring your dates', style: AppTextStyles.heading(fontSize: 28)),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'The file is read on this phone. Only period dates are taken. '
          'You check them before anything is added.',
          style: muted,
        ),
        const SectionGap(),
        if (_error != null) ...[
          InfoBanner(
            icon: AppIcons.error,
            tone: AppColors.error,
            message: _error!,
          ),
          const SizedBox(height: AppSpacing.lg),
        ],
        if (result == null)
          Text(
            'It needs a column called "start date", and "end date" if you '
            'have it. A "date" and a "flow" column for each day also works.',
            style: muted,
          )
        else if (result.needsDateOrder) ...[
          const InfoBanner(
            icon: AppIcons.calendar,
            title: 'How are the dates written?',
            message: 'In this file 03/04/2026 could mean two different days.',
          ),
          const SizedBox(height: AppSpacing.md),
          PrimaryButton(
            label: '3 April, day first',
            outlined: true,
            onPressed: () => _parse(DateOrder.dayFirst),
          ),
          const SizedBox(height: AppSpacing.sm),
          PrimaryButton(
            label: 'March 4, month first',
            outlined: true,
            onPressed: () => _parse(DateOrder.monthFirst),
          ),
        ] else ...[
          if (result.error != null)
            InfoBanner(
              icon: AppIcons.warning,
              tone: AppColors.warning,
              message: result.error!,
            ),
          if (plan != null) ..._plan(context, plan, result),
          const SizedBox(height: AppSpacing.md),
          PrimaryButton(
            label: 'Choose another file',
            outlined: true,
            onPressed: _busy ? null : _choose,
          ),
        ],
        if (last.isNotEmpty && adding == 0) ...[
          const SectionGap(),
          PrimaryButton(
            key: const ValueKey('import-undo'),
            label:
                'Undo last import (${last.length} '
                '${last.length == 1 ? 'period' : 'periods'})',
            icon: AppIcons.undo,
            outlined: true,
            onPressed: _busy ? null : () => _undo(last),
          ),
        ],
      ],
    );
  }

  List<Widget> _plan(
    BuildContext context,
    ImportPlan plan,
    PeriodCsvResult result,
  ) {
    String describe(ImportedPeriod p) => p.end == null
        ? DateFormat.yMMMd().format(p.start)
        : '${DateFormat.yMMMd().format(p.start)} to '
              '${DateFormat.yMMMd().format(p.end!)}';
    return [
      if (plan.toAdd.isNotEmpty) ...[
        GlassGroup(
          title: 'To add',
          subtitle: 'Newest first',
          dividerInset: AppSpacing.lg,
          padding: EdgeInsets.zero,
          children: [
            for (final period in plan.toAdd.reversed)
              ListRow(
                title: describe(period),
                subtitle: period.days == null
                    ? 'End not in the file'
                    : '${period.days} ${period.days == 1 ? 'day' : 'days'}',
                showDivider: false,
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
      ],
      if (plan.alreadyRecorded.isNotEmpty)
        Text(
          '${plan.alreadyRecorded.length} already recorded. Those stay as '
          'they are.',
        ),
      for (final row in result.skipped.take(10))
        Text('Line ${row.line}: ${row.reason.toLowerCase()}.'),
      if (result.skipped.length > 10)
        Text('And ${result.skipped.length - 10} more lines.'),
    ];
  }
}
