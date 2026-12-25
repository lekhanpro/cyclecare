import '../../tracking/domain/cycle_models.dart';

/// True when any optional bleeding detail is recorded.
bool hasBleedingDetail(DailyLog log) =>
    log.padCount != null ||
    log.tamponCount != null ||
    log.cupEmpties != null ||
    log.cupMl != null ||
    log.changeRate != null ||
    log.largeClots != null ||
    log.leaks != null ||
    log.nightChanges != null ||
    log.bleedingMissed != null;

/// Counts of the signs health services use to recognise heavy periods (NHS
/// "Heavy periods"). Counts only: no score, because published cut-offs for
/// pictorial scores disagree widely.
class HeavyBleedingSummary {
  HeavyBleedingSummary(Iterable<DailyLog> logs) {
    for (final log in logs) {
      final flow = log.flow;
      final bleeding = flow != null && flow != FlowIntensity.none;
      if (!bleeding && !hasBleedingDetail(log)) continue;
      bleedingDays++;
      if (hasBleedingDetail(log)) detailDays++;
      final rate = log.changeRate;
      final often = rate != null && rate != 'Every 3 hours or longer';
      final signs = [
        often,
        log.largeClots == true,
        log.leaks == true,
        (log.nightChanges ?? 0) > 0,
        log.bleedingMissed == true,
      ];
      if (signs.contains(true)) signDays++;
      if (often) frequentChanges++;
      if (log.largeClots == true) clots++;
      if (log.leaks == true) leaks++;
      if ((log.nightChanges ?? 0) > 0) nights++;
      if (log.bleedingMissed == true) missed++;
      pads += log.padCount ?? 0;
      tampons += log.tamponCount ?? 0;
      cupEmpties += log.cupEmpties ?? 0;
      cupMl += log.cupMl ?? 0;
    }
  }

  int bleedingDays = 0;
  int detailDays = 0;
  int signDays = 0;
  int frequentChanges = 0;
  int clots = 0;
  int leaks = 0;
  int nights = 0;
  int missed = 0;
  int pads = 0;
  int tampons = 0;
  int cupEmpties = 0;
  int cupMl = 0;

  /// Null when no detail was recorded, so silence is never read as "none".
  String? get sentence {
    if (detailDays == 0) return null;
    final parts = [
      if (frequentChanges > 0)
        'changed at least every 1 to 2 hours ($frequentChanges)',
      if (clots > 0) 'clot larger than 2.5 cm ($clots)',
      if (leaks > 0) 'bled through to clothes or bedding ($leaks)',
      if (nights > 0) 'changed overnight ($nights)',
      if (missed > 0) 'missed something planned ($missed)',
    ];
    final head =
        'Heavy-bleeding signs on $signDays of $detailDays '
        '${detailDays == 1 ? 'day' : 'days'} with bleeding detail';
    return parts.isEmpty ? '$head.' : '$head: ${parts.join(', ')}.';
  }

  /// Null when no products were counted.
  String? get products {
    final parts = [
      if (pads > 0) '$pads ${pads == 1 ? 'pad' : 'pads'}',
      if (tampons > 0) '$tampons ${tampons == 1 ? 'tampon' : 'tampons'}',
      if (cupEmpties > 0) '$cupEmpties cup or disc empties',
      if (cupMl > 0) '$cupMl ml measured',
    ];
    return parts.isEmpty ? null : 'Products counted: ${parts.join(', ')}.';
  }
}
