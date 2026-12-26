import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_settings_provider.dart';
import '../../../core/providers/today_provider.dart';
import '../../../core/theme/cyclecare_theme.dart';
import '../../../core/utils/calendar_day.dart';
import '../../../widgets/widgets.dart';
import '../../tracking/application/log_preferences_controller.dart';
import '../../tracking/domain/cycle_models.dart';
import '../../tracking/domain/logging_catalog.dart';
import '../../tracking/domain/logging_catalog_groups.dart';
import '../../tracking/presentation/insights_section.dart';
import '../../tracking/presentation/log_fields.dart';
import '../../tracking/presentation/log_tiles.dart';
import '../application/health_connect_controller.dart';
import '../domain/phone_record.dart';
import 'phone_words.dart';

// ─────────────────────────────────────────────────────────────────────────────
// What the phone knows, on other screens
//
// Each of these takes no room while there is nothing to show, so a screen can
// place it without asking. Steps are a number: no goal, no ring, no praise.
// ─────────────────────────────────────────────────────────────────────────────

/// The steps of [day], or of today.
class StepsCard extends ConsumerWidget {
  const StepsCard({super.key, this.day, this.gap = 0});

  final DateTime? day;

  /// Room over it, only while it shows.
  final double gap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final date = calendarDay(day ?? today);
    final steps = ref.watch(
      healthConnectProvider.select((s) => s.valueOrNull?.steps[dayKey(date)]),
    );
    if (steps == null) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.only(top: gap),
      child: AppCard(
        key: const ValueKey('steps-card'),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
        child: _PhoneRow(
          symbol: PhoneType.steps.symbol,
          title: steps.count == 1
              ? '1 step'
              : '${countOfSteps(steps.count)} steps',
          source: steps.source,
          when: date == today ? 'Today, from' : 'From',
          last: true,
        ),
      ),
    );
  }
}

/// How long somebody slept on [day] by their phone or watch. Nothing when the
/// hours were typed, or changed since.
class SleepFromPhoneRow extends ConsumerWidget {
  const SleepFromPhoneRow({super.key, required this.day, this.last = true});

  final DateTime day;
  final bool last;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final read = ref.watch(phoneDayProvider(calendarDay(day))).read;
    final sleep = read['sleepHours'];
    if (sleep == null) return const SizedBox.shrink();
    return _PhoneRow(
      symbol: PhoneType.sleep.symbol,
      title:
          'Slept ${hoursAndMinutes((sleep.value! as num).toDouble())}',
      source: sleep.source,
      last: last,
    );
  }
}

class _PhoneRow extends StatelessWidget {
  const _PhoneRow({
    required this.symbol,
    required this.title,
    required this.source,
    required this.last,
    this.when = 'From',
  });

  final String symbol;
  final String title;
  final String source;
  final String when;
  final bool last;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: ListRow(
      leading: AppSymbol(symbol, size: 44),
      title: title,
      subtitle: '$when $source',
      showDivider: !last,
    ),
  );
}

/// Whether [phoneDayProvider] has anything for the log to show, with private
/// answers left out while they are hidden.
bool hasPhoneDay(WidgetRef ref, DateTime day) =>
    _rowsOf(ref, calendarDay(day), null).isNotEmpty;

/// In the log: what of this day was read, and from which app.
class PhoneDayCard extends ConsumerWidget {
  const PhoneDayCard({super.key, required this.day, required this.log});

  final DateTime day;
  final DailyLog log;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rows = _rowsOf(ref, calendarDay(day), log);
    if (rows.isEmpty) return const SizedBox.shrink();
    return LogCard(
      key: const ValueKey('log-phone'),
      title: 'From your phone',
      note: 'Change or clear a value and it stays the way you left it.',
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Column(
        children: [
          for (final (i, row) in rows.indexed)
            _PhoneRow(
              symbol: row.symbol,
              title: row.title,
              source: row.source,
              last: i == rows.length - 1,
            ),
        ],
      ),
    );
  }
}

typedef _Row = ({String symbol, String title, String source});

