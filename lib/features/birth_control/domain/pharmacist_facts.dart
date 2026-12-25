import '../../../core/utils/calendar_day.dart';
import '../application/birth_control_controller.dart';
import 'birth_control_method.dart';
import 'method_schedule.dart';

/// The facts a pharmacist asks for after a missed pill or a late change.
///
/// Facts only, from what was recorded. CycleCare does not turn them into an
/// instruction: that depends on the product and needs a clinician.
List<(String, String)> pharmacistFacts({
  required BirthControlMethod method,
  required PillPackSettings pack,
  required Map<String, bool> checkIns,
  required DateTime today,
  required String Function(DateTime) formatDate,
  MethodSchedule? schedule,
}) {
  final facts = <(String, String)>[('Method', method.label)];
  if (method.isDailyPill) {
    final position = pack.dayOfPack(today);
    facts.add(('Pack', '${pack.layout.label} days'));
    if (position == null) {
      facts.add(('Pack position', 'Not set'));
    } else {
      facts.add((
        'Today',
        'Day $position of ${pack.layout.totalDays}, week '
            '${pack.weekOfPack(today)} of the pack'
            '${pack.isBreakDay(position) ? ', break or placebo day' : ''}',
      ));
    }
    DateTime? lastTaken;
    var missed = 0;
    var unrecorded = 0;
    for (var i = 0; i < 60 && lastTaken == null; i++) {
      final day = addCalendarDays(today, -i);
      if (checkIns[bcDateKey(day)] == true) lastTaken = day;
    }
    for (var i = 1; i <= 7; i++) {
      final day = addCalendarDays(today, -i);
      final place = pack.dayOfPack(day);
      if (place != null && pack.isBreakDay(place)) continue;
      switch (checkIns[bcDateKey(day)]) {
        case false:
          missed++;
        case null:
          unrecorded++;
        case true:
      }
    }
    if (lastTaken == null) {
      facts.add(('Last pill recorded', 'None in the last 60 days'));
    } else {
      final days = calendarDaysBetween(lastTaken, today);
      facts.add((
        'Last pill recorded',
        '${formatDate(lastTaken)} (${switch (days) {
          0 => 'today',
          1 => 'yesterday',
          _ => '$days days ago',
        }})',
      ));
    }
    facts.add((
      'Last 7 days',
      '$missed marked missed, $unrecorded not recorded',
    ));
  } else if (schedule != null) {
    final next = schedule.next;
    final late = calendarDaysBetween(next.date, today);
    facts.add((
      schedule.hasBreakChoice ? 'Started' : 'Last done',
      formatDate(schedule.start),
    ));
    facts.add((
      'Due',
      '${formatDate(next.date)}${late > 0 ? ' ($late ${late == 1 ? 'day' : 'days'} ago)' : ''}',
    ));
  }
  return facts;
}

/// Official guidance to read with the leaflet in hand.
List<(String, String)> missedDoseLinks(BirthControlMethod method) =>
    switch (method) {
      BirthControlMethod.pill => const [
        (
          'Missed combined pill (NHS)',
          'https://www.nhs.uk/conditions/contraception/miss-combined-pill/',
        ),
        (
          'Combined pill, patch and ring (CDC)',
          'https://cdc.gov/contraception/hcp/usspr/combined-hormonal-contraceptives.html',
        ),
      ],
      BirthControlMethod.progestinPill => const [
        (
          'Progestin-only pills (CDC)',
          'https://cdc.gov/contraception/hcp/usspr/progestin-only-pills.html',
        ),
      ],
      BirthControlMethod.patch || BirthControlMethod.ring => const [
        (
          'Combined pill, patch and ring (CDC)',
          'https://cdc.gov/contraception/hcp/usspr/combined-hormonal-contraceptives.html',
        ),
      ],
      BirthControlMethod.injection => const [
        (
          'Contraceptive injection (CDC)',
          'https://cdc.gov/contraception/hcp/usspr/injectables.html',
        ),
        (
          'Contraceptive injection (NHS)',
          'https://www.nhs.uk/conditions/contraception/contraceptive-injection/',
        ),
      ],
      _ => const [
        ('Contraception (NHS)', 'https://www.nhs.uk/contraception/'),
      ],
    };

const (String, String) emergencyContraceptionLink = (
  'Emergency contraception (NHS)',
  'https://www.nhs.uk/contraception/emergency-contraception/',
);
