import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/today_provider.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../tracking/application/cycle_tracker_controller.dart';
import '../../tracking/domain/cycle_models.dart';
import '../../tracking/domain/tracking_options.dart';
import '../domain/check_in.dart';

/// What came of a check-in.
enum CheckInResult { saved, openLog }

/// "How are you today?": three questions on one sheet, each one optional.
Future<CheckInResult?> showCheckIn(BuildContext context) =>
    showGlassSheet<CheckInResult>(
      context: context,
      builder: (_) => const CheckInSheet(),
    );

class CheckInSheet extends ConsumerStatefulWidget {
  const CheckInSheet({super.key});

  @override
  ConsumerState<CheckInSheet> createState() => _CheckInSheetState();
}

class _CheckInSheetState extends ConsumerState<CheckInSheet> {
  static const _nothing = 'nothing';

  late final DateTime _day = ref.read(todayProvider);
  late final DailyLog? _log = ref
      .read(cycleTrackerControllerProvider)
      .valueOrNull
      ?.logFor(_day);
  late final CheckIn _before = CheckIn.of(_log, offered: moodOptions);
  late CheckIn _now = _before;

  /// "Nothing to note" was picked. It answers the question for the person and
  /// is not written anywhere: no symptom noted is not the same as none.
  bool _nothingToNote = false;
  bool _saving = false;
  String? _failure;

  bool get _changed => !_now.sameAs(_before);

  void _moods(Set<String> next) {
    final kept = _log?.moods.where((m) => !moodOptions.contains(m)).length ?? 0;
    if (next.length + kept > DailyLog.maxMoods) {
      setState(
        () => _failure = 'A day holds up to ${DailyLog.maxMoods} moods.',
      );
      return;
    }
    setState(() {
      _failure = null;
      _now = _now.copyWith(moods: next);
    });
  }

  void _body(Set<String> next) => setState(() {
    final picked = next.contains(_nothing) && !_nothingToNote;
    _nothingToNote = picked;
    _now = _now.copyWith(
      symptoms: picked ? const <String>{} : ({...next}..remove(_nothing)),
    );
  });

  Future<void> _save() async {
    if (!_changed) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      _saving = true;
      _failure = null;
    });
    try {
      await ref
          .read(cycleTrackerControllerProvider.notifier)
          .patchLog(_day, (latest) => _now.applyTo(latest, before: _before));
      if (mounted) Navigator.pop(context, CheckInResult.saved);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _failure = 'Could not save. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) => SheetScaffold(
    title: 'How are you today?',
    action: GlassButton(
      key: const ValueKey('check-in-save'),
      label: _changed ? 'Save' : 'Done',
      expand: true,
      state: _saving ? GlassButtonState.loading : GlassButtonState.idle,
      onPressed: _save,
    ),
    // Full width: the sheet centres what it holds, and a form that is only as
    // wide as its widest row of chips would move whenever one is picked.
    child: SizedBox(
      width: double.infinity,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Answer what you like and skip the rest.',
            style: AppTextStyles.subheadline.copyWith(
              color: context.mutedColor,
            ),
          ),
          const _Question('Mood'),
          ChoiceChipGroup<String>(
            semanticLabel: 'Mood',
            choices: [for (final m in moodOptions) Choice(m, m)],
            selected: _now.moods,
            onChanged: _saving ? null : _moods,
          ),
          const _Question('Energy'),
          ChoiceChipGroup<String>(
            semanticLabel: 'Energy',
            single: true,
            choices: [for (final e in energyOptions) Choice(e, e)],
            selected: {?_now.energy},
            onChanged: _saving
                ? null
                : (next) => setState(
                    () => _now = _now.copyWith(energy: next.firstOrNull),
                  ),
          ),
          const _Question('Body'),
          ChoiceChipGroup<String>(
            semanticLabel: 'Body',
            choices: [
              for (final s in checkInSymptoms) Choice(s, s),
              const Choice(_nothing, 'Nothing to note'),
            ],
            selected: {..._now.symptoms, if (_nothingToNote) _nothing},
            onChanged: _saving ? null : _body,
          ),
          const SizedBox(height: AppSpacing.md),
          GlassButton(
            label: 'More in your log',
            kind: GlassButtonKind.quiet,
            compact: true,
            icon: AppIcons.notes,
            onPressed: _saving
                ? null
                : () => Navigator.pop(context, CheckInResult.openLog),
          ),
          if (_failure case final failure?)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.md),
              child: Semantics(
                liveRegion: true,
                child: InfoBanner(
                  icon: AppIcons.warning,
                  tone: AppColors.error,
                  message: failure,
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

class _Question extends StatelessWidget {
  const _Question(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.xl, bottom: AppSpacing.xs),
    child: Semantics(
      header: true,
      child: Text(
        text,
        style: AppTextStyles.headline.copyWith(color: context.inkColor),
      ),
    ),
  );
}
