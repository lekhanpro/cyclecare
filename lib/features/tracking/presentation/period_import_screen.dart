import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/today_provider.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../application/cycle_tracker_controller.dart';
import '../application/history_importer.dart';
import '../application/life_stage_provider.dart';
import '../domain/cycle_models.dart';
import '../domain/history_import.dart';
import '../domain/history_import_plan.dart';
import '../domain/life_stage.dart';
import '../domain/period_csv_import.dart';

/// A file the person chose. [open] can be called again, to read it once more
/// with a date order.
class ImportPick {
  const ImportPick(this.name, this.open);
  final String name;
  final Stream<List<int>> Function() open;
}

Future<String?> _pickText() async {
  final picked = await FilePicker.platform.pickFiles(withData: true);
  final bytes = picked?.files.firstOrNull?.bytes;
  return bytes == null ? null : utf8.decode(bytes, allowMalformed: true);
}

/// Lets the person choose a file and returns its text. Kept for tests and
/// callers of the first importer; replacing it makes [importFilePickerProvider]
/// read that text.
final csvTextPickerProvider = Provider<Future<String?> Function()>(
  (_) => _pickText,
);

/// Lets the person choose a file, read as a stream so an Apple Health export
/// of hundreds of MB is never held in memory. Replaceable in tests.
final importFilePickerProvider = Provider<Future<ImportPick?> Function()>((
  ref,
) {
  final text = ref.watch(csvTextPickerProvider);
  if (!identical(text, _pickText)) {
    return () async {
      final value = await text();
      return value == null
          ? null
          : ImportPick('file', () => Stream.value(utf8.encode(value)));
    };
  }
  return () async {
    // Any type: many file apps do not label a .csv or .xml as one.
    final picked = await FilePicker.platform.pickFiles(withReadStream: true);
    final file = picked?.files.firstOrNull;
    if (file == null) return null;
    final path = file.path;
    if (path != null) return ImportPick(file.name, () => File(path).openRead());
    final stream = file.readStream;
    if (stream == null) return null;
    return ImportPick(file.name, () => stream);
  };
});

/// Marks periods an import added, so the last import can be undone later,
/// even after a restart.
const importedPeriodPrefix = historyImportedPrefix;

/// Bring your history: choose a file from another app, see what it holds and
/// how it meets what is recorded, choose, import, undo.
class PeriodImportScreen extends ConsumerStatefulWidget {
  const PeriodImportScreen({super.key});

  @override
  ConsumerState<PeriodImportScreen> createState() => _PeriodImportScreenState();
}

class _PeriodImportScreenState extends ConsumerState<PeriodImportScreen> {
  ImportPick? _pick;
  HistoryFile? _file;
  bool _busy = false;
  bool _useTheirs = false;

  /// The person said bleeding after a birth or loss was a period.
  bool _returned = false;
  double? _progress;
  String? _error;

