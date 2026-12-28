import 'dart:convert';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/platform/hand_out.dart';
import '../../../core/providers/today_provider.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/calendar_day.dart';
import '../../../widgets/widgets.dart';
import '../../health/application/health_controller.dart';
import '../../health/application/medicine_controller.dart';
import '../../health/application/premenstrual_controller.dart';
import '../../health/domain/condition_packs.dart';
import '../../health/domain/premenstrual_checkin.dart';
import '../../period_care/application/period_care_report_provider.dart';
import '../../health_connect/application/health_connect_controller.dart';
import '../../health_connect/domain/phone_report.dart';
import '../application/cycle_report_pdf.dart';
import '../application/cycle_tracker_controller.dart';
import '../application/life_stage_provider.dart';
import '../domain/cycle_health_report.dart';
import '../domain/cycle_report.dart';
import 'cycle_report_preview.dart';
import 'log_tiles.dart' show LogWrap, recordedSymbol;

/// Hands a finished file to the share sheet. Replaceable in tests.
final reportSharerProvider =
    Provider<Future<void> Function(Uint8List bytes, String name, String mime)>(
      (_) => (bytes, name, mime) async {
        if (kIsWeb) {
          await HandOut.file(bytes, name: name, mime: mime);
          return;
        }
        await SharePlus.instance.share(
          ShareParams(
            files: [XFile.fromData(bytes, mimeType: mime, name: name)],
            fileNameOverrides: [name],
            subject: 'Cycle report',
          ),
        );
      },
    );

enum _Span {
  three('3 months'),
  six('6 months'),
  twelve('12 months'),
  custom('Custom');

  const _Span(this.label);
  final String label;

  int get months => switch (this) {
    three => 3,
    six => 6,
    twelve => 12,
    custom => 0,
  };
}

/// Builds a report for an appointment, shows exactly what is in it, then
/// shares it as a PDF or as plain text.
class HealthReportScreen extends ConsumerStatefulWidget {
  const HealthReportScreen({super.key});

  @override
  ConsumerState<HealthReportScreen> createState() => _HealthReportScreenState();
}

class _HealthReportScreenState extends ConsumerState<HealthReportScreen> {
  _Span _span = _Span.six;
  late DateTimeRange _custom = _rangeFor(_Span.six);
  final _symptoms = <String>{};

  // Everything optional starts off, every time the screen opens.
  bool _medication = false;
  bool _tests = false;
  bool _estimates = false;
  bool _moods = false;
  bool _premenstrual = false;
  bool _painContext = false;
  bool _notes = false;
  bool _name = false;

  bool _busy = false;
  CycleReport? _report;
  String _text = '';
  String? _error;

  DateTimeRange get _range =>
      _span == _Span.custom ? _custom : _rangeFor(_span);

  DateTimeRange _rangeFor(_Span span) {
    final today = ref.read(todayProvider);
    return DateTimeRange(
      start: DateTime(today.year, today.month - span.months, today.day + 1),
      end: today,
    );
  }

