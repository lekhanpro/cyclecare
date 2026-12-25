import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/calendar_day.dart';
import '../../pregnancy/data/json_record_store.dart';

/// Choices made in trying-to-conceive mode.
class ConceiveChoices {
  const ConceiveChoices({
    this.tryingSince,
    this.dismissedTest,
    this.quietUntil,
  });

  final DateTime? tryingSince;

  /// Positive test day whose "set up pregnancy" card was put away.
  final DateTime? dismissedTest;

  /// Fertility details stay hidden up to and including this day.
  final DateTime? quietUntil;

  bool isQuietOn(DateTime day) =>
      quietUntil != null && !calendarDay(day).isAfter(quietUntil!);

  Map<String, Object?> toJson() => {
    if (tryingSince != null) 'tryingSince': tryingSince!.toIso8601String(),
    if (dismissedTest != null)
      'dismissedTest': dismissedTest!.toIso8601String(),
    if (quietUntil != null) 'quietUntil': quietUntil!.toIso8601String(),
  };
}

final conceiveChoicesProvider =
    AsyncNotifierProvider<ConceiveChoicesNotifier, ConceiveChoices>(
      ConceiveChoicesNotifier.new,
    );

class ConceiveChoicesNotifier extends AsyncNotifier<ConceiveChoices> {
  static const storageKey = 'cc.conceive.v1';
  static const _store = JsonRecordStore(storageKey);

  @override
  Future<ConceiveChoices> build() async {
    final data = (await _store.read()).data;
    return ConceiveChoices(
      tryingSince: readDate(data['tryingSince']),
      dismissedTest: readDate(data['dismissedTest']),
      quietUntil: readDate(data['quietUntil']),
    );
  }

  Future<void> _save(ConceiveChoices next) async {
    await _store.write(next.toJson());
    state = AsyncData(next);
  }

  Future<void> setTryingSince(DateTime? day) async {
    final now = await future;
    await _save(
      ConceiveChoices(
        tryingSince: day == null ? null : calendarDay(day),
        dismissedTest: now.dismissedTest,
        quietUntil: now.quietUntil,
      ),
    );
  }

  Future<void> dismissTest(DateTime day) async {
    final now = await future;
    await _save(
      ConceiveChoices(
        tryingSince: now.tryingSince,
        dismissedTest: calendarDay(day),
        quietUntil: now.quietUntil,
      ),
    );
  }

  /// Hides fertility details until [day]; null shows them again.
  Future<void> setQuietUntil(DateTime? day) async {
    final now = await future;
    await _save(
      ConceiveChoices(
        tryingSince: now.tryingSince,
        dismissedTest: now.dismissedTest,
        quietUntil: day == null ? null : calendarDay(day),
      ),
    );
  }
}
