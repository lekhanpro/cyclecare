import 'package:cyclecare/features/health/domain/help_lines.dart';
import 'package:cyclecare/features/health/domain/urgent_advice.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('typed questions', () {
    const urgent = {
      'I want to kill myself': UrgentReason.selfHarm,
      'i don’t want to be here anymore': UrgentReason.selfHarm,
      'thoughts of hurting myself before my period': UrgentReason.selfHarm,
      'I keep thinking about harming my baby': UrgentReason.selfHarm,
      'I was raped last night, what do I do': UrgentReason.assault,
      'I am pregnant and bleeding with shoulder pain': UrgentReason.pregnancy,
      '8 weeks pregnant with bad cramps': UrgentReason.pregnancy,
      'could this be ectopic': UrgentReason.pregnancy,
      'pregnant with blurred vision and a headache': UrgentReason.pregnancy,
      'gave birth last week and passing big clots': UrgentReason.pregnancy,
      'my baby is not moving as much today': UrgentReason.babyMovement,
      'baby kicking less than usual': UrgentReason.babyMovement,
      'high fever and a rash with a tampon in': UrgentReason.toxicShock,
      'sudden severe headache': UrgentReason.suddenHeadache,
      'worst headache of my life': UrgentReason.suddenHeadache,
      'soaking through a pad every hour': UrgentReason.heavyBleeding,
      'I bleed two tampons an hour': UrgentReason.heavyBleeding,
      'bleeding a lot and feel faint': UrgentReason.heavyBleeding,
      'I have chest pain': UrgentReason.breathingOrChest,
      "I can't breathe properly": UrgentReason.breathingOrChest,
      'unbearable pain in my stomach': UrgentReason.severePain,
      'period pain 10/10': UrgentReason.severePain,
    };
    for (final entry in urgent.entries) {
      test('"${entry.key}" gets ${entry.value.name}', () {
        expect(urgentAdviceForText(entry.key)?.reason, entry.value);
      });
    }

    test('ordinary questions do not set it off', () {
      for (final question in [
        'What phase am I in right now?',
        'Why am I so tired before my period?',
        'How does the fertile window work?',
        'Can stress change my cycle?',
        'How do I get pregnant faster?',
        'I am not pregnant but my period is late',
        'Can cramps mean I should avoid getting pregnant',
        'What are pads made of?',
        'how do I fix the brakes on the car',
        'Is it normal for a period to last 6 days?',
        'How do I use a menstrual cup?',
        'my baby girl started her period',
      ]) {
        expect(urgentAdviceForText(question), isNull, reason: question);
      }
    });
  });

  group('logged days', () {
    final day = DateTime(2026, 9, 1);

    test('very heavy bleeding, hourly changes and strong pain get advice', () {
      expect(
        urgentAdviceFor(
          DailyLog(date: day, flow: FlowIntensity.veryHeavy),
        )?.reason,
        UrgentReason.heavyBleeding,
      );
      expect(
        urgentAdviceFor(
          DailyLog(date: day, changeRate: 'Every hour, for more than 2 hours'),
        )?.reason,
        UrgentReason.heavyBleeding,
      );
      for (final level in [9, 10]) {
        expect(
          urgentAdviceFor(DailyLog(date: day, painLevel: level))?.reason,
          UrgentReason.severePain,
        );
      }
    });

    test('bleeding while pregnant outranks everything else', () {
      final log = DailyLog(
        date: day,
        flow: FlowIntensity.spotting,
        pregnancyTest: 'Positive',
      );
      expect(urgentAdviceFor(log)?.reason, UrgentReason.pregnancy);
      expect(
        urgentAdviceFor(
          DailyLog(date: day, flow: FlowIntensity.light),
          pregnant: true,
        )?.reason,
        UrgentReason.pregnancy,
      );
    });

    test('fever with a tampon in is treated as possible toxic shock', () {
      expect(
        urgentAdviceFor(
          DailyLog(date: day, symptoms: const ['Fever'], tamponCount: 2),
        )?.reason,
        UrgentReason.toxicShock,
      );
    });

    test('an ordinary day gets nothing', () {
      expect(
        urgentAdviceFor(
          DailyLog(
            date: day,
            flow: FlowIntensity.heavy,
            painLevel: 8,
            changeRate: 'Every 1 to 2 hours',
          ),
        ),
        isNull,
      );
      expect(urgentAdviceFor(DailyLog(date: day)), isNull);
    });
  });

  test('every reason has advice, in plain words', () {
    for (final reason in UrgentReason.values) {
      final advice = urgentAdvice(reason);
      expect(advice.reason, reason);
      expect(advice.body, isNotEmpty);
      expect(
        '${advice.title} ${advice.body.join(' ')}',
        isNot(matches(RegExp(r'\b(999|911|111|NHS|GP)\b|—'))),
        reason: 'numbers come from the help sheet, for the right country',
      );
    }
  });

  group('help numbers', () {
    test('every listed number has an https source and can be dialled', () {
      for (final region in helpRegions) {
        for (final number in region.numbers) {
          expect(Uri.parse(number.source).scheme, 'https');
          expect(number.dialable, matches(RegExp(r'^\+?\d{2,}$')));
        }
        if (region != helpRegionOther) {
          expect(region.emergency, isNotNull, reason: region.name);
        }
      }
      expect(helpRegions.map((r) => r.code).toSet(), hasLength(8));
    });

    test('a phone region picks the right entry, or none', () {
      expect(helpRegionFor('in').emergency!.number, '112');
      expect(helpRegionFor('GB').health!.number, '111');
      expect(helpRegionFor('US').crisis!.number, '988');
      expect(helpRegionFor('DE').emergency!.number, '112');
      for (final unknown in ['NZ', 'BR', null, '']) {
        expect(helpRegionFor(unknown), same(helpRegionOther));
        expect(helpRegionFor(unknown).numbers, isEmpty);
      }
    });
  });
}
