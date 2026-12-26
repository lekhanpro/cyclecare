import 'dart:math' as math;
import 'dart:typed_data';

import '../../../core/utils/calendar_day.dart';

/// How long a period lasts, as a probability of still bleeding on each day.
///
/// The person's own periods, with two "virtual" ones at their usual length
/// until there are enough. The 1.5-day population spread is from Bull et al.
/// 2019 (bleeding 4.0 ± 1.5 days); the weight of two is a choice.
class PeriodLengths {
  PeriodLengths(List<int> recorded, {required int usual}) {
    final n = recorded.length;
    final sum = recorded.fold<double>(0, (a, b) => a + b);
    final mean = (2 * usual + sum) / (2 + n);
    final squares = recorded.fold<double>(
      0,
      (a, b) => a + (b - mean) * (b - mean),
    );
    final sd =
        math.sqrt((3 * 1.5 * 1.5 + squares) / (3 + n)) *
        math.sqrt(1 + 1 / (n + 2));
    final chance = Float64List(maxDays + 1);
    var total = 0.0;
    for (var day = 1; day <= maxDays; day++) {
      final z = (day - mean) / sd;
      chance[day] = math.exp(-0.5 * z * z);
      total += chance[day];
    }
    var left = 1.0;
    for (var day = 0; day <= maxDays; day++) {
      left -= chance[day] / total;
      _longerThan[day] = math.max(left, 0);
    }
  }

  static const int maxDays = 14;
  final _longerThan = Float64List(maxDays + 1);

  /// Chance that a period lasts more than [days] days, so that the day at
  /// index [days] from its start still has bleeding.
  double longerThan(int days) =>
      days < 0 ? 1 : (days > maxDays ? 0 : _longerThan[days]);
}

/// What every coming day probably holds, for the cycle in progress and the
/// next two. All estimates, and all from one calculation.
class DayProbabilities {
  const DayProbabilities({
    required this.cycleStart,
    required Float64List starts,
    required Float64List bleeding,
    required Float64List ovulation,
    required Float64List fertile,
  }) : _starts = starts,
       _bleeding = bleeding,
       _ovulation = ovulation,
       _fertile = fertile;

  /// Day one of the cycle in progress.
  final DateTime cycleStart;

  // By days since [cycleStart].
  final Float64List _starts;
  final Float64List _bleeding;
  final Float64List _ovulation;
  final Float64List _fertile;

  double _on(Float64List values, DateTime day) {
    final i = calendarDaysBetween(cycleStart, day);
    return i < 0 || i >= values.length ? 0 : values[i].clamp(0.0, 1.0);
  }

  /// Chance that a period starts on [day].
  double startsOn(DateTime day) => _on(_starts, day);

  /// Chance that a period starts on one of the [days] days from [from].
  double startsWithin(DateTime from, int days) {
    var sum = 0.0;
    for (var i = 0; i < days; i++) {
      sum += startsOn(addCalendarDays(from, i));
    }
    return math.min(sum, 1);
  }

  /// Chance of period bleeding on [day].
  double periodOn(DateTime day) => _on(_bleeding, day);

  /// Chance that [day] is the day of ovulation.
  double ovulationOn(DateTime day) => _on(_ovulation, day);

  /// Chance that [day] is inside the fertile window: the five days before
  /// ovulation and the day itself (Wilcox et al. 1995). Never a chance of
  /// pregnancy.
  double fertileOn(DateTime day) => _on(_fertile, day);

  /// A percentage fit to show: steps of 5 below 20 and of 10 above, never 0 or
  /// 100. Null when it is too small to be worth a number.
  static int? percent(double chance) {
    if (chance < 0.05) return null;
    final value = chance < 0.2
        ? (chance * 20).round() * 5
        : (chance * 10).round() * 10;
    return value.clamp(5, 95);
  }
}
