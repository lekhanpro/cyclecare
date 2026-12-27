import 'package:cyclecare/core/providers/app_settings_provider.dart';
import 'package:cyclecare/core/utils/units.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('temperature shows two decimals in both units', () {
    expect(TemperatureUnit.celsius.show(36.55), '36.55 °C');
    expect(TemperatureUnit.fahrenheit.show(36.55), '97.79 °F');
    // A 0.3 °C rise is 0.54 °F, not 32.54.
    expect(TemperatureUnit.fahrenheit.changeFromCelsius(0.3), closeTo(0.54, 1e-9));
  });

  test('weight and volume', () {
    expect(WeightUnit.pounds.show(62.5), '137.8 lb');
    expect(WeightUnit.kilograms.show(62.5), '62.5 kg');
    expect(VolumeUnit.millilitres.show(2000), '2,000 ml');
    expect(VolumeUnit.ounces.show(VolumeUnit.ounces.toMillilitres(64)), '64 oz');
  });

  test('a typed value survives a round trip', () {
    for (var f = 95.0; f <= 104; f += 0.01) {
      final stored = TemperatureUnit.fahrenheit.toCelsius(f);
      expect(
        TemperatureUnit.fahrenheit.fromCelsius(stored).toStringAsFixed(2),
        f.toStringAsFixed(2),
      );
    }
    for (var lb = 80.0; lb <= 400; lb += 0.1) {
      final stored = WeightUnit.pounds.toKilograms(lb);
      expect(
        WeightUnit.pounds.fromKilograms(stored).toStringAsFixed(1),
        lb.toStringAsFixed(1),
      );
    }
    for (var oz = 1; oz <= 200; oz++) {
      final stored = VolumeUnit.ounces.toMillilitres(oz);
      expect(VolumeUnit.ounces.fromMillilitres(stored).round(), oz);
    }
  });

  test('typed numbers accept a comma and reject words', () {
    expect(readNumber(' 36,6 '), 36.6);
    expect(readNumber('97.9'), 97.9);
    expect(readNumber('warm'), isNull);
    expect(readNumber('Infinity'), isNull);
  });

  test('units are remembered separately and default to metric', () async {
    SharedPreferences.setMockInitialValues({'cc.unit.volume': 'furlongs'});
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await container.read(appSettingsProvider.future);
    expect(container.read(appSettingsSyncProvider).units, const Units());

    final notifier = container.read(appSettingsProvider.notifier);
    await notifier.setTemperatureUnit(TemperatureUnit.fahrenheit);
    await notifier.setWeightUnit(WeightUnit.pounds);
    await notifier.setVolumeUnit(VolumeUnit.ounces);

    final reopened = ProviderContainer();
    addTearDown(reopened.dispose);
    await reopened.read(appSettingsProvider.future);
    expect(
      reopened.read(appSettingsSyncProvider).units,
      const Units(
        temperature: TemperatureUnit.fahrenheit,
        weight: WeightUnit.pounds,
        volume: VolumeUnit.ounces,
      ),
    );
  });
}
