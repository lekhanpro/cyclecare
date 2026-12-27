import 'package:intl/intl.dart';

import '../domain/phone_record.dart';

/// The name, the picture and one line about each kind.
extension PhoneTypeWords on PhoneType {
  String get title => switch (this) {
    PhoneType.menstruation => 'Periods and flow',
    PhoneType.basalTemperature => 'Basal temperature',
    PhoneType.cervicalMucus => 'Cervical mucus',
    PhoneType.ovulationTest => 'Ovulation tests',
    PhoneType.sexualActivity => 'Sexual activity',
    PhoneType.sleep => 'Sleep',
    PhoneType.steps => 'Steps',
    PhoneType.exercise => 'Exercise',
    PhoneType.hydration => 'Water',
    PhoneType.weight => 'Weight',
    PhoneType.bodyTemperature => 'Body temperature',
  };

  String? get about => switch (this) {
    PhoneType.menstruation => 'Next to a period of yours, yours stands',
    PhoneType.basalTemperature => 'The first reading of the day',
    PhoneType.sexualActivity => 'Shown on its day, never in a report',
    PhoneType.sleep => 'Time asleep, on the day you wake up',
    PhoneType.steps => 'Just the number, no goal',
    PhoneType.bodyTemperature => 'Never used as basal temperature',
    _ => null,
  };

  String get symbol => switch (this) {
    PhoneType.menstruation => 'period',
    PhoneType.basalTemperature => 'temperature',
    PhoneType.cervicalMucus => 'discharge_egg_white',
    PhoneType.ovulationTest => 'ovulation_test_positive',
    PhoneType.sexualActivity => 'sexual_health',
    PhoneType.sleep => 'sleep',
    PhoneType.steps => 'walking',
    PhoneType.exercise => 'running',
    PhoneType.hydration => 'water',
    PhoneType.weight => 'weight',
    PhoneType.bodyTemperature => 'fever',
  };
}

extension PhoneWriteWords on PhoneWrite {
  PhoneType get _type => switch (this) {
    PhoneWrite.menstruation => PhoneType.menstruation,
    PhoneWrite.basalTemperature => PhoneType.basalTemperature,
    PhoneWrite.hydration => PhoneType.hydration,
  };

  String get title => _type.title;
  String get symbol => _type.symbol;
}

/// "7 h 30 min".
String hoursAndMinutes(double hours) {
  final minutes = (hours * 60).round();
  return [
    if (minutes >= 60) '${minutes ~/ 60} h',
    if (minutes % 60 > 0 || minutes == 0) '${minutes % 60} min',
  ].join(' ');
}

String countOfSteps(int count) => NumberFormat.decimalPattern().format(count);
