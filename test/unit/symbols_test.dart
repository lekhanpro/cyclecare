import 'package:cyclecare/core/theme/app_symbols.g.dart';
import 'package:cyclecare/features/tracking/domain/log_symbols.g.dart';
import 'package:cyclecare/features/tracking/domain/logging_catalog.dart';
import 'package:cyclecare/widgets/app_symbol.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every option of the log has a picture of its own', () {
    for (final group in LoggingCatalog.groups) {
      for (final field in group.fields) {
        for (final option in field.options) {
          final key = '${field.id}|${option.label}';
          expect(logSymbols[key], isNotNull, reason: key);
          expect(appSymbols, contains(logSymbols[key]), reason: key);
        }
      }
    }
  });

  test('no two moods or symptoms share a picture', () {
    for (final field in ['mood', 'symptomsBody', 'symptomsDigestion']) {
      final names = [
        for (final MapEntry(:key, :value) in logSymbols.entries)
          if (key.startsWith('$field|')) value,
      ];
      expect(names.toSet(), hasLength(names.length), reason: field);
    }
  });

  testWidgets('every symbol draws, in both appearances', (tester) async {
    for (final brightness in Brightness.values) {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(brightness: brightness),
          home: SingleChildScrollView(
            child: Wrap(
              children: [for (final name in appSymbols.keys) AppSymbol(name)],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });
}
