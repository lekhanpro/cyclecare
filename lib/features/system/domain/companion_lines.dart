import '../../../core/utils/calendar_day.dart';

/// The companion's line on the home screen, one for each day.
///
/// About the companion and never about the person: a home screen is seen by
/// others, and the app is not running to notice that something has changed. For
/// the same reason there is nothing here to answer and no wish to be visited.
String companionLine(String name, DateTime day, {bool loss = false}) {
  if (loss) return '$name is here with you.';
  final lines = [
    '$name saved you a good spot.',
    '$name found a warm patch of sun.',
    '$name is listening to the grass.',
    '$name is watching a very small beetle.',
    '$name moved a pebble. Better.',
    '$name is counting clouds.',
    '$name smelled rain, or maybe soup.',
    '$name made friends with a snail.',
    '$name is practising sitting still.',
    '$name is thinking about nothing much.',
    '$name is humming something.',
  ];
  return lines[calendarDaysBetween(DateTime(2026), day).abs() % lines.length];
}