  Future<void> _choose() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final pick = await ref.read(importFilePickerProvider)();
      if (!mounted) return;
      if (pick != null) {
        _pick = pick;
        _useTheirs = false;
        _returned = false;
        await _read(null);
      }
    } catch (_) {
      _error = 'Could not open that file. Try another one.';
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _read(DateOrder? order) async {
    setState(() => _busy = true);
    final file = await readHistoryStream(
      _pick!.open(),
      today: ref.read(todayProvider),
      order: order,
    );
    if (mounted) {
      setState(() {
        _file = file;
        _busy = false;
      });
    }
  }

  Future<void> _import(HistoryPlan plan) async {
    setState(() {
      _busy = true;
      _error = null;
      _progress = 0;
    });
    final importer = ref.read(historyImporterProvider);
    try {
      final record = await importer.run(
        plan,
        useTheirs: _useTheirs,
        periodsReturned: _returned,
        onProgress: (p) {
          if (mounted) setState(() => _progress = p);
        },
      );
      if (!mounted) return;
      setState(() {
        _file = null;
        _pick = null;
      });
      final n = record.count;
      showUndoToast(
        context,
        message:
            '$n ${n == 1 ? 'change' : 'changes'} imported'
            '${record.failedDays > 0 ? ', ${record.failedDays} days left out' : ''}',
        onUndo: () => importer.undo(record),
      );
    } catch (_) {
      _error =
          'The import stopped part way. Undo it below, or try again: nothing '
          'recorded twice is added twice.';
      ref.invalidate(lastHistoryImportProvider);
    }
    if (mounted) {
      setState(() {
        _busy = false;
        _progress = null;
      });
    }
  }

  Future<void> _undo({
    HistoryImportRecord? record,
    List<String> legacy = const [],
  }) async {
    final n = record?.count ?? legacy.length;
    final confirmed = await confirmAction(
      context,
      title: 'Undo the last import?',
      message: record == null
          ? '$n imported ${n == 1 ? 'period' : 'periods'} will be removed, '
                'with any changes you made to them. Daily logs stay.'
          : '$n ${n == 1 ? 'change' : 'changes'} will be taken back. '
                'Anything you changed since stays as it is.',
      confirmLabel: 'Undo import',
    );
    if (!confirmed || !mounted) return;
    setState(() => _busy = true);
    try {
      if (record != null) {
        await ref.read(historyImporterProvider).undo(record);
      } else {
        final controller = ref.read(cycleTrackerControllerProvider.notifier);
        for (final id in legacy) {
          await controller.deletePeriod(id);
        }
      }
      if (mounted) showAppToast(context, message: 'Import undone');
    } catch (_) {
      _error = 'Could not take back every change. Please try again.';
    }
    if (mounted) setState(() => _busy = false);
  }

  /// Ids of the most recent import of the first importer still recorded.
  List<String> _legacyImport(CycleTrackerState data) {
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
    final last = ref.watch(lastHistoryImportProvider).valueOrNull;
    final file = _file;
    final plan = data == null || file == null || file.error != null
        ? null
        : HistoryPlan(
            file,
            periods: data.periods,
            logs: data.logs,
            today: ref.watch(todayProvider),
          );
    final changes = plan?.changes(useTheirs: _useTheirs) ?? 0;
    final legacy = data == null || last != null
        ? const <String>[]
        : _legacyImport(data);
    final muted = AppTextStyles.body(
      fontSize: 15,
      height: 1.45,
    ).copyWith(color: context.mutedColor);

    return GlassPageScaffold(
      title: 'Bring your history',
      bottomBar: changes > 0
          ? PrimaryButton(
              key: const ValueKey('import-add'),
              label: _progress != null
                  ? 'Importing ${(_progress! * 100).round()}%'
                  : 'Import $changes ${changes == 1 ? 'change' : 'changes'}',
              icon: AppIcons.check,
              loading: _busy,
              onPressed: _busy ? null : () => _import(plan!),
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (last != null || legacy.isNotEmpty) ...[
                  PrimaryButton(
                    key: const ValueKey('import-undo'),
                    label: last != null
                        ? 'Undo last import (${last.count} '
                              '${last.count == 1 ? 'change' : 'changes'})'
                        : 'Undo last import (${legacy.length} '
                              '${legacy.length == 1 ? 'period' : 'periods'})',
                    icon: AppIcons.undo,
                    outlined: true,
                    onPressed: _busy
                        ? null
                        : () => _undo(record: last, legacy: legacy),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                PrimaryButton(
                  key: const ValueKey('import-choose'),
                  label: 'Choose a file',
                  icon: AppIcons.upload,
                  loading: _busy,
                  onPressed: _busy || data == null ? null : _choose,
                ),
              ],
            ),

      children: [
        Text('Bring your history', style: AppTextStyles.heading(fontSize: 28)),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'From Clue, Flo, Apple Health, Samsung Health, Period Tracker or a '
          'spreadsheet. The file is read on this phone. You see everything '
          'before it is added, and one tap takes it back.',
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
        if (file == null)
          ..._steps(context)
        else if (file.needsDateOrder) ...[
          const InfoBanner(
            icon: AppIcons.calendar,
            title: 'How are the dates written?',
            message: 'In this file 03/04/2026 could mean two different days.',
          ),
          const SizedBox(height: AppSpacing.md),
          PrimaryButton(
            label: '3 April, day first',
            outlined: true,
            onPressed: _busy ? null : () => _read(DateOrder.dayFirst),
          ),
          const SizedBox(height: AppSpacing.sm),
          PrimaryButton(
            label: 'March 4, month first',
            outlined: true,
            onPressed: _busy ? null : () => _read(DateOrder.monthFirst),
          ),
        ] else ...[
          if (file.error != null)
            InfoBanner(
              icon: AppIcons.warning,
              tone: AppColors.warning,
              message: file.error!,
            ),
          if (plan != null) ..._plan(context, file, plan),
          const SizedBox(height: AppSpacing.md),
          PrimaryButton(
            label: 'Choose another file',
            outlined: true,
            onPressed: _busy ? null : _choose,
          ),
        ],
      ],
    );
  }

  List<Widget> _plan(BuildContext context, HistoryFile file, HistoryPlan plan) {
    final date = DateFormat.yMMMd();
    String range(DateTime start, DateTime? end) => end == null || end == start
        ? date.format(start)
        : '${date.format(start)} to ${date.format(end)}';
    String value(Object? v) => switch (v) {
      FlowIntensity.veryHeavy => 'very heavy',
      FlowIntensity f => f.name,
      double t => '${t.toStringAsFixed(2)} °C',
      _ => '$v'.toLowerCase(),
    };
    String field(String id) => switch (id) {
      'flow' => 'flow',
      'temperatureCelsius' => 'temperature',
      _ => 'mucus',
    };
    final muted = AppTextStyles.body(
      fontSize: 14,
      height: 1.45,
    ).copyWith(color: context.mutedColor);
    int count(String id) => [
      ...plan.newValues,
      ...plan.valueClashes,
    ].where((v) => v.field == id).length;

    // Only while a birth or loss still pauses the estimates.
    final ended = ref.watch(postpartumProvider).valueOrNull;
    final after =
        ended == null ||
            ref.watch(estimatePolicyProvider).pause != EstimatePause.postpartum
        ? const <ImportedPeriod>[]
        : plan.bleedsAfter(ended.since, useTheirs: _useTheirs);

    return [
      AppCard(
        key: const ValueKey('import-found'),
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Found in this ${historyFormatName(file.format!)} file',
              style: AppTextStyles.body(
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ).copyWith(color: context.inkColor),
            ),
            if (file.first != null)
              Text(range(file.first!, file.last), style: muted),
            const SizedBox(height: AppSpacing.sm),
            for (final line in [
              _plural(file.periods.length, 'period'),
              if (file.flowDays > 0) _plural(file.flowDays, 'day', 'of flow'),
              if (file.temperatures > 0)
                _plural(file.temperatures, 'temperature'),
              if (file.mucusDays > 0)
                _plural(file.mucusDays, 'day', 'of cervical mucus'),
            ])
              Text(line),
            if (plan.daysTooOld > 0 || file.truncated)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.sm),
                child: Text(
                  'Day details from the last $historyDetailDays days are '
                  'brought in. Periods come from every year.',
                  style: muted,
                ),
              ),
          ],
        ),
      ),
      const SizedBox(height: AppSpacing.lg),
      if (plan.newPeriods.isNotEmpty) ...[
        GlassGroup(
          title: 'To add',
          subtitle: 'Newest first',
          dividerInset: AppSpacing.lg,
          padding: EdgeInsets.zero,
          children: [
            for (final period in plan.newPeriods.reversed.take(24))
              ListRow(
                title: range(period.start, period.end),
                subtitle: period.days == null
                    ? 'End not in the file'
                    : _plural(period.days!, 'day'),
                showDivider: false,
              ),
            if (plan.newPeriods.length > 24)
              ListRow(
                title:
                    'And ${_plural(plan.newPeriods.length - 24, 'more period')}',
                showDivider: false,
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
      ],
      if (after.isNotEmpty) ...[
        AppCard(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: PeriodsReturnedQuestion(
            starts: [for (final period in after) period.start],
            birth: ended!.birth,
            returned: _returned,
            onChanged: _busy ? null : (v) => setState(() => _returned = v),
          ),
        ),
        const SizedBox(height: AppSpacing.md),
      ],
      if (plan.newValues.isNotEmpty) ...[
        Text(
          'Also to add: ${[for (final id in historyImportFields)
            if (plan.newValues.any((v) => v.field == id)) switch (id) {
                'flow' => _plural(plan.newValues.where((v) => v.field == id).length, 'day', 'of flow'),
                'temperatureCelsius' => _plural(plan.newValues.where((v) => v.field == id).length, 'temperature'),
                _ => _plural(plan.newValues.where((v) => v.field == id).length, 'day', 'of mucus'),
              }].join(', ')}, on days with nothing recorded for it.',
        ),
        const SizedBox(height: AppSpacing.md),
      ],
      if (plan.clashes > 0) ...[
        AppCard(
          key: const ValueKey('import-clashes'),
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _plural(plan.clashes, 'clash', 'with what you recorded'),
                style: AppTextStyles.body(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ).copyWith(color: context.inkColor),
              ),
              const SizedBox(height: AppSpacing.xs),
              for (final clash in plan.periodClashes.take(5))
                Text(
                  'Period. Yours: ${range(clash.mine.startDate, clash.mine.endDate)}. '
                  'File: ${range(clash.theirs.start, clash.theirs.end)}.',
                  style: muted,
                ),
              for (final clash in plan.valueClashes.take(5))
                Text(
                  '${date.format(clash.day)}, ${field(clash.field)}. Yours: '
                  '${value(clash.mine)}. File: ${value(clash.value)}.',
                  style: muted,
                ),
              if (plan.clashes > 10)
                Text('And ${plan.clashes - 10} more.', style: muted),
              const SizedBox(height: AppSpacing.md),
              SegmentedTabs<bool>(
                key: const ValueKey('import-choice'),
                semanticLabel: 'For clashes',
                segments: const [
                  SegmentOption(value: false, label: 'Keep mine'),
                  SegmentOption(value: true, label: 'Use theirs'),
                ],
                value: _useTheirs,
                onChanged: _busy ? null : (v) => setState(() => _useTheirs = v),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                _useTheirs
                    ? 'The file’s dates and values replace yours on these '
                          'days only.'
                    : 'Yours stay as they are. Only what is new is added.',
                style: muted,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
      ],
      if (plan.samePeriods + plan.sameValues > 0)
        Text(
          '${plan.samePeriods + plan.sameValues} already recorded the same '
          'way. Those stay as they are.',
        ),
      if (plan.changes(useTheirs: true) == 0)
        Text('Nothing new to add from this file.', style: muted),
      for (final row in file.skipped.take(10))
        Text(
          row.line == 0
              ? '${row.reason}: left out.'
              : 'Line ${row.line}: ${row.reason.toLowerCase()}.',
          style: muted,
        ),
      if (file.skipped.length > 10)
        Text('And ${file.skipped.length - 10} more lines.', style: muted),
      if (count('flow') > 0 && file.format == HistoryFormat.appleHealth)
        Text(
          'Days Apple Health marks as bleeding without an amount become '
          'period days, with the amount left unrecorded.',
          style: muted,
        ),
    ];
  }

  List<Widget> _steps(BuildContext context) => [
    Text('How to get your file', style: AppTextStyles.heading(fontSize: 20)),
    const SizedBox(height: AppSpacing.xs),
    Text(
      'Menus change between versions; these are the usual steps.',
      style: AppTextStyles.body(
        fontSize: 14,
      ).copyWith(color: context.mutedColor),
    ),
    for (final (app, steps) in _appSteps) ...[
      const SizedBox(height: AppSpacing.md),
      AppCard(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                app,
                style: AppTextStyles.body(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ).copyWith(color: context.inkColor),
              ),
            ),
            for (final (i, step) in steps.indexed)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.xs),
                child: Text(steps.length == 1 ? step : '${i + 1}. $step'),
              ),
          ],
        ),
      ),
    ],
  ];
}

