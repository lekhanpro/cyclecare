import '../../../core/theme/app_tones.dart';
import '../../../widgets/art/paper_art.dart';
import '../../education/article_sources.dart';
import '../../self_care/domain/comfort_tips.dart';
import 'partner_about.dart';
import 'partner_help.dart';

// Practical things a partner can offer, each with how to do it.
//
// Rules:
//  • Every offer starts with a question, in words somebody can say aloud, and
//    ends with how to take a no.
//  • Nothing is picked from a phase, and nothing says how somebody feels.
//  • What is a health statement has a source. The rest is courtesy and has none.

const _samaritansListening = ArticleSource(
  title: 'What to do if you think someone is struggling',
  publisher: 'Samaritans',
  url:
      'https://www.samaritans.org/how-we-can-help/if-youre-worried-about-someone-else/how-support-someone-youre-worried-about/what-do-if-you-think-someone-struggling/',
);

class PartnerOffer {
  const PartnerOffer({
    required this.id,
    required this.title,
    required this.line,
    required this.ask,
    required this.steps,
    required this.scene,
    required this.tone,
    this.idea,
    this.about = const [],
    this.forPain = false,
    this.sources = const [],
  });

  final String id;
  final String title;

  /// One short line under the title, where there is room for one.
  final String line;

  /// Said aloud, before anything else.
  final String ask;
  final List<String> steps;
  final ArtScene scene;
  final AppTone tone;

  /// The pick under "What helps me" this is about. Null for a general idea only.
  final HelpIdea? idea;

  /// The lines of "About me" worth reading first.
  final List<AboutLine> about;

  /// Offered for pain, so it says when pain needs more than this.
  final bool forPain;
  final List<ArticleSource> sources;
}

/// How to take a no. The same under every offer.
const String partnerOfferNo =
    'No is a fine answer, and so is “not now”. Say “all right” and mean it.';