  Future<void> _guard(String failure, Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (_) {
      if (mounted) setState(() => _error = failure);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _prepare() => _guard(
    'Could not read all your records. Nothing was changed. Please try again.',
    () async {
      final data = await ref.read(cycleTrackerControllerProvider.future);
      await ref.read(painEntriesProvider.notifier).ready();
      final checkIns = _premenstrual
          ? (await ref.read(checkInsProvider.future)).values.toList()
          : const <CheckIn>[];
      final doses = _medication
          ? (await ref.read(medicineDaysProvider.future)).all
          : const <MedicineDose>[];
      final range = _range;
      final periodCare = await ref.read(
        periodCareSectionsProvider((start: range.start, end: range.end)).future,
      );
      final name = data.preferences.profileName.trim();
      final options = HealthReportOptions(
        start: range.start,
        end: range.end,
        symptoms: Set.of(_symptoms),
        includeMedication: _medication,
        includeTests: _tests,
        includeEstimates: _estimates,
        includeMoods: _moods,
        includePremenstrual: _premenstrual,
        includePainContext: _painContext,
        includeNotes: _notes,
        name: _name && name.isNotEmpty ? name : null,
      );
      final entries = ref.read(painEntriesProvider);
      // An estimate that is paused, for example in pregnancy, stays out.
      final prediction = ref.read(estimatePolicyProvider).period
          ? data.prediction
          : null;
      final phone = await ref.read(healthConnectProvider.future);
      final report = withPhoneSources(
        buildCycleReport(
          periods: data.periods,
          logs: data.logs,
          painEntries: entries,
          checkIns: checkIns,
          medicineDoses: doses,
          prediction: prediction,
          options: options,
          today: ref.read(todayProvider),
          periodCare: periodCare,
        ),
        phone.marks,
        data.periods,
        tests: _tests,
      );
      final text = buildCycleHealthReport(
        periods: data.periods,
        logs: data.logs,
        painEntries: entries,
        checkIns: checkIns,
        medicineDoses: doses,
        prediction: prediction,
        options: options,
        referenceDate: ref.read(todayProvider),
      ) + phoneSourcesText(report);
      if (mounted) {
        setState(() {
          _report = report;
          _text = '$text${sectionsAsText(periodCare)}';
        });
      }
    },
  );

  String _fileName(String extension) =>
      'cycle-report-${DateFormat('yyyy-MM-dd').format(_report!.created)}'
      '.$extension';

  Future<void> _sharePdf() => _guard(
    'The PDF could not be shared. You can try again or use plain text.',
    () async {
      final bytes = await buildCycleReportPdf(
        _report!,
        regular: await rootBundle.load('assets/fonts/DMSans-Regular.ttf'),
        bold: await rootBundle.load('assets/fonts/DMSans-Bold.ttf'),
      );
      await ref.read(reportSharerProvider)(
        bytes,
        _fileName('pdf'),
        'application/pdf',
      );
    },
  );

  Future<void> _shareText() => _guard(
    'The report could not be shared. You can try again or copy it.',
    () => ref.read(reportSharerProvider)(
      Uint8List.fromList(utf8.encode(_text)),
      _fileName('txt'),
      'text/plain',
    ),
  );

  Future<void> _copy() => _guard('Could not copy the report.', () async {
    await Clipboard.setData(ClipboardData(text: _text));
    if (mounted) showAppToast(context, message: 'Report copied');
  });

  Future<void> _chooseSpan(_Span span) async {
    if (span == _Span.custom) {
      final picked = await showDateRangePicker(
        context: context,
        firstDate: DateTime(1990),
        lastDate: ref.read(todayProvider),
        initialDateRange: _range,
      );
      if (picked == null || !mounted) return;
      _custom = DateTimeRange(
        start: calendarDay(picked.start),
        end: calendarDay(picked.end),
      );
    }
    setState(() => _span = span);
  }

  void _useSuggestions(ConditionSuggestions suggestions, List<String> logged) =>
      setState(() {
        _symptoms.addAll(suggestions.symptoms.where(logged.contains));
        // Private sections are never switched on for someone.
        if (suggestions.report.contains(ReportFocus.moods)) _moods = true;
        if (suggestions.premenstrualCheckIn) _premenstrual = true;
      });

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(cycleTrackerControllerProvider);
    // Loaded here so the diary is ready by the time the report is built.
    ref.watch(painEntriesProvider);
    final report = _report;
    return GlassPageScaffold(
      title: 'Report for an appointment',
      bottomBar: !state.hasValue
          ? null
          : report == null
          ? PrimaryButton(
              label: 'Preview report',
              icon: AppIcons.eye,
              loading: _busy,
              onPressed: _busy ? null : _prepare,
            )
          : PrimaryButton(
              label: 'Share PDF',
              icon: AppIcons.pdf,
              loading: _busy,
              onPressed: _busy ? null : _sharePdf,
            ),
      children: [
        state.when(
          loading: () => const SkeletonListRows(),
          error: (_, __) => ErrorRetryView(
            noteTitle: 'Could not load your records',
            noteMessage: 'Nothing was changed. Try again.',
            retryLabel: 'Try again',
            onRetry: () => ref.invalidate(cycleTrackerControllerProvider),
          ),
          data: (data) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_error != null) ...[
                InfoBanner(
                  icon: AppIcons.error,
                  tone: AppColors.error,
                  message: _error!,
                ),
                const SizedBox(height: AppSpacing.lg),
              ],
              ...report == null ? _form(data) : _preview(report),
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> _preview(CycleReport report) => [
    Text('Check it first', style: AppTextStyles.heading(fontSize: 28)),
    const SizedBox(height: AppSpacing.xs),
    Text(
      'This is everything in the PDF. It leaves your phone only when you '
      'share it.',
      style: _muted(context),
    ),
    const SizedBox(height: AppSpacing.lg),
    PrimaryButton(
      label: 'Change what is included',
      icon: AppIcons.sliders,
      outlined: true,
      onPressed: _busy ? null : () => setState(() => _report = null),
    ),
    const SizedBox(height: AppSpacing.lg),
    CycleReportPreview(report: report),
    const SectionGap(),
    const SectionHeader(title: 'Plain text'),
    PrimaryButton(
      label: 'Share as text',
      icon: AppIcons.share,
      outlined: true,
      onPressed: _busy ? null : _shareText,
    ),
    const SizedBox(height: AppSpacing.sm),
    PrimaryButton(
      label: 'Copy text',
      icon: AppIcons.copy,
      outlined: true,
      onPressed: _busy ? null : _copy,
    ),
  ];

  List<Widget> _form(CycleTrackerState data) {
    final range = _range;
    final logged =
        data.logs
            .where(
              (l) =>
                  !l.date.isBefore(range.start) && !l.date.isAfter(range.end),
            )
            .expand((l) => l.symptoms)
            .toSet()
            .toList()
          ..sort();
    final suggestions = ref.watch(conditionSuggestionsProvider);
    final hasName = data.preferences.profileName.trim().isNotEmpty;

    Widget row(
      String symbol,
      String title,
      String? subtitle,
      bool value,
      ValueChanged<bool> onChanged,
    ) => ListRow(
      leading: AppSymbol(symbol, size: 44),
      title: title,
      subtitle: subtitle,
      showDivider: false,
      trailing: AppToggle(
        value: value,
        semanticLabel: title,
        onChanged: _busy ? null : onChanged,
      ),
    );

    return [
      Text(
        'Made on this phone. Periods, bleeding and pain are always in it.',
        style: _muted(context),
      ),
      const SectionGap(),
      SegmentedTabs<_Span>(
        semanticLabel: 'Dates',
        segments: [
          for (final span in _Span.values)
            SegmentOption(value: span, label: span.label),
        ],
        value: _span,
        onChanged: _busy ? null : _chooseSpan,
      ),
      const SizedBox(height: AppSpacing.sm),
      Text(
        '${DateFormat.yMMMd().format(range.start)} to '
        '${DateFormat.yMMMd().format(range.end)}',
        style: _muted(context),
      ),
      const SectionGap(),
      SectionHeader(
        title: 'Symptoms',
        subtitle: logged.isEmpty ? null : 'Tap the ones to include',
      ),
      if (logged.isEmpty)
        Text('No symptoms logged in these dates.', style: _muted(context))
      else
        AppCard(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: LogWrap(
            children: [
              for (final symptom in logged)
                ItemPill(
                  label: symptom,
                  symbol: recordedSymbol(symptom),
                  icon: AppIcons.tag,
                  tone: AppTone.violet,
                  selected: _symptoms.contains(symptom),
                  onTap: () => setState(
                    () => _symptoms.contains(symptom)
                        ? _symptoms.remove(symptom)
                        : _symptoms.add(symptom),
                  ),
                ),
            ],
          ),
        ),
      if (!suggestions.isEmpty) ...[
        const SizedBox(height: AppSpacing.md),
        PrimaryButton(
          label: 'Use suggestions for my conditions',
          icon: AppIcons.check,
          outlined: true,
          onPressed: () => _useSuggestions(suggestions, logged),
        ),
      ],
      const SectionGap(),
      GlassGroup(
        padding: EdgeInsets.zero,
        dividerInset: 72,
        title: 'Also include',
        subtitle: 'Off unless you choose them',
        children: [
          row(
            'medicine',
            'Medicines',
            'Names, doses and days taken',
            _medication,
            (v) => setState(() => _medication = v),
          ),
          row('mood', 'Moods', null, _moods, (v) => setState(() => _moods = v)),
          row(
            'premenstrual_days',
            'Premenstrual check-in',
            'Averages before and after periods',
            _premenstrual,
            (v) => setState(() => _premenstrual = v),
          ),
          row(
            'pain_diary',
            'What pain came with',
            'Sex, bowel movements, peeing, missed days',
            _painContext,
            (v) => setState(() => _painContext = v),
          ),
          row(
            'lh_test_due',
            'Tests and fertility signs',
            'Pregnancy and LH tests, temperature, mucus, test notes',
            _tests,
            (v) => setState(() => _tests = v),
          ),
          row(
            'journal',
            'My notes',
            'Everything you wrote on days, periods and pain',
            _notes,
            (v) => setState(() => _notes = v),
          ),
          row(
            'predictions',
            'Next period estimate',
            null,
            _estimates,
            (v) => setState(() => _estimates = v),
          ),
          if (hasName)
            row(
              'profile',
              'My name',
              data.preferences.profileName.trim(),
              _name,
              (v) => setState(() => _name = v),
            ),
        ],
      ),
    ];
  }

  TextStyle _muted(BuildContext context) => AppTextStyles.body(
    fontSize: 15,
    height: 1.45,
  ).copyWith(color: context.mutedColor);
}
