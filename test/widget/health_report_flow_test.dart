import 'dart:convert';
import 'dart:typed_data';

import 'package:cyclecare/features/tracking/domain/cycle_report.dart';
import 'package:cyclecare/features/tracking/presentation/cycle_report_preview.dart';
import 'package:cyclecare/features/tracking/presentation/health_report_screen.dart';
import 'package:cyclecare/widgets/app_toggle.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shots/shot_harness.dart';

void main() {
  testWidgets('optional sections start off and the preview is what is shared', (
    tester,
  ) async {
    final seed = ShotSeed.typical();
    final logs = jsonDecode(seed['cyclecare.daily_logs.v1'] as String) as List;
    (logs.first as Map<String, dynamic>).addAll(<String, dynamic>{
      'medicineTaken': true,
      'medicineName': 'Private medicine',
      'pregnancyTest': 'Positive',
      'testNote': 'Private observation',
      'notes': 'Private note',
    });
    seed['cyclecare.daily_logs.v1'] = jsonEncode(logs);
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final shared = <(String, Uint8List)>[];
    await pumpShotScreen(
      tester,
      const HealthReportScreen(),
      prefs: seed,
      height: 2600,
      overrides: [
        reportSharerProvider.overrideWithValue(
          (bytes, name, mime) async => shared.add((mime, bytes)),
        ),
      ],
    );
    final toggles = tester.widgetList<AppToggle>(find.byType(AppToggle));
    expect(toggles, hasLength(8));
    expect(toggles.any((toggle) => toggle.value), isFalse);

    CycleReport report() => tester
        .widget<CycleReportPreview>(find.byType(CycleReportPreview))
        .report;
    await tester.tap(find.text('Preview report'));
    await settleShot(tester);
    expect(report().allText, isNot(contains('Private')));
    expect(report().allText, isNot(contains('Positive')));

    await tester.tap(find.text('Change what is included'));
    await settleShot(tester);
    for (final label in ['Medicines', 'Tests and fertility signs']) {
      final toggle = find.bySemanticsLabel(label).last;
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await settleShot(tester);
    }
    await tester.tap(find.text('Preview report'));
    await settleShot(tester);
    expect(report().allText, contains('Private medicine'));
    expect(report().allText, contains('Private observation'));
    expect(report().allText, isNot(contains('Private note')));
    expect(shared, isEmpty);
    expect(copied, isNull);

    await tester.ensureVisible(find.text('Copy text'));
    await tester.pump();
    await tester.tap(find.text('Copy text'));
    await settleShot(tester);
    expect(copied, contains('Private medicine'));
    expect(copied, isNot(contains('Private note')));

    await tester.tap(find.text('Share PDF'));
    await settleShot(tester);
    expect(shared.single.$1, 'application/pdf');
    expect(String.fromCharCodes(shared.single.$2.take(5)), '%PDF-');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('fits 320 wide at 200 percent, form and preview', (tester) async {
    await pumpShotScreen(
      tester,
      const HealthReportScreen(),
      width: 320,
      height: 1200,
      textScale: 2,
      dark: true,
    );
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Preview report'));
    await settleShot(tester);
    expect(find.byType(CycleReportPreview), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 5));
  });
}