const List<PartnerOffer> partnerOffers = [
  PartnerOffer(
    id: 'heat',
    idea: HelpIdea.heat,
    title: 'Bring a heat pad',
    line: 'Warm, wrapped, handed over',
    ask: 'Would some warmth help? Where would you like it?',
    steps: [
      'Take a heat pad, or fill a hot water bottle.',
      'Wrap it in a tea towel. Feel it on your own arm first: warm, never hot.',
      'Hand it over and let them place it. Tummy and lower back are the usual '
          'spots.',
      'Come back in a while and ask if it wants warming up.',
    ],
    scene: ArtScene.hotWaterBottle,
    tone: AppTone.rose,
    about: [AboutLine.heatPad],
    forPain: true,
    sources: [comfortSourceNhsPeriodPain],
  ),
  PartnerOffer(
    id: 'food',
    idea: HelpIdea.food,
    title: 'Make something easy to eat',
    line: 'Two choices, no fuss',
    ask: 'What could you eat right now?',
    steps: [
      'Offer two real choices. “Toast or soup?” is easier than “What do you '
          'want?”',
      'Bring it to them, with a glass of water.',
      'If nothing sounds good, leave something in reach and do not push.',
      'Wash up as well.',
    ],
    scene: ArtScene.bowl,
    tone: AppTone.honey,
    about: [AboutLine.comfortFood, AboutLine.drink, AboutLine.treat],
  ),
  PartnerOffer(
    id: 'chores',
    idea: HelpIdea.chores,
    title: 'Take over a chore',
    line: 'The whole job, start to finish',
    ask: 'I am doing one job tonight. Which one would help most?',
    steps: [
      'Take all of it: noticing, planning, doing and putting away.',
      'Look for things yourself before you ask where they are.',
      'Do it the way they like it done, if you know.',
      'If it went well, keep it. Tell them it is yours from now on.',
    ],
    scene: ArtScene.laundry,
    tone: AppTone.sage,
    about: [AboutLine.hardDay],
  ),
  PartnerOffer(
    id: 'company',
    idea: HelpIdea.company,
    title: 'Sit together',
    line: 'No plan, no phone',
    ask: 'Shall I sit with you, or would you rather be alone?',
    steps: [
      'Leave your phone in another room.',
      'Bring a blanket and something to drink.',
      'Talk, watch something, or say nothing. All three count.',
      'If they would rather be alone, say when you will look in again.',
    ],
    scene: ArtScene.sofa,
    tone: AppTone.blue,
    about: [AboutLine.film, AboutLine.drink],
  ),
  PartnerOffer(
    id: 'listen',
    idea: HelpIdea.listen,
    title: 'Listen for ten minutes',
    line: 'Without fixing anything',
    ask: 'Do you want me to listen, or to help fix it?',
    steps: [
      'Put your phone away and look at them.',
      'Let a pause be a pause.',
      'Say back what you heard, in a few words, to check you got it.',
      'Keep advice and your own stories for later, unless they ask.',
    ],
    scene: ArtScene.teaCup,
    tone: AppTone.peach,
    about: [AboutLine.notThis],
    sources: [_samaritansListening],
  ),
  PartnerOffer(
    id: 'rub',
    title: 'Give a gentle rub',
    line: 'Softer, firmer, stop',
    ask: 'Would a back or tummy rub feel good, or not today?',
    steps: [
      'Agree on three words first: “softer”, “firmer” and “stop”.',
      'Warm your hands. Over clothes is fine.',
      'Go slowly, with a flat hand, on the lower back or the tummy. Let them '
          'say where.',
      'Stop at the first “stop”. It needs no reason.',
    ],
    scene: ArtScene.sideRest,
    tone: AppTone.violet,
    forPain: true,
    sources: [comfortSourceNhsPeriodPain],
  ),
  PartnerOffer(
    id: 'rest',
    idea: HelpIdea.rest,
    title: 'Keep the evening quiet',
    line: 'You take the door and dinner',
    ask: 'Shall I make tonight a quiet one?',
    steps: [
      'Sort out dinner, and answer the door.',
      'Lights low, sound down.',
      'Move your own plans that can wait. Ask before you cancel theirs.',
      'Then let the evening be boring.',
    ],
    scene: ArtScene.book,
    tone: AppTone.teal,
    about: [AboutLine.film, AboutLine.music],
  ),
  PartnerOffer(
    id: 'sleep',
    idea: HelpIdea.sleep,
    title: 'Make an early night easy',
    line: 'Do the last jobs of the day',
    ask: 'Would an early night help?',
    steps: [
      'Do the last jobs yourself: dishes, lights, locking up.',
      'Make the bedroom cool and dark.',
      'Come to bed quietly, or sleep somewhere else if they would like that.',
      'Take the morning noise with you when you get up.',
    ],
    scene: ArtScene.moonHills,
    tone: AppTone.blue,
  ),
  PartnerOffer(
    id: 'space',
    idea: HelpIdea.space,
    title: 'Give them some space',
    line: 'And do something you like',
    ask: 'Would you like some time to yourself?',
    steps: [
      'Go out or take another room, and say when you are back.',
      'Do not check in by message, unless they write first.',
      'Do something you enjoy. Wanting quiet is not about you.',
      'Come back the way you left: calm, and at the time you said.',
    ],
    scene: ArtScene.sunWindow,
    tone: AppTone.honey,
  ),
  PartnerOffer(
    id: 'hug',
    idea: HelpIdea.hug,
    title: 'Offer a hug',
    line: 'And wait for the yes',
    ask: 'Would a hug feel good, or not right now?',
    steps: [
      'Wait for a yes.',
      'Let them choose how close and how long.',
      'Go gently. Breasts and tummies can be sore around a period.',
      'If it is a no, make tea instead.',
    ],
    scene: ArtScene.flower,
    tone: AppTone.magenta,
    sources: [
      ArticleSource(
        title: 'PMS (premenstrual syndrome)',
        publisher: 'NHS',
        url: 'https://www.nhs.uk/conditions/pre-menstrual-syndrome/',
      ),
    ],
  ),
  PartnerOffer(
    id: 'walk',
    idea: HelpIdea.walk,
    title: 'Go for a slow walk',
    line: 'Short, with somewhere to sit',
    ask: 'Would you like a short walk, as slow as you want?',
    steps: [
      'Pick a small loop with a bench on it.',
      'Bring water and something warm to put on.',
      'Let them set the pace, and the talking.',
      'Turn back the moment they say so.',
    ],
    scene: ArtScene.path,
    tone: AppTone.sage,
    sources: [comfortSourceNhsPeriodPain],
  ),
  PartnerOffer(
    id: 'stock',
    title: 'Stock the cupboard',
    line: 'Before anybody has to ask',
    ask: 'What do you like to have in the house?',
    steps: [
      'Write down the exact things: brand, colour of the pack, size.',
      'Buy what they use for bleeding, the painkiller they normally take, and '
          'one easy dinner.',
      'Put it where they look for it.',
      'Buy more before it runs out.',
    ],
    scene: ArtScene.notebook,
    tone: AppTone.clay,
    about: [AboutLine.products, AboutLine.treat],
  ),
];

PartnerOffer partnerOfferById(String id) =>
    partnerOffers.firstWhere((o) => o.id == id);

/// How to do what somebody picked under "What helps me". Every pick has one.
PartnerOffer partnerOfferFor(HelpIdea idea) =>
    partnerOffers.firstWhere((o) => o.idea == idea);

/// General ideas for any day, in the order of [partnerOffers]. Never about one
/// person, and the same whatever is shared.
const List<String> _generalIds = [
  'food',
  'chores',
  'company',
  'listen',
  'heat',
  'stock',
  'walk',
  'rub',
];

/// The first thing on Today.
///
/// Out of what they chose, one a day in turn; the others stay in sight below it.
/// Without a choice, a general idea, also one a day. Only the date decides:
/// nothing they logged does.
({PartnerOffer offer, bool chosen}) partnerOfferOfTheDay(
  List<HelpIdea> picks,
  DateTime today,
) {
  final day = DateTime.utc(
    today.year,
    today.month,
    today.day,
  ).difference(DateTime.utc(2026)).inDays;
  if (picks.isNotEmpty) {
    return (offer: partnerOfferFor(picks[day % picks.length]), chosen: true);
  }
  // The first four suit any day and need nothing in the house.
  return (offer: partnerOfferById(_generalIds[day % 4]), chosen: false);
}

/// General ideas to browse, without what is already on the page.
List<PartnerOffer> partnerGeneralOffers({Set<String> without = const {}}) => [
  for (final id in _generalIds)
    if (!without.contains(id)) partnerOfferById(id),
];
