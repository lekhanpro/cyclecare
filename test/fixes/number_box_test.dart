// Found while trying out the web version: "99" typed quickly for hours of sleep
// became "9" without a word. The 9 came back from the store while the second
// digit was already there.

import 'package:cyclecare/core/theme/app_theme.dart';
import 'package:cyclecare/core/utils/units.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/logging_catalog.dart';
import 'package:cyclecare/features/tracking/presentation/log_fields.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('a number out of range stays as typed, with a message', (
    tester,
  ) async {
    final field = LoggingCatalog.fields.firstWhere((f) => f.id == 'sleepHours');
    var log = DailyLog(date: DateTime(2026, 12, 1), sleepHours: 7.5);
    late StateSetter rebuild;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(const Color(0xFF793F58)),
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              return LogNumberField(
                field: field,
                log: log,
                units: const Units(),
                onEdit: (_) {},
              );
            },
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), '9');
    await tester.enterText(find.byType(TextField), '99');
    rebuild(() => log = DailyLog(date: log.date, sleepHours: 9));
    await tester.pump();
    expect(find.text('99'), findsOneWidget);
    expect(find.textContaining('24'), findsOneWidget);
  });
}
