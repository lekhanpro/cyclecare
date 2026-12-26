// Real sentences for "Tell CycleCare". Each one is a test of its own.
//
// Today is Saturday 26 December 2026 in every case. An entry is written as
// "field|option" (":level" for a strength) or "field=value". Sentences with
// an empty list must record nothing.
import 'package:cyclecare/features/health/domain/urgent_advice.dart';
import 'package:cyclecare/features/quick_words/domain/quick_words_parser.dart';
import 'package:cyclecare/features/tracking/domain/cycle_models.dart';
import 'package:cyclecare/features/tracking/domain/daily_log_validator.dart';
import 'package:flutter_test/flutter_test.dart';

class _Case {
  const _Case(
    this.text,
    this.entries, {
    this.unknown = const [],
    this.leftOut = const [],
    this.day = 0,
    this.dayProblem = false,
    this.urgent,
  });

  final String text;
  final List<String> entries;
  final List<String> unknown;
  final List<String> leftOut;
  final int day;
  final bool dayProblem;
  final UrgentReason? urgent;
}

final _today = DateTime(2026, 12, 26);

const _cases = [
  _Case(
    'bad cramps since morning, sad, heavy flow, slept 6 hours, took ibuprofen',
    [
      'symptomsBody|Cramps:3',
      'mood|Sad',
      'flow|Heavy',
      'sleepHours=6.0',
      'medicineName=Ibuprofen',
    ],
  ),
  _Case('no headache', [], leftOut: ['Headache']),
  _Case('no headache or nausea today', [], leftOut: ['Headache', 'Nausea']),
  _Case(
    'headache but no cramps',
    ['symptomsBody|Headache'],
    leftOut: ['Cramps'],
  ),
  _Case(
    'cramps gone, still bloated',
    ['symptomsDigestion|Bloating'],
    leftOut: ['Cramps'],
  ),
  _Case('I\'m feeling sick and had a migraine', [
    'symptomsDigestion|Nausea',
    'symptomsBody|Migraine',
  ]),
  _Case('being sick all night', ['symptomsRest|Sickness']),
  _Case('mild cramps', ['symptomsBody|Cramps:1']),
  _Case('a bit of a headache', ['symptomsBody|Headache:1']),
  _Case('really bad back pain', ['symptomsBody|Back pain:3']),
  _Case('cramps are really bad', ['symptomsBody|Cramps:3']),
  _Case('severe cramping and lower back pain', [
    'symptomsBody|Cramps:3',
    'symptomsBody|Back pain',
  ], urgent: UrgentReason.severePain),
  _Case('slight nausea this morning', ['symptomsDigestion|Nausea:1']),
  _Case('splitting headache', ['symptomsBody|Headache:3']),
  _Case('spotting', ['flow|Spotting']),
  _Case('light flow', ['flow|Light']),
  _Case('period is quite light today', ['flow|Light']),
  _Case('very heavy flow', [
    'flow|Very heavy',
  ], urgent: UrgentReason.heavyBleeding),
  _Case(
    'flooding, had to change every hour',
    ['flow|Very heavy'],
    unknown: ['change every hour'],
    urgent: UrgentReason.heavyBleeding,
  ),
  _Case('medium flow', ['flow|Medium']),
  _Case('flow heavy', ['flow|Heavy']),
  _Case('bleeding heavily', ['flow|Heavy']),
  _Case('period started today', [], unknown: ['period']),
  _Case('on my period', [], unknown: ['period']),
  _Case('no period yet', [], leftOut: ['Bleeding']),
  _Case('no bleeding today', [], leftOut: ['Bleeding']),
  _Case('spotted a little', ['flow|Spotting']),
  _Case('brown spotting', ['flow|Spotting'], unknown: ['brown']),
  _Case('light bleeding, cramps 6/10', [
    'flow|Light',
    'symptomsBody|Cramps',
    'painLevel=6',
  ]),
  _Case('pain 8 out of 10', ['painLevel=8']),
  _Case('pain level 4', ['painLevel=4']),
  _Case('cramps 7/10', ['symptomsBody|Cramps', 'painLevel=7']),
  _Case('7/10', [], unknown: ['7 10']),
  _Case('slept 6 hours', ['sleepHours=6.0']),
  _Case('slept 7.5 hours last night', ['sleepHours=7.5']),
  _Case('slept six and a half hours', ['sleepHours=6.5']),
  _Case('8h sleep', ['sleepHours=8.0']),
  _Case('slept for 5 hrs', ['sleepHours=5.0']),
  _Case('only got 4 hours of sleep', ['sleepHours=4.0']),
  _Case('slept 7', ['sleepHours=7.0']),
  _Case('couldn\'t sleep', ['symptomsRest|Insomnia']),
  _Case('didn\'t sleep well', ['symptomsRest|Poor sleep']),
  _Case('slept well', ['sleepQuality|Restful']),
  _Case('tossed and turned all night', ['sleepQuality|Restless']),
  _Case('woke up a lot', ['sleepQuality|Interrupted']),
  _Case('drank 2 litres of water', ['waterMl=2000']),
  _Case('6 glasses of water', ['waterMl=1500']),
  _Case('had a glass of water', ['waterMl=250']),
  _Case('water 1500 ml', ['waterMl=1500']),
  _Case('drank 64 oz of water', ['waterMl=1893']),
  _Case('500ml water', ['waterMl=500']),
  _Case('drank 2 cups of water', ['waterMl=500']),
  _Case('temp 36.6', ['temperatureCelsius=36.6']),
  _Case('bbt 36.45 C', ['temperatureCelsius=36.45']),
  _Case('temperature 97.8 F', ['temperatureCelsius=36.56']),
  _Case('basal temp 97.9', ['temperatureCelsius=36.61']),
  _Case('36.7°C', ['temperatureCelsius=36.7']),
  _Case('temp 39', ['temperatureCelsius=39.0']),
  _Case('weight 60 kg', ['weightKg=60.0']),
  _Case('weighed 132 lb', ['weightKg=59.9']),
  _Case('weight 9 st 4', ['weightKg=59.0']),
  _Case('I weigh 9 stone 4 pounds', ['weightKg=59.0']),
  _Case('weight 61.5kg', ['weightKg=61.5']),
  _Case('walked for 30 minutes', [
    'exerciseType|Walking',
    'exerciseMinutes=30',
  ]),
  _Case('30 minute walk', ['exerciseMinutes=30', 'exerciseType|Walking']),
  _Case('yoga 20 min', ['exerciseType|Yoga', 'exerciseMinutes=20']),
  _Case('ran for an hour', ['exerciseType|Running', 'exerciseMinutes=60']),
  _Case('went for a run', ['exerciseType|Running']),
  _Case('did yoga and stretching', [
    'exerciseType|Yoga',
    'careActions|Stretching',
  ]),
  _Case('swam half an hour', ['exerciseType|Swimming', 'exerciseMinutes=30']),
  _Case('gym for 45 mins', ['exerciseType|Strength', 'exerciseMinutes=45']),
  _Case('used a heat pad', ['careActions|Heat pad']),
  _Case('hot water bottle helped', ['careActions|Heat pad']),
  _Case(
    'hot water bag on my tummy',
    ['careActions|Heat pad'],
    unknown: ['tummy'],
  ),
  _Case('took paracetamol', ['medicineName=Paracetamol']),
  _Case('took 2 ibuprofen', ['medicineName=Ibuprofen'], unknown: ['2']),
  _Case('had a crocin', ['medicineName=Crocin']),
  _Case('took dolo 650', ['medicineName=Dolo 650']),
  _Case('meftal spas for cramps', [
    'medicineName=Meftal Spas',
    'symptomsBody|Cramps',
  ]),
  _Case('took painkillers', ['medicineTaken|Taken']),
  _Case('took ibuprofen 400mg', [
    'medicineName=Ibuprofen',
    'medicineDose=400 mg',
  ]),
  _Case('took my meds', ['medicineTaken|Taken']),
  _Case('didn\'t take any medicine', [], leftOut: ['Medicine']),
  _Case('diarrhoea and tummy ache', [
    'symptomsDigestion|Diarrhea',
    'symptomsDigestion|Stomach pain',
  ]),
  _Case('loose motions and acidity', [
    'symptomsDigestion|Diarrhea',
    'symptomsDigestion|Heartburn',
  ]),
  _Case('gas and bloating', [
    'symptomsDigestion|Flatulence',
    'symptomsDigestion|Bloating',
  ]),
  _Case('constipated', ['symptomsDigestion|Constipation']),
  _Case('feeling knackered', ['mood|Exhausted']),
  _Case('shattered and grumpy', ['mood|Exhausted', 'mood|Grumpy']),
  _Case('hot flushes at night', ['symptomsRest|Hot flashes']),
  _Case('night sweats', ['symptomsRest|Night sweats']),
  _Case('pimples on my chin', ['symptomsSkin|Acne'], unknown: ['chin']),
  _Case('acne breakout', ['symptomsSkin|Acne']),
  _Case('hair fall', ['symptomsSkin|Hair changes']),
  _Case('spots on my face', ['symptomsSkin|Acne']),
  _Case('tired and irritable', ['mood|Tired', 'mood|Irritable']),
  _Case('anxious and stressed', ['mood|Anxious', 'mood|Stressed']),
  _Case('feeling low', ['mood|Sad']),
  _Case('feeling down and teary', ['mood|Sad', 'mood|Emotional']),
  _Case('mood swings', ['mood|Mood swings']),
  _Case('happy', ['mood|Happy']),
  _Case('feeling great', ['mood|Happy']),
  _Case('calm', ['mood|Calm']),
  _Case('angry and frustrated', ['mood|Angry', 'mood|Frustrated']),
  _Case('lonely', ['mood|Lonely']),
  _Case('exhausted', ['mood|Exhausted']),
  _Case('low energy', ['energy|Low']),
  _Case('no energy at all', ['energy|Low']),
  _Case('lots of energy', ['energy|High']),
  _Case('energy was steady', ['energy|Steady']),
  _Case('no appetite', ['appetite|Less than usual']),
  _Case('not hungry', ['appetite|Less than usual']),
  _Case('starving all day', ['symptomsDigestion|Hunger']),
  _Case('craving chocolate', ['symptomsDigestion|Cravings']),
  _Case('tender breasts', ['symptomsBody|Tender breasts']),
  _Case('sore boobs', ['symptomsBody|Tender breasts']),
  _Case('dizzy', ['symptomsBody|Dizziness']),
  _Case('giddiness', ['symptomsBody|Dizziness']),
  _Case('headahce', ['symptomsBody|Headache']),
  _Case('diarrhea', ['symptomsDigestion|Diarrhea']),
  _Case('nausous', ['symptomsDigestion|Nausea']),
  _Case('bloted', ['symptomsDigestion|Bloating']),
  _Case('cramsp', ['symptomsBody|Cramps']),
  _Case('exausted', ['mood|Exhausted']),
  _Case('iritable', ['mood|Irritable']),
  _Case('migrane', ['symptomsBody|Migraine']),
  _Case('nauseaus', ['symptomsDigestion|Nausea']),
  _Case('tension and headache', ['mood|Tension', 'symptomsBody|Headache']),
  _Case('body pain', ['symptomsBody|Body aches']),
  _Case('yesterday: mild headache', ['symptomsBody|Headache:1'], day: -1),
  _Case('yesterday I had bad cramps', ['symptomsBody|Cramps:3'], day: -1),
  _Case('day before yesterday heavy flow', ['flow|Heavy'], day: -2),
  _Case('2 days ago light flow', ['flow|Light'], day: -2),
  _Case('two days ago spotting', ['flow|Spotting'], day: -2),
  _Case('on monday cramps', ['symptomsBody|Cramps'], day: -5),
  _Case('tomorrow cramps', ['symptomsBody|Cramps'], dayProblem: true),
  _Case('yesterday cramps, today headache', [
    'symptomsBody|Cramps',
    'symptomsBody|Headache',
  ], dayProblem: true),
  _Case('since yesterday cramps', ['symptomsBody|Cramps']),
  _Case('last night slept 5 hours', ['sleepHours=5.0']),
  _Case('went to the market', [], unknown: ['went to the market']),
  _Case('had a busy day at work', [], unknown: ['busy day at work']),
  _Case(
    'feeling great, went to the market',
    ['mood|Happy'],
    unknown: ['went to the market'],
  ),
  _Case(
    'had dinner with friends, happy',
    ['mood|Happy'],
    unknown: ['dinner with friends'],
  ),
  _Case('had sex', ['intimacy|Partnered']),
  _Case('had protected sex', ['protection|Condom']),
  _Case('used a condom', ['protection|Condom']),
  _Case('positive pregnancy test', ['pregnancyTest|Positive']),
  _Case('negative ovulation test', ['ovulationTest|Negative']),
  _Case('egg white discharge', ['cervicalMucus|Egg-white']),
  _Case('creamy discharge', ['discharge|Creamy']),
  _Case(
    'soaking a pad every hour',
    [],
    unknown: ['soaking a pad every hour'],
    urgent: UrgentReason.heavyBleeding,
  ),
  _Case(
    'soaking through pads every hour for 3 hours',
    [],
    unknown: ['3 hours', 'soaking through pads every hour'],
    urgent: UrgentReason.heavyBleeding,
  ),
  _Case(
    'fainting',
    [],
    unknown: ['fainting'],
    urgent: UrgentReason.breathingOrChest,
  ),
  _Case(
    'I fainted at work',
    [],
    unknown: ['fainted at work'],
    urgent: UrgentReason.breathingOrChest,
  ),
  _Case(
    'feeling faint and bleeding heavily',
    ['flow|Heavy'],
    unknown: ['feeling faint'],
    urgent: UrgentReason.heavyBleeding,
  ),
  _Case(
    'suicidal thoughts',
    [],
    unknown: ['suicidal thoughts'],
    urgent: UrgentReason.selfHarm,
  ),
  _Case(
    'I want to die',
    [],
    unknown: ['want to die'],
    urgent: UrgentReason.selfHarm,
  ),
  _Case(
    'sudden worst headache of my life',
    ['symptomsBody|Headache:3'],
    unknown: ['sudden', 'life'],
    urgent: UrgentReason.suddenHeadache,
  ),
  _Case(
    'chest pain',
    [],
    unknown: ['chest pain'],
    urgent: UrgentReason.breathingOrChest,
  ),
  _Case('heavy flow and dizzy', ['flow|Heavy', 'symptomsBody|Dizziness']),
  _Case('feeling a bit dizzy', ['symptomsBody|Dizziness:1']),
  _Case(
    'very heavy period with clots',
    ['flow|Very heavy'],
    unknown: ['clots'],
    urgent: UrgentReason.heavyBleeding,
  ),
  _Case('6 hours', [], unknown: ['6 hours']),
  _Case('30 minutes', [], unknown: ['30 minutes']),
  _Case('2 litres', [], unknown: ['2 litres']),
  _Case('weight 60', [], unknown: ['60']),
  _Case('water 2', [], unknown: ['2']),
  _Case('temp 50', [], unknown: ['50']),
  _Case('slept 30 hours', [], unknown: ['30 hours']),
  _Case('fine', ['mood|Normal']),
  _Case('okay day', ['mood|Normal']),
  _Case('not too bad', [], unknown: ['not too bad']),
  _Case('light flow, heavy flow', [], unknown: ['light flow, heavy flow']),
  _Case(
    'happy, sad, anxious, calm, tired, stressed, angry, lonely, bored, excited',
    [
      'mood|Happy',
      'mood|Sad',
      'mood|Anxious',
      'mood|Calm',
      'mood|Tired',
      'mood|Stressed',
      'mood|Angry',
      'mood|Lonely',
    ],
    unknown: ['bored, excited'],
  ),
  _Case('cramps, cramps, bad cramps', ['symptomsBody|Cramps:3']),
  _Case('had a nap', ['careActions|Rest']),
  _Case('rested all day', ['careActions|Rest']),
  _Case('missed work because of cramps', [
    'painInterference|Unable to do usual activities',
    'symptomsBody|Cramps',
  ]),
  _Case('stayed in bed', ['painInterference|Unable to do usual activities']),
  _Case('could not work', ['painInterference|Unable to do usual activities']),
  _Case('feeling poorly', ['mood|Ill']),
  _Case('under the weather', ['mood|Ill']),
  _Case('period pains', ['symptomsBody|Cramps']),
  _Case('tummy cramps', ['symptomsBody|Cramps']),
  _Case('had loose motion', ['symptomsDigestion|Diarrhea']),
  _Case('body ache and fever', [
    'symptomsBody|Body aches',
    'symptomsRest|Fever',
  ]),
  _Case('feverish', ['symptomsRest|Fever']),
  _Case('feeling giddy', ['symptomsBody|Dizziness']),
  _Case('hairfall', ['symptomsSkin|Hair changes']),
  _Case('slept 6 hrs, drank 3 ltr water', ['sleepHours=6.0', 'waterMl=3000']),
  _Case('walked 5000 steps', ['exerciseType|Walking'], unknown: ['5000 steps']),
  _Case('drank 1.5 l water', ['waterMl=1500']),
  _Case('jogged 20 mins', ['exerciseType|Running', 'exerciseMinutes=20']),
  _Case('did pranayama', ['careActions|Breathing']),
  _Case('temp 98.6', ['temperatureCelsius=37.0']),
  _Case('36,8 degrees', ['temperatureCelsius=36.8']),
  _Case('weight 58 kgs', ['weightKg=58.0']),
  _Case('weighed 120 lbs', ['weightKg=54.4']),
  _Case('not stressed', [], leftOut: ['Stressed']),
  _Case('no cramps today, feeling great', ['mood|Happy'], leftOut: ['Cramps']),
  _Case(
    'cramps aren\'t too bad',
    ['symptomsBody|Cramps'],
    unknown: ['arent too bad'],
  ),
  _Case('less cramps than yesterday', ['symptomsBody|Cramps']),
  _Case('cramps for 3 days', ['symptomsBody|Cramps'], unknown: ['3 days']),
  _Case('headache is better', ['symptomsBody|Headache'], unknown: ['better']),
  _Case('I\'m not anxious', [], leftOut: ['Anxious']),
  _Case('no pain', [], leftOut: ['Pain']),
  _Case('pain 0', ['painLevel=0']),
  _Case('slept 5 hours and woke up a lot', [
    'sleepHours=5.0',
    'sleepQuality|Interrupted',
  ]),
  _Case('moderate bloating', ['symptomsDigestion|Bloating:2']),
  _Case('quite bloated', ['symptomsDigestion|Bloating:2']),
  _Case(
    'nausea, no vomiting',
    ['symptomsDigestion|Nausea'],
    leftOut: ['Sickness'],
  ),
  _Case('had a hot water bottle and took meftal', [
    'careActions|Heat pad',
    'medicineName=Meftal',
  ]),
  _Case(
    'heavy flow since yesterday, changed pads often',
    ['flow|Heavy'],
    unknown: ['changed pads often'],
  ),
  _Case('yesterday night couldn\'t sleep', ['symptomsRest|Insomnia'], day: -1),
];

