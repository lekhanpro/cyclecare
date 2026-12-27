import 'dart:io';

import 'package:cyclecare/core/theme/app_symbols.g.dart';
import 'package:cyclecare/features/period_care/application/pain_map_controller.dart';
import 'package:cyclecare/features/period_care/application/period_care_report_provider.dart';
import 'package:cyclecare/features/period_care/domain/body_art.dart';
import 'package:cyclecare/features/period_care/domain/body_svg.dart';
import 'package:cyclecare/features/period_care/domain/period_care_report.dart';
import 'package:cyclecare/features/period_care/domain/period_product.dart';
import 'package:cyclecare/features/period_care/domain/product_wear.dart';
import 'package:cyclecare/features/tracking/application/cycle_report_pdf.dart';
import 'package:cyclecare/features/tracking/domain/cycle_health_report.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/cycle_report.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final day = DateTime(2026, 11, 2);
  const cramp = PainMark(3, {PainKind.cramping});

  test('places have ids of their own and lie on the page', () {
    expect({for (final p in bodyPlaces) p.id}, hasLength(bodyPlaces.length));
    expect({
      for (final p in bodyPlaces) '${p.side.name} ${p.label}',
    }, hasLength(bodyPlaces.length));
    for (final place in bodyPlaces) {
      expect(place.x - place.rx, greaterThan(20));
      expect(place.x + place.rx, lessThan(bodyWidth - 20));
      expect(place.y + place.ry, lessThan(bodyHeight));
      // Its own middle finds it, however close the others are.
      expect(bodyPlaceAt(place.side, place.x, place.y, slack: 10), place);
    }
    expect(bodyPlaceAt(BodySide.front, 5, 5, slack: 10), isNull);
  });

  test('left is her own left', () {
    BodyPlace at(String id) => BodyPlace.byId(id)!;
    expect(at('knee_left').x, greaterThan(100));
    expect(at('calf_left').x, lessThan(100));
  });

  test('every kind and product has its picture', () {
    for (final kind in PainKind.values) {
      expect(appSymbols, contains(kind.symbol));
    }
    for (final product in PeriodProduct.values) {
      expect(appSymbols, contains(product.symbol));
      for (final fullness in Fullness.values) {
        expect(appSymbols, contains(fullness.symbolOn(product)));
      }
    }
  });

  test('a day keeps what it does not know', () {
    final read = PainMapDay.fromJson({
      'id': '2026-11-02',
      'marks': {
        'lower_belly': cramp.toJson(),
        'left_wing': {'strength': 2},
        'knee_left': {'strength': 9},
      },
    })!;
    expect(read.marks, {'lower_belly': cramp});
    expect((read.toJson()['marks']! as Map).keys, contains('left_wing'));
    expect((read.toJson()['marks']! as Map).keys, contains('knee_left'));
  });

  test('counts days, not marks, against the days that have a map', () {
    final summary = PainMapSummary.of([
      PainMapDay(day, const {'lower_belly': cramp, 'lower_back': PainMark(1)}),
      PainMapDay(DateTime(2026, 11, 3), const {'lower_belly': cramp}),
      PainMapDay(DateTime(2026, 11, 4), const {'lower_belly': PainMark(1)}),
      PainMapDay(DateTime(2026, 11, 5), const {}),
    ]);
    expect(summary.days, 3);
    expect(summary.places.first.place.id, 'lower_belly');
    expect(summary.places.first.days, 3);
    expect(summary.levels, {'lower_belly': 3, 'lower_back': 1});
    expect(summary.kinds, {PainKind.cramping: 2});
    expect(PainMapSummary.of(const []).levels, isEmpty);
  });

  test('phases leave out days they cannot place; months run newest first', () {
    final days = [
      PainMapDay(day, const {'head': cramp}),
      PainMapDay(DateTime(2026, 12, 1), const {'head': cramp}),
    ];
    expect(
      painByPhase(days, (d) => d.month == 11 ? CyclePhase.menstrual : null),
      {
        CyclePhase.menstrual: [days.first],
      },
    );
    expect(painByMonth(days).keys.first, DateTime(2026, 12));
  });

  test('marks are kept by day, and a day without marks has no map', () async {
    SharedPreferences.setMockInitialValues({});
    var container = ProviderContainer();
    addTearDown(() => container.dispose());
    await container
        .read(painMapProvider.notifier)
        .edit(DateTime(2026, 11, 2, 15), (m) => {...m, 'lower_belly': cramp});
    container.dispose();
    container = ProviderContainer();
    final days = await container.read(painMapProvider.future);
    expect(days.single.day, day);
    expect(days.single.marks, {'lower_belly': cramp});
    await container.read(painMapProvider.notifier).edit(day, (_) => {});
    expect(await container.read(painMapProvider.future), isEmpty);
  });

  group('the report', () {
    List<ReportSection> sections() => periodCareSections(
      start: DateTime(2026, 10),
      end: DateTime(2026, 12),
      today: DateTime(2026, 12),
      periods: [
        CycleEvent(id: 'p', startDate: day, endDate: DateTime(2026, 11, 6)),
      ],
      wears: [
        for (var i = 0; i < 6; i++)
          ProductWear(
            id: '$i',
            product: PeriodProduct.pad,
            on: day.add(Duration(hours: 4 * i)),
            off: day.add(Duration(hours: 4 * i + 4)),
            fullness: Fullness.full,
          ),
      ],
      painDays: [
        PainMapDay(day, const {'lower_belly': cramp, 'calf_left': PainMark(1)}),
      ],
    );

    test('has a short table and one picture, or nothing', () {
      final made = sections();
      expect(made, hasLength(2));
      final table = made.first.blocks.first as ReportTable;
      expect(table.rows.single, ['2 Nov 2026', '6', '6', '', '', '120']);
      expect(made.last.blocks.whereType<ReportBodyMap>(), hasLength(1));
      final text = sectionsAsText(made);
      expect(text, contains('PERIOD PRODUCTS'));
      expect(text, contains('Lower belly: 1 day, strong'));
      expect(text, isNot(contains('none')));
      expect(periodCareSections(start: day, end: day, today: day), isEmpty);
      expect(sectionsAsText(const []), isEmpty);
    });

    test('prints', () async {
      final report = buildCycleReport(
        periods: const [],
        logs: const [],
        options: HealthReportOptions(start: DateTime(2026, 10), end: day),
        today: DateTime(2026, 12),
        periodCare: sections(),
      );
      expect(report.allText, contains('Where it hurt'));
      final bytes = await buildCycleReportPdf(
        report,
        regular: await rootBundle.load('assets/fonts/DMSans-Regular.ttf'),
        bold: await rootBundle.load('assets/fonts/DMSans-Bold.ttf'),
      );
      expect(bytes.length, greaterThan(2000));
      if (const bool.fromEnvironment('SHOTS')) {
        File('build/shots/care-report.pdf')
          ..createSync(recursive: true)
          ..writeAsBytesSync(bytes);
      }
      expect(bodySvg(const {'lower_belly': 2}), contains('fill-opacity'));
    });
  });
}
