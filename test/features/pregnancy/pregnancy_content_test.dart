import 'dart:io';
import 'dart:math' as math;

import 'package:cyclecare/features/pregnancy/domain/contraction.dart';
import 'package:cyclecare/features/pregnancy/domain/help_guidance.dart';
import 'package:cyclecare/features/pregnancy/domain/week_object.dart';
import 'package:cyclecare/features/pregnancy/pregnancy_content.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  PregnancyWeek week(int n) => PregnancyContent.forWeek(n);
  String all(PregnancyWeek w) =>
      '${w.babyUpdate} ${w.bodyUpdate} ${w.tip} ${w.callNote ?? ''}';

  test('warning signs are never described as only normal', () {
    expect(week(34).bodyUpdate, isNot(contains('blur')));
    expect(week(34).callNote, contains('Blurred vision'));
    expect(week(34).callNote, contains('straight away'));
    for (final n in [21, 33, 38]) {
      expect(week(n).callNote, contains('Sudden swelling'), reason: 'week $n');
    }
    for (final n in [19, 28]) {
      expect(week(n).callNote, contains('palms'), reason: 'week $n');
      expect(week(n).callNote, contains('same-day call'), reason: 'week $n');
    }
    for (final n in [10, 18]) {
      expect(week(n).callNote, contains('headache'), reason: 'week $n');
    }
    expect(week(24).callNote, contains('24 weeks'));
    expect(week(31).callNote, contains('Before 37 weeks'));
  });

  test('no movement target, and no claim that babies slow down', () {
    for (final entry in PregnancyContent.weeks) {
      final text = all(entry).toLowerCase();
      expect(text, isNot(contains('counting movements')));
      expect(entry.babyUpdate, isNot(contains('less room')));
      expect(text, isNot(contains('amniotic fluid begins to decrease')));
    }
    expect(week(29).babyUpdate, contains('right up to and during labour'));
  });

  test('the weekly picture is about as long as the baby', () {
    for (final size in PregnancyContent.sizes) {
      final object = WeekObject.of(size);
      expect(
        (object.mm - size.lengthMm).abs(),
        // Under a centimetre, a tenth is less than anybody can see.
        lessThanOrEqualTo(math.max(2, size.lengthMm * 0.1)),
        reason: 'week ${size.week}: ${object.phrase}',
      );
    }
    expect(
      {for (final s in PregnancyContent.sizes) WeekObject.of(s)},
      WeekObject.values.toSet(),
      reason: 'every picture is used',
    );
  });

  test('sizes cover weeks 4 to 40 and only ever grow', () {
    expect(PregnancyContent.sizes, hasLength(37));
    for (var i = 1; i < PregnancyContent.sizes.length; i++) {
      final a = PregnancyContent.sizes[i - 1];
      final b = PregnancyContent.sizes[i];
      expect(b.week, a.week + 1);
      expect(b.lengthMm, greaterThanOrEqualTo(a.lengthMm));
      if (b.lowGrams != null) {
        expect(b.lowGrams, lessThan(b.highGrams!));
        if (a.lowGrams != null) {
          expect(b.lowGrams, greaterThan(a.lowGrams!));
          expect(b.highGrams, greaterThan(a.highGrams!));
        }
      }
    }
    final twenty = PregnancyContent.sizeFor(20)!;
    expect(twenty.lengthLabel, '25.6 cm');
    expect(twenty.measuredLabel, 'head to heel');
    expect(twenty.weightLabel, '275 to 387 g');
    expect(PregnancyContent.sizeFor(40)!.weightLabel, '3.0 to 4.2 kg');
    expect(PregnancyContent.sizeFor(8)!.weightLabel, isNull);
  });

  test('trimesters match the articles, and every week matches its range', () {
    expect(PregnancyContent.trimesterFor(12), 1);
    expect(PregnancyContent.trimesterFor(13), 2);
    for (final entry in PregnancyContent.weeks) {
      expect(entry.trimester, PregnancyContent.trimesterFor(entry.week));
    }
  });

  test('help speaks to the person it is for', () {
    String text(HelpAudience a) => HelpGuidance.signsFor(
      a,
    ).map((s) => '${s.title} ${s.detail}').join(' ').toLowerCase();
    expect(text(HelpAudience.pregnant), contains('moving less'));
    expect(text(HelpAudience.afterBirth), contains('heavy bleeding'));
    expect(text(HelpAudience.afterBirth), isNot(contains('moving less')));
    expect(text(HelpAudience.afterLoss), contains('heavy bleeding'));
    expect(text(HelpAudience.afterLoss), isNot(contains('baby')));
    for (final audience in HelpAudience.values) {
      expect(text(audience), contains('headache'));
      expect(text(audience), contains('sight'));
      expect(text(audience), contains('chest pain'));
    }
  });

  test('nothing after a loss mentions a baby or a reason', () {
    final text = [
      EndedPregnancyCopy.title,
      EndedPregnancyCopy.stopped,
      ...EndedPregnancyCopy.body,
    ].join(' ').toLowerCase();
    expect(text, isNot(contains('baby')));
    expect(text, isNot(contains('why')));
    final view = File(
      'lib/features/pregnancy/presentation/ended_pregnancy_view.dart',
    ).readAsLinesSync().where((l) => !l.trim().startsWith('//')).join();
    expect(view.toLowerCase(), isNot(contains('baby')));
  });

  test('long contraction gaps read as hours, not thousands of minutes', () {
    expect(
      formatContractionDuration(const Duration(minutes: 1600)),
      '26 h 40 min',
    );
    expect(
      formatContractionDuration(const Duration(minutes: 59)),
      '59 min 00 s',
    );
  });
}
