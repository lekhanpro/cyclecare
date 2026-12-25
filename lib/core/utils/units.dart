import 'package:intl/intl.dart';

// ─────────────────────────────────────────────────────────────────────────────
// Units
//
// Records are always stored in Celsius, kilograms and millilitres. A unit is
// only how a value is shown and typed, so switching never rewrites or rounds
// a record. Convert at the edge: `show` for the screen, `read` for a field.
// ─────────────────────────────────────────────────────────────────────────────

enum TemperatureUnit {
  celsius('Celsius', '°C'),
  fahrenheit('Fahrenheit', '°F');

  const TemperatureUnit(this.label, this.symbol);
  final String label;
  final String symbol;

  double fromCelsius(double value) =>
      this == celsius ? value : value * 9 / 5 + 32;
  double toCelsius(double value) =>
      this == celsius ? value : (value - 32) * 5 / 9;

  /// A change between two readings. The 32 degree offset must not be added.
  double changeFromCelsius(double value) =>
      this == celsius ? value : value * 9 / 5;

  /// 36.55 °C or 97.79 °F. Two decimals in both, as basal charts need them.
  String show(double celsiusValue) =>
      '${_fixed(fromCelsius(celsiusValue), 2)} $symbol';
}

enum WeightUnit {
  kilograms('Kilograms', 'kg'),
  pounds('Pounds', 'lb');

  const WeightUnit(this.label, this.symbol);
  final String label;
  final String symbol;

  static const double _kgPerPound = 0.45359237;

  double fromKilograms(double value) =>
      this == kilograms ? value : value / _kgPerPound;
  double toKilograms(double value) =>
      this == kilograms ? value : value * _kgPerPound;

  String show(double kilogramsValue) =>
      '${_fixed(fromKilograms(kilogramsValue), 1)} $symbol';
}

enum VolumeUnit {
  millilitres('Millilitres', 'ml'),

  /// US fluid ounces.
  ounces('Fluid ounces', 'oz');

  const VolumeUnit(this.label, this.symbol);
  final String label;
  final String symbol;

  static const double _mlPerOunce = 29.5735295625;

  double fromMillilitres(num value) =>
      this == millilitres ? value.toDouble() : value / _mlPerOunce;

  /// Whole millilitres, which is how water is stored.
  int toMillilitres(num value) =>
      this == millilitres ? value.round() : (value * _mlPerOunce).round();

  String show(num millilitresValue) {
    final amount = fromMillilitres(millilitresValue).round();
    return '${NumberFormat.decimalPattern('en').format(amount)} $symbol';
  }

  /// Round amounts to offer in this unit, in millilitres: 150, 250 and 500 ml,
  /// or 5, 8 and 16 oz.
  List<int> get quickAdds => this == millilitres
      ? const [150, 250, 500]
      : [for (final oz in const [5, 8, 16]) toMillilitres(oz)];

  /// Daily goals to offer, in millilitres.
  List<int> get goals => this == millilitres
      ? const [1500, 2000, 2500, 3000]
      : [for (final oz in const [48, 64, 80, 100]) toMillilitres(oz)];
}

/// The person's units, from `appSettingsSyncProvider.select((s) => s.units)`.
class Units {
  const Units({
    this.temperature = TemperatureUnit.celsius,
    this.weight = WeightUnit.kilograms,
    this.volume = VolumeUnit.millilitres,
  });

  final TemperatureUnit temperature;
  final WeightUnit weight;
  final VolumeUnit volume;

  @override
  bool operator ==(Object other) =>
      other is Units &&
      other.temperature == temperature &&
      other.weight == weight &&
      other.volume == volume;

  @override
  int get hashCode => Object.hash(temperature, weight, volume);
}

/// Reads a typed number, accepting a decimal comma. Null when it is not one.
double? readNumber(String input) {
  final value = double.tryParse(input.trim().replaceAll(',', '.'));
  return value == null || !value.isFinite ? null : value;
}

/// Fixed decimals without a trailing "-0.0".
String _fixed(double value, int digits) {
  final text = value.toStringAsFixed(digits);
  return double.parse(text) == 0 ? 0.toStringAsFixed(digits) : text;
}
