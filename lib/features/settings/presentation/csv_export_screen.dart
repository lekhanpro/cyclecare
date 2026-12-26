import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/today_provider.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../health/application/medicine_controller.dart';
import '../../tracking/application/cycle_tracker_controller.dart';
import '../../tracking/presentation/period_import_screen.dart';
import '../application/csv_export.dart';

/// Exports daily logs and periods as a spreadsheet file.
///
/// Private observations and free-text notes start switched off and must be
/// opted in for this export; nothing is remembered between exports. The file
/// is only created when the person shares it, and leaves the phone only to
/// the destination they pick.
class CsvExportScreen extends ConsumerStatefulWidget {
  const CsvExportScreen({super.key});

  @override
  ConsumerState<CsvExportScreen> createState() => _CsvExportScreenState();
}

enum _Range { all, year, sixMonths }

class _CsvExportScreenState extends ConsumerState<CsvExportScreen> {
  bool _private = false;
  bool _notes = false;
  _Range _range = _Range.all;
  bool _busy = false;

  DateTime? get _start {
    final now = ref.read(todayProvider);
    return switch (_range) {
      _Range.all => null,
      _Range.year => DateTime(now.year - 1, now.month, now.day),
      _Range.sixMonths => DateTime(now.year, now.month - 6, now.day),
    };
  }

  Future<void> _export() async {
    final data = ref.read(cycleTrackerControllerProvider).valueOrNull;
    if (data == null || _busy) return;
    setState(() => _busy = true);
    try {
      final csv = buildCsv(
        data.logs,
        data.periods,
        CsvExportOptions(
          includePrivate: _private,
          includeNotes: _notes,
          start: _start,
        ),
        medicineDoses: (await ref.read(medicineDaysProvider.future)).all,
      );
      if (!mounted) return;
      final box = context.findRenderObject() as RenderBox?;
      await shareCsv(
        csv,
        sharePositionOrigin: box == null
            ? null
            : box.localToGlobal(Offset.zero) & box.size,
      );
    } catch (_) {
      if (mounted) {
        showAppToast(
          context,
          message: 'The export could not be prepared. Your data is unchanged.',
          kind: ToastKind.error,
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(cycleTrackerControllerProvider).valueOrNull;
    final logCount = data?.logs.length ?? 0;
    final periodCount = data?.periods.length ?? 0;
    final empty = data != null && logCount == 0 && periodCount == 0;
    return GlassPageScaffold(
      title: 'Export as spreadsheet',
      bottomBar: PrimaryButton(
        key: const ValueKey('csv-export'),
        label: 'Create and share CSV',
        icon: AppIcons.share,
        loading: _busy,
        onPressed: data == null || empty || _busy ? null : _export,
      ),
      children: [
        Text(
          'Your records, as a table.',
          style: AppTextStyles.heading(fontSize: 30),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'One row per day, readable in Numbers, Excel or Google Sheets. '
          'A blank cell means not logged.',
          style: AppTextStyles.body(
            fontSize: 15,
            height: 1.45,
          ).copyWith(color: context.mutedColor),
        ),
        const SectionGap(),
        if (data != null)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: StatTile(label: 'Days logged', value: '$logCount'),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: StatTile(label: 'Periods', value: '$periodCount'),
                ),
              ],
            ),
          ),
        if (empty) ...[
          const SizedBox(height: AppSpacing.md),
          const InfoBanner(
            icon: AppIcons.info,
            message: 'There is nothing to export yet.',
          ),
        ],
        const SectionGap(),
        Semantics(
          header: true,
          child: const SectionHeader(title: 'Date range'),
        ),
        SegmentedTabs<_Range>(
          semanticLabel: 'Date range',
          segments: const [
            SegmentOption(value: _Range.all, label: 'Everything'),
            SegmentOption(value: _Range.year, label: '12 months'),
            SegmentOption(value: _Range.sixMonths, label: '6 months'),
          ],
          value: _range,
          onChanged: _busy ? null : (r) => setState(() => _range = r),
        ),
        if (_start != null) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            'From ${DateFormat.yMMMd().format(_start!)} to today',
            style: AppTextStyles.body(
              fontSize: 13,
            ).copyWith(color: context.mutedColor),
          ),
        ],
        const SectionGap(),
        GlassGroup(
          padding: EdgeInsets.zero,
          dividerInset: 72,
          title: 'Include',
          subtitle: 'Off unless you choose them for this export',
          children: [
            ListRow(
              icon: AppIcons.notes,
              title: 'Notes',
              subtitle: 'Your free-text notes on days and periods',
              showDivider: false,
              trailing: AppToggle(
                value: _notes,
                semanticLabel: 'Include notes',
                onChanged: _busy ? null : (v) => setState(() => _notes = v),
              ),
            ),
            ListRow(
              icon: AppIcons.privacy,
              title: 'Private observations',
              subtitle:
                  'Intimacy, protection, sex drive, what pain came with, '
                  'pregnancy and ovulation tests',
              showDivider: false,
              trailing: AppToggle(
                value: _private,
                semanticLabel: 'Include private observations',
                onChanged: _busy ? null : (v) => setState(() => _private = v),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        Text(
          'Anyone who receives the file can read it. For a full backup you can '
          'restore later, use Settings, Your data, Back up instead.',
          style: AppTextStyles.body(
            fontSize: 13,
            height: 1.45,
          ).copyWith(color: context.mutedColor),
        ),
        const SectionGap(),
        ActionTile(
          icon: AppIcons.upload,
          title: 'Import period dates',
          subtitle: 'From a CSV file made by CycleCare or another app',
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const PeriodImportScreen()),
          ),
        ),
      ],
    );
  }
}
