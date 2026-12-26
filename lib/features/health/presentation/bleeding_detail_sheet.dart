import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/providers/today_provider.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/calendar_day.dart';
import '../../../widgets/widgets.dart';
import '../../journal/domain/record_symbols.dart';
import '../../tracking/application/cycle_tracker_controller.dart';
import '../../tracking/domain/cycle_models.dart';
import '../../tracking/domain/tracking_options.dart';
import 'health_widgets.dart';
import 'urgent_advice_card.dart';

/// Optional detail about bleeding on [day]: products, clots, leaks, nights and
/// what it stopped. Everything can be left blank.
Future<void> showBleedingDetailSheet(BuildContext context, {DateTime? day}) =>
    showAppSheet<void>(
      context: context,
      title: 'Bleeding detail',
      child: _BleedingDetail(day: day),
    );

class _BleedingDetail extends ConsumerStatefulWidget {
  const _BleedingDetail({this.day});
  final DateTime? day;

  @override
  ConsumerState<_BleedingDetail> createState() => _BleedingDetailState();
}

class _BleedingDetailState extends ConsumerState<_BleedingDetail> {
  late DateTime _day = calendarDay(widget.day ?? ref.read(todayProvider));
  late DailyLog _draft = _stored(_day);
  bool _saving = false;
  String? _error;

  /// Set once saved, so advice about it is seen before the sheet closes.
  bool _saved = false;

  DailyLog _stored(DateTime day) =>
      ref.read(cycleTrackerControllerProvider).valueOrNull?.logFor(day) ??
      DailyLog(date: day);

  void _edit(DailyLog Function(DailyLog) change) => setState(() {
    _draft = change(_draft);
    _saved = false;
  });

  Future<void> _pickDay() async {
    final today = ref.read(todayProvider);
    final picked = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(today.year - 3),
      lastDate: today,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _day = calendarDay(picked);
      _draft = _stored(_day);
      _saved = false;
    });
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      // Merged onto the latest record: another screen may have saved since.
      final d = _draft;
      final log = _stored(_day).copyWith(
        flow: d.flow,
        padCount: d.padCount,
        tamponCount: d.tamponCount,
        cupEmpties: d.cupEmpties,
        cupMl: d.cupMl,
        changeRate: d.changeRate,
        largeClots: d.largeClots,
        leaks: d.leaks,
        nightChanges: d.nightChanges,
        bleedingMissed: d.bleedingMissed,
      );
      await ref.read(cycleTrackerControllerProvider.notifier).saveLog(log);
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saved = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Could not save. What you entered is still here.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final log = _draft;
    const gap = SizedBox(height: AppSpacing.xl);
    const yesNo = {true: 'Yes', false: 'No'};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        ListRow(
          icon: AppIcons.calendar,
          title: _day == ref.watch(todayProvider)
              ? 'Today'
              : DateFormat('EEEE d MMMM').format(_day),
          value: 'Change',
          onTap: _saving ? null : _pickDay,
          showDivider: false,
        ),
        Text(
          'Fill in what you noticed. Leave the rest.',
          style: healthNote(context),
        ),
        gap,
        const HealthHeading('Flow'),
        ChoiceChips<FlowIntensity>(
          tone: AppTone.rose,
          symbol: flowSymbol,
          options: {for (final flow in FlowIntensity.values) flow: flow.label},
          value: log.flow,
          onChanged: (v) => _edit((l) => l.copyWith(flow: v)),
        ),
        gap,
        const HealthHeading('On your heaviest hours, you changed'),
        ChoiceChips<String>(
          tone: AppTone.rose,
          options: {for (final rate in changeRateOptions) rate: rate},
          value: log.changeRate,
          onChanged: (v) => _edit((l) => l.copyWith(changeRate: v)),
        ),
        gap,
        const HealthHeading('Clots larger than 2.5 cm'),
        ChoiceChips<bool>(
          tone: AppTone.rose,
          options: yesNo,
          value: log.largeClots,
          onChanged: (v) => _edit((l) => l.copyWith(largeClots: v)),
        ),
        gap,
        const HealthHeading('Bled through to clothes or bedding'),
        ChoiceChips<bool>(
          tone: AppTone.rose,
          options: yesNo,
          value: log.leaks,
          onChanged: (v) => _edit((l) => l.copyWith(leaks: v)),
        ),
        gap,
        const HealthHeading('Bleeding stopped you doing something'),
        ChoiceChips<bool>(
          tone: AppTone.rose,
          options: yesNo,
          value: log.bleedingMissed,
          onChanged: (v) => _edit((l) => l.copyWith(bleedingMissed: v)),
        ),
        gap,
        const HealthHeading('Counts', note: 'Only if you kept track'),
        CountField(
          label: 'Changes overnight',
          value: log.nightChanges,
          max: 20,
          onChanged: (v) => _edit((l) => l.copyWith(nightChanges: v)),
        ),
        CountField(
          label: 'Pads',
          value: log.padCount,
          max: 60,
          onChanged: (v) => _edit((l) => l.copyWith(padCount: v)),
        ),
        CountField(
          label: 'Tampons',
          value: log.tamponCount,
          max: 60,
          onChanged: (v) => _edit((l) => l.copyWith(tamponCount: v)),
        ),
        CountField(
          label: 'Cup or disc emptied',
          value: log.cupEmpties,
          max: 60,
          onChanged: (v) => _edit((l) => l.copyWith(cupEmpties: v)),
        ),
        CountField(
          label: 'Measured in the cup',
          value: log.cupMl,
          max: 1000,
          step: 5,
          unit: 'ml',
          onChanged: (v) => _edit((l) => l.copyWith(cupMl: v)),
        ),
        if (_error != null) ...[
          const SizedBox(height: AppSpacing.md),
          InfoBanner(
            icon: AppIcons.error,
            tone: AppColors.error,
            message: _error!,
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        if (_saved) ...[
          UrgentAdviceSlot(log: _stored(_day)),
          const SizedBox(height: AppSpacing.md),
          Semantics(
            liveRegion: true,
            child: Text('Saved.', style: healthBody(context)),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        PrimaryButton(
          label: _saved ? 'Done' : 'Save',
          icon: AppIcons.check,
          loading: _saving,
          onPressed: _saving
              ? null
              : _saved
              ? () => Navigator.of(context).pop()
              : _save,
        ),
      ],
    );
  }
}