/// Without a [log] only whether there are rows matters.
List<_Row> _rowsOf(WidgetRef ref, DateTime day, DailyLog? log) {
  final phone = ref.watch(phoneDayProvider(day));
  if (phone.isEmpty) return const [];
  final units = ref.watch(appSettingsSyncProvider.select((s) => s.units));
  final hidePrivate = ref.watch(logPrivacyProvider);
  bool shown(String field) =>
      !hidePrivate || !privateLogGroups.contains(logGroupOf(field)?.id);

  /// "Temperature 36.4 °C", in the words and units of the log.
  String words(String field) =>
      logFieldSummary(
        LoggingCatalog.field(field)!,
        log ?? DailyLog(date: day),
        units: units,
      ) ??
      logFieldLabel(LoggingCatalog.field(field)!);

  final rows = <_Row>[
    if (phone.period case final source?)
      (symbol: 'period', title: 'Period', source: source),
    for (final MapEntry(key: field, value: mark) in phone.read.entries)
      if (shown(field == 'exercise' ? 'exerciseMinutes' : field))
        (
          symbol: _symbolOf[field]!.symbol,
          title: switch (field) {
            'sleepHours' =>
              'Slept ${hoursAndMinutes((mark.value! as num).toDouble())}',
            'exercise' => [
              ...((mark.value! as Map)['exerciseType'] as List).cast<String>(),
              '${(mark.value! as Map)['exerciseMinutes']} min',
            ].join(', '),
            'flow' => 'Flow: ${words(field).toLowerCase()}',
            'cervicalMucus' => 'Cervical mucus: ${words(field).toLowerCase()}',
            _ => words(field),
          },
          source: mark.source,
        ),
    if (phone.steps case final steps?)
      (
        symbol: PhoneType.steps.symbol,
        title: '${countOfSteps(steps.count)} steps',
        source: steps.source,
      ),
    if (phone.bodyTemperature case final body?)
      (
        symbol: PhoneType.bodyTemperature.symbol,
        title:
            'Body temperature '
            '${units.temperature.show((body.value as num).toDouble())}',
        source: body.source,
      ),
    if (phone.sexualActivity case final sex? when shown('intimacy'))
      (
        symbol: PhoneType.sexualActivity.symbol,
        title: sex.value == ''
            ? 'Sexual activity'
            : 'Sexual activity, ${'${sex.value}'.toLowerCase()}',
        source: sex.source,
      ),
  ];
  return rows;
}

const _symbolOf = {
  'flow': PhoneType.menstruation,
  'temperatureCelsius': PhoneType.basalTemperature,
  'cervicalMucus': PhoneType.cervicalMucus,
  'ovulationTest': PhoneType.ovulationTest,
  'sleepHours': PhoneType.sleep,
  'waterMl': PhoneType.hydration,
  'weightKg': PhoneType.weight,
  'exercise': PhoneType.exercise,
};

/// The steps of the last weeks as plain averages of whole days. Null while
/// fewer than three days are known, because that is not an average yet.
({int week, int? before, String source})? stepAverages(
  Map<String, PhoneSteps> steps,
  DateTime today,
) {
  int? average(int from, int to) {
    final counts = [
      for (var ago = from; ago <= to; ago++)
        ?steps[dayKey(addCalendarDays(today, -ago))]?.count,
    ];
    if (counts.length < 3) return null;
    final mean = counts.reduce((a, b) => a + b) / counts.length;
    // "About 7,300" is as exact as an average of a week is.
    return mean < 1000 ? mean.round() : (mean / 100).round() * 100;
  }

  final week = average(1, 7);
  if (week == null) return null;
  return (
    week: week,
    before: average(8, 14),
    source: {
      for (var ago = 1; ago <= 14; ago++)
        ?steps[dayKey(addCalendarDays(today, -ago))]?.source,
    }.first,
  );
}

final stepAveragesProvider =
    Provider<({int week, int? before, String source})?>(
      (ref) => stepAverages(
        ref.watch(
              healthConnectProvider.select((s) => s.valueOrNull?.steps),
            ) ??
            const {},
        ref.watch(todayProvider),
      ),
    );

/// Steps on Insights.
class StepsSection extends ConsumerWidget {
  const StepsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final steps = ref.watch(stepAveragesProvider);
    if (steps == null) return const SizedBox.shrink();
    return InsightSection(
      title: 'Steps',
      answer: 'About ${countOfSteps(steps.week)} steps a day',
      note:
          'Averages of whole days with steps, from ${steps.source}. '
          'Today is not counted yet.',
      children: [
        StatGrid(
          children: [
            StatTile(label: 'Last 7 days', value: countOfSteps(steps.week)),
            StatTile(
              label: '7 days before',
              value: steps.before == null
                  ? 'Not enough yet'
                  : countOfSteps(steps.before!),
            ),
          ],
        ),
      ],
    );
  }
}
