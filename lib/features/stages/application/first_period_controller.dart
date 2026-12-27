import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/calendar_day.dart';
import '../../pregnancy/data/json_record_store.dart';
import '../domain/first_period.dart';

/// First period mode, stored beside the tracking goal rather than in it, so
/// older versions of the app and every existing goal keep working.
class FirstPeriodMode {
  const FirstPeriodMode({this.on = false, this.firstPeriod, this.since});

  final bool on;

  /// The day of the first period, when there has been one and it was given.
  final DateTime? firstPeriod;

  /// When the mode was turned on.
  final DateTime? since;

  /// Whether a first period has happened, from the date or from records.
  FirstPeriodStage stageWith({required int recordedPeriods}) =>
      firstPeriod != null || recordedPeriods > 0
      ? FirstPeriodStage.firstYears
      : FirstPeriodStage.notYet;

  /// Two years after the first period the mode has done its job. It stays on
  /// until the person turns it off; this is only offered as a suggestion.
  bool pastFirstYears(DateTime today) =>
      firstPeriod != null &&
      !calendarDay(today).isBefore(
        DateTime(
          firstPeriod!.year,
          firstPeriod!.month + FirstPeriodGuide.firstYearsMonths,
          firstPeriod!.day,
        ),
      );

  Map<String, Object?> toJson() => {
    'on': on,
    if (firstPeriod != null) 'firstPeriod': firstPeriod!.toIso8601String(),
    if (since != null) 'since': since!.toIso8601String(),
  };

  factory FirstPeriodMode.fromJson(Map<String, Object?> json) =>
      FirstPeriodMode(
        on: json['on'] == true,
        firstPeriod: readDate(json['firstPeriod']),
        since: readDate(json['since']),
      );
}

/// The public way to offer first period mode as a goal. Settings and
/// onboarding call [FirstPeriodModeNotifier.turnOn] and
/// [FirstPeriodModeNotifier.turnOff]; everything else reads
/// [firstPeriodModeOnProvider].
final firstPeriodModeProvider =
    AsyncNotifierProvider<FirstPeriodModeNotifier, FirstPeriodMode>(
      FirstPeriodModeNotifier.new,
    );

class FirstPeriodModeNotifier extends AsyncNotifier<FirstPeriodMode> {
  static const storageKey = 'cc.stages.first_period.v1';
  static const _store = JsonRecordStore(storageKey);

  @override
  Future<FirstPeriodMode> build() async =>
      FirstPeriodMode.fromJson((await _store.read()).data);

  /// Turns the mode on. [firstPeriod] is the day of the first period, if
  /// there has been one and the person wants to give it.
  Future<void> turnOn({DateTime? firstPeriod, DateTime? today}) async {
    final now = await future;
    await _save(
      FirstPeriodMode(
        on: true,
        firstPeriod: firstPeriod == null
            ? now.firstPeriod
            : calendarDay(firstPeriod),
        since: calendarDay(today ?? DateTime.now()),
      ),
    );
  }

  /// Turns it off. The first period date is kept, as a record.
  Future<void> turnOff() async {
    final now = await future;
    await _save(FirstPeriodMode(firstPeriod: now.firstPeriod));
  }

  Future<void> setFirstPeriod(DateTime? day) async {
    final now = await future;
    await _save(
      FirstPeriodMode(
        on: now.on,
        firstPeriod: day == null ? null : calendarDay(day),
        since: now.since,
      ),
    );
  }

  Future<void> _save(FirstPeriodMode next) async {
    await _store.write(next.toJson());
    state = AsyncData(next);
  }
}

/// True while first period mode is on. False while it loads, so nothing is
/// hidden by mistake from someone who never turned it on; the estimate policy
/// reads the stored mode itself once it has loaded.
final firstPeriodModeOnProvider = Provider<bool>(
  (ref) => ref.watch(firstPeriodModeProvider).valueOrNull?.on ?? false,
);
