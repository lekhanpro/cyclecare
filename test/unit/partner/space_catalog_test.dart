import 'package:cyclecare/core/theme/app_symbols.g.dart';
import 'package:cyclecare/features/partner/domain/space_catalog.dart';
import 'package:flutter_test/flutter_test.dart';

/// Words that may never be on a card, for anybody, on any day. The partner's
/// phone cannot know what the other person is going through.
const _banned = {
  'sex and bodies':
      'sex|sexy|sexual|kiss|kissing|naked|nude|undress|lingerie|intimate|'
      'intimacy|aroused|horny|libido|orgasm|bodies|body|breast|breasts|skin|'
      'touch|massage|sensual|seduce|turn on|turned on|make love|bedroom',
  'weight and looks':
      'weight|weigh|diet|diets|calorie|calories|slim|thin|fat|fit|curvy|gym|'
      'figure|beautiful|handsome|ugly|attractive|looks',
  'children and family plans':
      'baby|babies|child|children|childhood|kid|kids|son|daughter|parent|'
      'parents|mum|mom|dad|mother|father|family|families|nursery|names|birth|'
      'birthday|pregnant|pregnancy|this time next year|one day we will|future',
  'fertility and the cycle':
      'fertile|fertility|ovulate|ovulation|conceive|contraception|period|'
      'periods|cycle|cycles|pms|hormone|hormones|hormonal|cramps|moody|mood|'
      'time of the month',
  'money':
      'money|pay|paid|pays|buy|bought|cost|costs|cheap|expensive|salary|rent|'
      'debt|budget|savings|price|rich|poor|afford|loan|earn',
  'former partners and commitment':
      'ex|exes|former|before me|marry|marriage|married|wedding|propose|'
      'engaged|divorce|anniversary|cheat|cheated|cheating|faithful|trust|'
      'jealous|jealousy|loyal|loyalty',
  'past hurt and blame':
      'hurt|regret|regrets|forgive|sorry|fault|blame|argue|argument|fight|'
      'fights|worst|hate|annoy|annoys|annoying|wrong|mistake|mistakes|cry|'
      'angry|disappointed|promise|promised|secret|secrets|lie|lied|why',
  'keeping score':
      'more than me|love more|loves more|who loves|who is better|best partner|'
      'score|points|streak|win|winner|should have|prove',
  'who somebody is':
      'he|she|him|her|his|hers|husband|wife|boyfriend|girlfriend|man|woman|'
      'men|women|boy|girl|guys|ladies|gentleman|king|queen|prince|princess',
  'drink, illness and faith':
      'wine|beer|drunk|drink too|alcohol|doctor|ill|sick|die|died|dead|death|'
      'pray|church|god',
};

void main() {
  final texts = <String, String>{
    for (final q in spaceQuestions) q.id: q.text,
    for (final p in spacePicks.entries) 'pick ${p.key}': p.value.label,
    for (final p in planIdeas.entries) 'plan ${p.key}': p.value.label,
  };

  test('nothing on a card is about what may never be there', () {
    for (final MapEntry(key: subject, value: words) in _banned.entries) {
      final pattern = RegExp('\\b($words)\\b', caseSensitive: false);
      texts.forEach((id, text) {
        expect(
          pattern.firstMatch(text)?.group(0),
          isNull,
          reason: '$subject in $id: "$text"',
        );
      });
    }
  });

  test('the scan finds what it is there for', () {
    bool caught(String text) => _banned.values.any(
      (w) => RegExp('\\b($w)\\b', caseSensitive: false).hasMatch(text),
    );
    for (final bad in [
      'What would we name our baby?',
      'Who loves more?',
      'What did your ex do better?',
      'Where do you like to be kissed? Kiss me.',
      'What would he cook?',
    ]) {
      expect(caught(bad), isTrue, reason: bad);
    }
    expect(caught('A kite, shells and an extra hour'), isFalse);
  });

  test('at least 40 questions, each once, with four different pictures', () {
    expect(spaceQuestions.length, greaterThanOrEqualTo(40));
    expect({
      for (final q in spaceQuestions) q.id,
    }, hasLength(spaceQuestions.length));
    expect({
      for (final q in spaceQuestions) q.text,
    }, hasLength(spaceQuestions.length));
    for (final q in spaceQuestions) {
      expect(q.picks, hasLength(4), reason: q.id);
      final symbols = {for (final p in q.picks) spacePicks[p]!.symbol};
      expect(symbols, hasLength(4), reason: '${q.id}: one picture twice');
      expect(q.since, inInclusiveRange(1, questionBank));
    }
    final used = {for (final q in spaceQuestions) ...q.picks};
    expect(spacePicks.keys.toSet(), used);
  });

  test('every pick and plan has a picture that exists', () {
    for (final p in [...spacePicks.values, ...planIdeas.values]) {
      expect(appSymbols, contains(p.symbol), reason: p.label);
    }
    expect(appSymbols, contains(ownPlanSymbol));
    expect({
      for (final p in planIdeas.values) p.symbol,
    }, hasLength(planIdeas.length));
  });

  test('ids fit the wire and stay what they are', () {
    final id = RegExp(r'^[a-z0-9_]{1,16}$');
    for (final i in [
      ...spacePicks.keys,
      ...planIdeas.keys,
      for (final q in spaceQuestions) q.id,
    ]) {
      expect(i, matches(id));
    }
    // Numbers are given once, in order. A question that goes leaves its number
    // unused, and this list says so.
    expect(
      [for (final q in spaceQuestions) q.id],
      [for (var i = 1; i <= 47; i++) 'q${'$i'.padLeft(3, '0')}'],
    );
    expect(questionById('q001')!.text, 'What makes a slow morning good?');
    expect(
      questionById('q047')!.text,
      'What would you like to find in the post?',
    );
    expect(planIdeas.keys, isNot(contains(ownPlanIdea)));
  });

  test('plain words: no emoji, no dash that pauses, short enough to read', () {
    texts.forEach((id, text) {
      expect(text, matches(RegExp(r"^[A-Za-zé0-9 .,?']+$")), reason: id);
      expect(text.length, lessThanOrEqualTo(64), reason: id);
    });
  });
}
