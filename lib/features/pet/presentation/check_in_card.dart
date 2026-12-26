import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/today_provider.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../widgets/widgets.dart';
import '../../tracking/application/cycle_tracker_controller.dart';
import '../../tracking/domain/cycle_models.dart';
import '../../tracking/domain/logging_catalog_groups.dart';
import '../../tracking/domain/tracking_options.dart';
import '../../tracking/presentation/open_log.dart';
import '../domain/check_in.dart';

/// "How are you today?": mood, energy and body, all in sight.
///
/// A tap is saved, and the same tap again takes it back. Nothing chosen means
/// nothing recorded, never "none".
class CheckInCard extends ConsumerStatefulWidget {
  const CheckInCard({super.key});

  @override
  ConsumerState<CheckInCard> createState() => _CheckInCardState();
}

class _CheckInCardState extends ConsumerState<CheckInCard> {
  /// What was tapped, until it is stored. The pill answers the finger, not the
  /// phone's storage.
  CheckIn? _ahead;
  int _saving = 0;

  DailyLog? _log() => ref
      .read(cycleTrackerControllerProvider)
      .valueOrNull
      ?.logFor(ref.read(todayProvider));

  Future<void> _change(CheckIn Function(CheckIn now) change) async {
    final log = _log();
    // From the last tap, not the last frame: two can land in one.
    final now = _ahead ?? CheckIn.of(log, offered: checkInMoods);
    final next = change(now);
    final others =
        log?.moods.where((mood) => !checkInMoods.contains(mood)).length ?? 0;
    if (next.moods.length > now.moods.length &&
        next.moods.length + others > DailyLog.maxMoods) {
      showAppToast(
        context,
        message: 'A day holds up to ${DailyLog.maxMoods} moods.',
        kind: ToastKind.info,
      );
      return;
    }
    setState(() {
      _ahead = next;
      _saving++;
    });
    var saved = true;
    try {
      await ref
          .read(cycleTrackerControllerProvider.notifier)
          .patchLog(
            ref.read(todayProvider),
            (latest) => next.applyTo(latest, before: now),
          );
    } catch (_) {
      saved = false;
    }
    if (!mounted) return;
    setState(() {
      if (--_saving == 0 || !saved) _ahead = null;
    });
    if (!saved) {
      showAppToast(
        context,
        message: 'Could not save. Please try again.',
        kind: ToastKind.error,
      );
    }
  }

  static Set<String> _toggled(Set<String> from, String item) =>
      from.contains(item) ? ({...from}..remove(item)) : {...from, item};

  static IconData? _icon(String field, String label) {
    final name = LogPick.of(field, label)?.option.icon;
    return name == null ? null : AppIcons.named(name);
  }

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(todayProvider);
    final log = ref.watch(
      cycleTrackerControllerProvider.select(
        (tracker) => tracker.valueOrNull?.logFor(today),
      ),
    );
    final now = _ahead ?? CheckIn.of(log, offered: checkInMoods);
    return AppCard(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(
            title: 'How are you today?',
            actionLabel: 'Log',
            onAction: () => openLog(context, ref),
            padding: EdgeInsets.zero,
          ),
          _Row(
            label: 'Mood',
            pills: [
              for (final mood in checkInMoods)
                ItemPill(
                  key: ValueKey('check-in-$mood'),
                  label: mood,
                  icon: _icon('mood', mood),
                  tone: AppTone.peach,
                  selected: now.moods.contains(mood),
                  onTap: () => _change(
                    (now) => now.copyWith(moods: _toggled(now.moods, mood)),
                  ),
                ),
            ],
          ),
          _Row(
            label: 'Energy',
            pills: [
              for (final (i, energy) in energyOptions.indexed)
                ItemPill(
                  key: ValueKey('check-in-$energy'),
                  label: energy,
                  icon: AppIcons.energy,
                  level: (i + 1) / energyOptions.length,
                  tone: AppTone.honey,
                  exclusive: true,
                  selected: now.energy == energy,
                  onTap: () => _change(
                    (now) => now.copyWith(
                      energy: now.energy == energy ? null : energy,
                    ),
                  ),
                ),
            ],
          ),
          _Row(
            label: 'Body',
            pills: [
              for (final symptom in checkInSymptoms)
                ItemPill(
                  key: ValueKey('check-in-$symptom'),
                  label: symptom,
                  icon:
                      _icon('symptomsBody', symptom) ??
                      _icon('symptomsDigestion', symptom) ??
                      _icon('symptomsRest', symptom),
                  tone: AppTone.violet,
                  selected: now.symptoms.contains(symptom),
                  onTap: () => _change(
                    (now) =>
                        now.copyWith(symptoms: _toggled(now.symptoms, symptom)),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.pills});
  final String label;
  final List<Widget> pills;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    label: label,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(
            top: AppSpacing.sm,
            bottom: AppSpacing.xxs,
          ),
          child: ExcludeSemantics(
            child: Text(
              label,
              style: AppTextStyles.footnote.copyWith(color: context.mutedColor),
            ),
          ),
        ),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xxs,
          children: pills,
        ),
      ],
    ),
  );
}