/// "Was this a period?", for bleeding a file has after a birth or loss.
/// Estimates wait unless the answer is yes.
class PeriodsReturnedQuestion extends StatelessWidget {
  const PeriodsReturnedQuestion({
    super.key,
    required this.starts,
    required this.birth,
    required this.returned,
    required this.onChanged,
  });

  final List<DateTime> starts;

  /// False after a loss, where a birth is never spoken of.
  final bool birth;
  final bool returned;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final one = starts.length == 1;
    final title = one ? 'Was this a period?' : 'Were these periods?';
    final first = DateFormat('d MMMM').format(starts.first);
    final after = birth ? 'after the birth' : 'after your pregnancy ended';
    return Column(
      key: const ValueKey('periods-returned'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            style: AppTextStyles.body(
              fontSize: 17,
              fontWeight: FontWeight.w700,
            ).copyWith(color: context.inkColor),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          one
              ? 'Your history has bleeding from $first, $after. '
                    'Estimates wait unless it was a period.'
              : 'Your history has bleeding ${starts.length} times $after, '
                    'first on $first. Estimates wait unless they were '
                    'periods.',
          style: AppTextStyles.body(
            fontSize: 14,
            height: 1.45,
          ).copyWith(color: context.mutedColor),
        ),
        const SizedBox(height: AppSpacing.md),
        SegmentedTabs<bool>(
          semanticLabel: title,
          segments: const [
            SegmentOption(value: false, label: 'No or not sure'),
            SegmentOption(value: true, label: 'Yes'),
          ],
          value: returned,
          onChanged: onChanged,
        ),
      ],
    );
  }
}

