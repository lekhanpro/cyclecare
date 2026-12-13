import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../application/cycle_tracker_controller.dart';
import '../domain/cycle_health_report.dart';

class HealthReportScreen extends ConsumerStatefulWidget {
  const HealthReportScreen({super.key});

  @override
  ConsumerState<HealthReportScreen> createState() => _HealthReportScreenState();
}

class _HealthReportScreenState extends ConsumerState<HealthReportScreen> {
  late DateTimeRange _range;
  final _symptoms = <String>{};
  bool _medication = false;
  bool _tests = false;
  bool _estimates = false;
  bool _busy = false;
  String? _preview;
  String? _error;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _range = DateTimeRange(
      start: DateTime(now.year, now.month - 5, 1),
      end: DateTime(now.year, now.month, now.day),
    );
  }

  Future<void> _prepare() async {
    final data = ref.read(cycleTrackerControllerProvider).valueOrNull;
    if (data == null || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      final diary = <String>[];
      for (final raw
          in prefs.getStringList('cyclecare.pain_entries.v1') ?? <String>[]) {
        final entry = jsonDecode(raw) as Map<String, dynamic>;
        final date = DateTime.parse(entry['date'] as String);
        final day = DateTime(date.year, date.month, date.day);
        if (day.isBefore(_range.start) || day.isAfter(_range.end)) continue;
        diary.add(
          '${DateFormat('yyyy-MM-dd').format(day)}: pain ${entry['severity']}/10; '
          'locations ${(entry['locations'] as List<dynamic>? ?? []).join(', ')}; '
          'activities ${entry['painInterference'] ?? 'not logged'}',
        );
      }
      final report = buildCycleHealthReport(
        periods: data.periods,
        logs: data.logs,
        prediction: data.prediction,
        painDiaryRows: diary,
        options: HealthReportOptions(
          start: _range.start,
          end: _range.end,
          symptoms: Set.of(_symptoms),
          includeMedication: _medication,
          includeTests: _tests,
          includeEstimates: _estimates,
        ),
      );
      if (mounted) setState(() => _preview = report);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Could not read all report records. '
              'Your saved data is unchanged. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _share() async {
    final text = _preview;
    if (text == null || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final box = context.findRenderObject() as RenderBox?;
      await Share.shareXFiles(
        [
          XFile.fromData(
            Uint8List.fromList(utf8.encode(text)),
            mimeType: 'text/plain',
            name: 'cyclecare-health-report.txt',
          ),
        ],
        fileNameOverrides: ['cyclecare-health-report.txt'],
        subject: 'CycleCare cycle-health report',
        sharePositionOrigin: box == null
            ? null
            : box.localToGlobal(Offset.zero) & box.size,
      );
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'The share sheet could not open. '
              'You can retry or copy the preview.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _copy() async {
    try {
      await Clipboard.setData(ClipboardData(text: _preview!));
      if (mounted) showAppToast(context, message: 'Report copied');
    } catch (_) {
      if (mounted)
        setState(() => _error = 'Could not copy the report. Please try again.');
    }
  }

  Future<void> _chooseDates() async {
    final selected = await showDateRangePicker(
      context: context,
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
      initialDateRange: _range,
    );
    if (selected != null && mounted) setState(() => _range = selected);
  }

  Widget _toggleRow({
    required IconData icon,
    required String title,
    String? subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) => ListRow(
    icon: icon,
    title: title,
    subtitle: subtitle,
    showDivider: false,
    trailing: AppToggle(
      value: value,
      semanticLabel: title,
      onChanged: _busy ? null : onChanged,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(cycleTrackerControllerProvider);
    final range =
        '${DateFormat.yMMMd().format(_range.start)} – ${DateFormat.yMMMd().format(_range.end)}';
    final previewing = _preview != null;
    return GlassPageScaffold(
      title: 'Cycle-health report',
      bottomBar: state.hasValue
          ? (previewing
                ? PrimaryButton(
                    label: 'Share report file',
                    icon: AppIcons.share,
                    loading: _busy,
                    onPressed: _busy ? null : _share,
                  )
                : PrimaryButton(
                    label: 'Preview report',
                    icon: AppIcons.eye,
                    loading: _busy,
                    onPressed: _busy ? null : _prepare,
                  ))
          : null,
      children: [
        state.when(
          loading: () => const SkeletonListRows(),
          error: (_, __) => ErrorRetryView(
            noteTitle: 'Could not load your records',
            noteMessage: 'Nothing was changed. Try again.',
            retryLabel: 'Try loading records again',
            onRetry: () => ref.invalidate(cycleTrackerControllerProvider),
          ),
          data: (data) {
            final available =
                data.logs.expand((l) => l.symptoms).toSet().toList()..sort();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: previewing
                  ? [
                      Text(
                        'Report preview',
                        style: AppTextStyles.heading(fontSize: 30),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Only this preview is copied or shared. The report is '
                        'separate from your backup.',
                        style: AppTextStyles.body(
                          fontSize: 15,
                          height: 1.45,
                        ).copyWith(color: context.mutedColor),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      Row(
                        children: [
                          Expanded(
                            child: PrimaryButton(
                              label: 'Edit selection',
                              icon: AppIcons.sliders,
                              outlined: true,
                              onPressed: _busy
                                  ? null
                                  : () => setState(() => _preview = null),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: PrimaryButton(
                              label: 'Copy report',
                              icon: AppIcons.copy,
                              outlined: true,
                              onPressed: _busy ? null : _copy,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      AppCard(
                        child: SelectableText(
                          _preview!,
                          style: AppTextStyles.body(
                            fontSize: 14,
                            height: 1.6,
                          ).copyWith(color: context.inkColor),
                        ),
                      ),
                      ..._errorLine(context),
                    ]
                  : [
                      Text(
                        'Build your report',
                        style: AppTextStyles.heading(fontSize: 30),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Made offline, with a preview before anything is '
                        'shared. Sensitive details start off.',
                        style: AppTextStyles.body(
                          fontSize: 15,
                          height: 1.45,
                        ).copyWith(color: context.mutedColor),
                      ),
                      const SectionGap(),
                      GlassGroup(
                        children: [
                          ListRow(
                            icon: AppIcons.calendarRange,
                            title: 'Dates',
                            subtitle: range,
                            value: 'Change',
                            showDivider: false,
                            onTap: _busy ? null : _chooseDates,
                          ),
                        ],
                      ),
                      const SectionGap(),
                      Semantics(
                        header: true,
                        child: const SectionHeader(
                          title: 'Symptoms to include',
                          subtitle: 'Counted by day in the report',
                        ),
                      ),
                      if (available.isEmpty)
                        Text(
                          'No symptoms recorded yet.',
                          style: AppTextStyles.body(
                            fontSize: 14,
                          ).copyWith(color: context.mutedColor),
                        )
                      else
                        Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.sm,
                          children: [
                            for (final symptom in available)
                              SelectableChip(
                                label: symptom,
                                selected: _symptoms.contains(symptom),
                                onSelected: _busy
                                    ? (_) {}
                                    : (selected) => setState(() {
                                        if (selected) {
                                          _symptoms.add(symptom);
                                        } else {
                                          _symptoms.remove(symptom);
                                        }
                                      }),
                              ),
                          ],
                        ),
                      const SectionGap(),
                      GlassGroup(
                        title: 'Also include',
                        subtitle: 'Off unless you choose them',
                        children: [
                          _toggleRow(
                            icon: AppIcons.medicine,
                            title: 'Medication',
                            value: _medication,
                            onChanged: (v) => setState(() => _medication = v),
                          ),
                          _toggleRow(
                            icon: AppIcons.bloodTest,
                            title: 'Reproductive observations',
                            subtitle:
                                'LH and pregnancy tests, BBT and its '
                                'context, mucus and test notes',
                            value: _tests,
                            onChanged: (v) => setState(() => _tests = v),
                          ),
                          _toggleRow(
                            icon: AppIcons.calendar,
                            title: 'Calendar estimate',
                            subtitle:
                                'In a separate, labelled estimates '
                                'section',
                            value: _estimates,
                            onChanged: (v) => setState(() => _estimates = v),
                          ),
                        ],
                      ),
                      ..._errorLine(context),
                    ],
            );
          },
        ),
      ],
    );
  }

  List<Widget> _errorLine(BuildContext context) => [
    if (_error != null) ...[
      const SizedBox(height: AppSpacing.lg),
      InfoBanner(icon: AppIcons.error, tone: AppColors.error, message: _error!),
    ],
  ];
}