void main() {
  group('sentences', () {
    for (final c in _cases) {
      test(c.text, () {
        final result = parseQuickWords(c.text, today: _today);
        expect(result.entries.map((e) => e.describe), c.entries);
        expect(result.unknown.map((u) => u.words), c.unknown);
        expect(result.leftOut, c.leftOut);
        expect(result.day, DateTime(2026, 12, 26 + c.day));
        expect(result.dayProblem != null, c.dayProblem);
        expect(result.urgent?.reason, c.urgent);
        if (c.entries.isEmpty) expect(result.canSave, isFalse);
      });
    }
  });

  test(
    'more than 150 sentences',
    () => expect(_cases.length, greaterThan(150)),
  );

  group('rules', () {
    test('every recorded day is valid', () {
      for (final c in _cases) {
        final result = parseQuickWords(c.text, today: _today);
        final log = result.applyTo(DailyLog(date: result.day));
        expect(DailyLogValidator.validate(log), isEmpty, reason: c.text);
      }
    });

    test('the sample sentence becomes a day', () {
      final result = parseQuickWords(
        'bad cramps since morning, sad, heavy flow, slept 6 hours, took '
        'ibuprofen',
        today: _today,
      );
      final log = result.applyTo(DailyLog(date: _today));
      expect(log.symptoms, ['Cramps']);
      expect(log.symptomLevels, {'Cramps': 3});
      expect(log.moods, ['Sad']);
      expect(log.flow, FlowIntensity.heavy);
      expect(log.sleepHours, 6);
      expect(log.medicineTaken, isTrue);
      expect(log.medicineName, 'Ibuprofen');
    });

    test('a medicine is added to the names already written', () {
      final result = parseQuickWords('took paracetamol', today: _today);
      final before = DailyLog(date: _today, medicineName: 'Iron');
      expect(result.applyTo(before).medicineName, 'Iron, Paracetamol');
      final again = DailyLog(date: _today, medicineName: 'paracetamol');
      expect(result.applyTo(again).medicineName, 'paracetamol');
    });

    test('a dose already written is never replaced', () {
      final result = parseQuickWords('took ibuprofen 400mg', today: _today);
      final before = DailyLog(date: _today, medicineDose: '200 mg');
      expect(result.applyTo(before).medicineDose, '200 mg');
    });

    test('what is recorded joins what the day holds', () {
      final result = parseQuickWords('headache, tired', today: _today);
      final before = DailyLog(
        date: _today,
        symptoms: const ['Cramps'],
        moods: const ['Calm'],
      );
      final after = result.applyTo(before);
      expect(after.symptoms, ['Cramps', 'Headache']);
      expect(after.moods, ['Calm', 'Tired']);
    });

    test('private sections stay out while hidden', () {
      final shown = parseQuickWords('had sex, cramps', today: _today);
      expect(shown.entries.map((e) => e.field.id), [
        'intimacy',
        'symptomsBody',
      ]);
      final hidden = parseQuickWords(
        'had sex, cramps',
        today: _today,
        hidePrivate: true,
      );
      expect(hidden.entries.map((e) => e.field.id), ['symptomsBody']);
      expect(hidden.hiddenPrivate, 1);
    });

    test('bleeding in pregnancy leads to the pregnancy advice', () {
      final result = parseQuickWords(
        'light bleeding',
        today: _today,
        pregnant: true,
      );
      expect(result.urgent?.reason, UrgentReason.pregnancy);
    });

    test('pain of 9 leads to the severe pain advice', () {
      final result = parseQuickWords('pain 9/10', today: _today);
      expect(result.urgent?.reason, UrgentReason.severePain);
    });

    test('weekday names go back to the latest one, today included', () {
      expect(parseQuickWords('saturday cramps', today: _today).day, _today);
      expect(
        parseQuickWords('on sunday cramps', today: _today).day,
        DateTime(2026, 12, 20),
      );
      expect(
        parseQuickWords('friday cramps', today: _today).day,
        DateTime(2026, 12, 25),
      );
    });

    test('a misspelling is marked as read, not hidden', () {
      final entry = parseQuickWords(
        'cramping and diarhhea',
        today: _today,
      ).entries.last;
      expect(entry.describe, 'symptomsDigestion|Diarrhea');
      expect(entry.corrected, isTrue);
    });

    test('a misspelling two letters away is not guessed', () {
      final result = parseQuickWords('diarrrhhea', today: _today);
      expect(result.entries, isEmpty);
      expect(result.unknown.single.words, 'diarrrhhea');
    });

    test('long text and empty text are safe', () {
      expect(parseQuickWords('', today: _today).isEmpty, isTrue);
      expect(parseQuickWords('   ,,, ...', today: _today).isEmpty, isTrue);
      final long = List.filled(1000, 'cramps').join(' ');
      expect(parseQuickWords(long, today: _today).entries, hasLength(1));
    });

    test('the same words always give the same result', () {
      const text = 'yesterday mild headache, 2 litres of water, anxious';
      final a = parseQuickWords(text, today: _today);
      final b = parseQuickWords(text, today: _today);
      expect(
        a.entries.map((e) => e.describe),
        b.entries.map((e) => e.describe),
      );
    });
  });
}