String _plural(int n, String word, [String? tail]) {
  final plural = word.endsWith('sh') || word.endsWith('ch')
      ? '${word}es'
      : '${word}s';
  return '$n ${n == 1 ? word : plural}${tail == null ? '' : ' $tail'}';
}

const _appSteps = [
  (
    'Clue',
    [
      'In Clue, open the menu, then Settings.',
      'Tap Download my data, then Request data.',
      'Open the email from Clue and download the file. It is a ZIP, and the password is in the email.',
      'Open the ZIP in your Files app and choose measurements.json. An older backup ending in .cluedata works too.',
    ],
  ),
  (
    'Flo',
    [
      'In Flo, open your profile, then Help, then Contact us, and ask for a copy of your data.',
      'Flo emails you a ZIP. Open it in your Files app.',
      'Choose the .json file inside.',
    ],
  ),
  (
    'Apple Health',
    [
      'On the iPhone, open Health and tap your picture.',
      'Tap Export All Health Data, then Export.',
      'Send export.zip to this phone and open it in your Files app.',
      'Choose export.xml in the apple_health_export folder. A large file is fine.',
    ],
  ),
  (
    'Samsung Health',
    [
      'In Samsung Health, open the menu, then Settings.',
      'Tap Download personal data, then Download.',
      'In My Files, open Download, then Samsung Health, then the newest folder.',
      'Choose the CSV file with cycle in its name.',
    ],
  ),
  (
    'Period Tracker',
    [
      'Use its backup or export to save a CSV file to this phone.',
      'Choose that file. Columns called start date and end date are all it needs.',
    ],
  ),
  (
    'A spreadsheet',
    [
      'Save it as CSV with a start date column, and an end date column if you have it. A date and a flow column, one row per day, works too.',
    ],
  ),
];
