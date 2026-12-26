import '../domain/together_card.dart';

// The five decks of Cards for two. Every card is ours, written for two people in
// one room, whoever they are: together for a week or for thirty years, living
// apart, tired, or having a hard time. The rules are in
// docs/architecture/together-brief.md and a test reads every line against them.
//
// An id is kept for ever: it is how a kept card and a deck in progress are stored.
// Change the words freely, never the id, and never use an id again.

/// Easy start.
const List<DeckCard> easyCards = [
  DeckCard(
    'easy/best-bite',
    'What is the best thing you ate this week? Take me through it slowly.',
  ),
  DeckCard(
    'easy/one-sound',
    'You may switch off one sound for ever. Which one goes?',
  ),
  DeckCard(
    'easy/visitor-from-space',
    'Which of your habits would look odd to a visitor from space?',
  ),
  DeckCard(
    'easy/useless-knowledge',
    'What is the most useless thing you know by heart?',
  ),
  DeckCard(
    'easy/object-with-a-story',
    'Look around you. Which thing in sight has the best story?',
  ),
  DeckCard(
    'easy/chat-show',
    'You get your own chat show. What is it called, and who is on first?',
  ),
  DeckCard(
    'easy/good-word',
    'Which word do you simply like saying? Say it three times.',
  ),
  DeckCard(
    'easy/secret-toast',
    'What would you put on toast if nobody could ever find out?',
  ),
  DeckCard('easy/soup-opinion', 'What is your strongest opinion about soup?'),
  DeckCard('easy/title-of-today', 'If today had a title, what would it be?'),
  DeckCard(
    'easy/every-word',
    'Which song do you know every word of, and wish you did not?',
  ),
  DeckCard('easy/quietly-good', 'What are you quietly rather good at?'),
  DeckCard('easy/big-light', 'Big light or small lamps? Make your case.'),
  DeckCard('easy/terrible-job', 'Which job would you be wonderfully bad at?'),
  DeckCard('easy/more-of', 'What could today have done with more of?'),
  DeckCard(
    'easy/animal-skill',
    'You may borrow one skill from an animal, for one day. What do you do first?',
  ),
  DeckCard(
    'easy/small-lift',
    'What is the smallest thing that can turn your day around?',
  ),
  DeckCard(
    'easy/kettle',
    'Do your best impression of a kettle. Then we vote on whose was boiling.',
  ),
  DeckCard(
    'easy/locked-in',
    'Locked in for a night: a library, a museum or a bakery?',
  ),
  DeckCard(
    'easy/helpless',
    'What last made you laugh until it became a problem?',
  ),
  DeckCard(
    'easy/any-kitchen',
    'Any kitchen in the world will deliver here tonight. What are we having?',
  ),
  DeckCard('easy/fine-chore', 'Which chore do you not actually mind?'),
  DeckCard(
    'easy/not-fine',
    'How are you, in one word? "Fine" and "tired" are taken.',
  ),
  DeckCard(
    'easy/again-tonight',
    'Which film could you watch again tonight without complaint?',
  ),
  DeckCard('easy/packed-never-used', 'What do you always pack and never use?'),
  DeckCard(
    'easy/missing-candle',
    'Which smell ought to be a candle and is not?',
  ),
  DeckCard(
    'easy/quietly-dropped',
    'What were you completely sure of at fifteen and have quietly dropped?',
  ),
  DeckCard(
    'easy/first-rule',
    'You run a small country. What is the first rule?',
  ),
  DeckCard(
    'easy/socks-indoors',
    'Socks indoors: yes, no, or only certain socks?',
  ),
  DeckCard(
    'easy/found-treasure',
    'What is the best thing you ever found by accident?',
  ),
  DeckCard(
    'easy/cast-this-week',
    'This week becomes a film. Who plays you, and who plays me?',
  ),
  DeckCard(
    'easy/very-small-hope',
    'What are you looking forward to, even if it is very small?',
  ),
];

/// Remember when.
const List<DeckCard> rememberCards = [
  DeckCard(
    'remember/five-minutes',
    'What did you think of me in the first five minutes?',
  ),
  DeckCard(
    'remember/first-outfit',
    'What was I wearing when we first met? A guess will do.',
  ),
  DeckCard(
    'remember/looking-forward',
    'When did you first notice you were looking forward to seeing me?',
  ),
  DeckCard(
    'remember/same-again',
    'Which meal of ours would you order again, exactly the same?',
  ),
  DeckCard(
    'remember/first-laugh',
    'What is the first thing we ever laughed about?',
  ),
  DeckCard(
    'remember/surprise',
    'What was the first thing you found out about me that surprised you?',
  ),
  DeckCard(
    'remember/getting-there',
    'When was getting there better than arriving? A trip to the shops counts.',
  ),
  DeckCard(
    'remember/play-it-again',
    'Which day of ours would you play again from the start?',
  ),
  DeckCard(
    'remember/told-a-friend',
    'What did you tell a friend about me, early on?',
  ),
  DeckCard(
    'remember/better-for-it',
    'When did a plan of ours fall apart and turn out better?',
  ),
  DeckCard(
    'remember/straight-back',
    'Which song takes you straight back to a time with me?',
  ),
  DeckCard(
    'remember/weather-then',
    'Tell me about a day with me by its weather.',
  ),
  DeckCard(
    'remember/still-think',
    'What did I say once that you still think about and like?',
  ),
  DeckCard(
    'remember/never-taken',
    'Which photo of us was never taken, and should have been?',
  ),
  DeckCard(
    'remember/gloriously-unimportant',
    'What have we disagreed about that was gloriously unimportant?',
  ),
  DeckCard(
    'remember/first-message',
    'What do you remember of our first messages?',
  ),
  DeckCard(
    'remember/got-lost',
    'When were we properly lost? If never, where would we be?',
  ),
  DeckCard(
    'remember/hid-the-nerves',
    'When were you nervous around me and hid it well?',
  ),
  DeckCard(
    'remember/a-bit-ours',
    'Which place feels a little bit ours, even if we only went once?',
  ),
  DeckCard(
    'remember/wrong-about-me',
    'What did you get wrong about me at first?',
  ),
  DeckCard(
    'remember/standing-up',
    'What is the best thing we have eaten standing up?',
  ),
  DeckCard(
    'remember/accidental-habit',
    'Which habit of ours started by accident?',
  ),
  DeckCard(
    'remember/not-meaning-to',
    'When did I last make you laugh without meaning to?',
  ),
  DeckCard(
    'remember/across-a-room',
    'Think of a time you saw me across a room. What did you notice?',
  ),
  DeckCard(
    'remember/before-we-met',
    'Tell me a story from before we met that I have not heard. One minute, no warming up.',
  ),
  DeckCard(
    'remember/one-hour',
    'Choose an hour from before we knew each other. Let me stand in it with you.',
  ),
  DeckCard(
    'remember/thinking-place',
    'Where was your thinking place when you were young?',
  ),
  DeckCard(
    'remember/first-street',
    'Walk me down the first street you remember. What is on the left?',
  ),
  DeckCard(
    'remember/again-this-week',
    'What did we do once that we could do again this week?',
  ),
  DeckCard(
    'remember/exactly-right',
    'Which present, from anybody, got you exactly right?',
  ),
  DeckCard(
    'remember/at-ease',
    'When were you last completely at ease with me? What was playing, or cooking, or raining?',
  ),
  DeckCard(
    'remember/in-a-frame',
    'What is the smallest moment with me you would put in a frame?',
  ),
];

/// What if.
const List<DeckCard> whatIfCards = [
  DeckCard(
    'what-if/no-phones',
    'Tomorrow is free and the phones stay off. Where do we start?',
  ),
  DeckCard(
    'what-if/swap-lives',
    'We swap lives for a day. What should I be warned about?',
  ),
  DeckCard(
    'what-if/tiny-cafe',
    'We open a tiny café. What is on the menu, and who is kept away from the coffee machine?',
  ),
  DeckCard(
    'what-if/strangers-next-door',
    'We wake up as neighbours who have never met. How do you get my attention?',
  ),
  DeckCard(
    'what-if/power-cut',
    'The lights go out until morning. Talk me through our evening.',
  ),
  DeckCard(
    'what-if/dinner-from-a-book',
    'Someone from a book is coming to dinner. Who is it, and what do we cook?',
  ),
  DeckCard(
    'what-if/museum-week',
    'We have to live in a museum for a week. Which one, and where do we sleep?',
  ),
  DeckCard(
    'what-if/film-crew',
    'A film crew follows us all day tomorrow. What do they find most interesting?',
  ),
  DeckCard(
    'what-if/pause-the-world',
    'The world is on pause for one afternoon, except for us. What now?',
  ),
  DeckCard(
    'what-if/our-band',
    'We are a band. What is the name, what is the sound, and who is late to rehearsal?',
  ),
  DeckCard(
    'what-if/next-train',
    'We get on the next train, whichever it is. What do you pack in four minutes?',
  ),
  DeckCard(
    'what-if/forecast',
    'Give me the weather forecast for your week. Include any sudden gusts.',
  ),
  DeckCard(
    'what-if/pigeon-reviews',
    'The pigeons may leave a review of us. What does it say?',
  ),
  DeckCard(
    'what-if/as-a-pair',
    'We have to enter a competition as a pair. Which one gives us a chance?',
  ),
  DeckCard(
    'what-if/only-questions',
    'For two minutes we may only speak in questions. Shall we start?',
  ),
  DeckCard(
    'what-if/new-door',
    'There is a door in the wall that was not there yesterday. Who opens it?',
  ),
  DeckCard(
    'what-if/new-holiday',
    'You may add one public holiday. What does everyone do on it?',
  ),
  DeckCard(
    'what-if/market-stall',
    'We have a market stall. What do we sell, and what is our terrible slogan?',
  ),
  DeckCard(
    'what-if/call-from-now',
    'You can ring yourself ten years ago, for one minute. What do you say first?',
  ),
  DeckCard(
    'what-if/hidden-treasure',
    'We must hide a treasure within a mile of here. Where does it go?',
  ),
  DeckCard(
    'what-if/overnight-skill',
    'By morning we can both do one new thing. What is it?',
  ),
  DeckCard(
    'what-if/detectives',
    'We are detectives. Who has the hunches, and who has the sandwiches?',
  ),
  DeckCard(
    'what-if/borrow-a-building',
    'We may borrow any building for one night. Which, and what for?',
  ),
  DeckCard(
    'what-if/one-colour',
    'Every meal has to be one colour for a week. Which day goes wrong first?',
  ),
  DeckCard(
    'what-if/our-boat',
    'We have a boat. Name it. Then be honest about who should steer.',
  ),
  DeckCard(
    'what-if/explain-earth',
    'You may send one smell, one sound and one taste into space to explain Earth.',
  ),
  DeckCard(
    'what-if/the-statue',
    'There is a statue of us in the square. What are we doing?',
  ),
  DeckCard(
    'what-if/same-day-twice',
    'Today happens again tomorrow. What do you keep, and what do you do differently?',
  ),
  DeckCard(
    'what-if/invisible-hour',
    'We are invisible for one hour. Remember we have to live with ourselves afterwards.',
  ),
  DeckCard(
    'what-if/only-notes',
    'We may only talk by written note until noon. What does your first one say?',
  ),
  DeckCard(
    'what-if/lighthouse-keys',
    'Somebody hands us the keys to a lighthouse for a month. Yes or no? Go on.',
  ),
  DeckCard(
    'what-if/talking-pet',
    'Whatever animal is nearest can talk tonight. What does it know about us?',
  ),
];

/// Closer.
const List<DeckCard> closerCards = [
  DeckCard(
    'closer/looked-after',
    'When did you last feel really looked after?',
  ),
  DeckCard('closer/hard-to-ask', 'What is hard to ask me for?'),
  DeckCard(
    'closer/when-quiet',
    'When you go quiet, what would you like me to do?',
  ),
  DeckCard('closer/what-calms', 'What do I do that calms you?'),
  DeckCard(
    'closer/carrying',
    'What are you carrying this week that I may not have noticed?',
  ),
  DeckCard(
    'closer/tired-day',
    'On a tired day, what do you want more of, and what less?',
  ),
  DeckCard(
    'closer/say-it-out-loud',
    'What are you proud of and rarely say out loud?',
  ),
  DeckCard('closer/most-yourself', 'Where do you feel most like yourself?'),
  DeckCard(
    'closer/ask-me-more',
    'What do you wish people asked you more often?',
  ),
  DeckCard(
    'closer/comfort',
    'How do you like to be comforted? And how do you not?',
  ),
  DeckCard(
    'closer/ordinary-day',
    'Describe a good ordinary day with me. Leave the exciting parts out.',
  ),
  DeckCard(
    'closer/still-learning',
    'What are you still finding out about yourself?',
  ),
  DeckCard('closer/never-change', 'What do you hope I never change?'),
  DeckCard(
    'closer/no-words',
    'When do you feel close to me without either of us saying anything?',
  ),
  DeckCard(
    'closer/smaller-aloud',
    'Which worry gets smaller once it is said? You can say it here.',
  ),
  DeckCard(
    'closer/taught-by-accident',
    'Who showed you what love looks like, without meaning to?',
  ),
  DeckCard(
    'closer/on-your-side',
    'What would you like to be better at, with me on your side?',
  ),
  DeckCard(
    'closer/changed-mind',
    'What have you changed your mind about lately?',
  ),
  DeckCard('closer/feel-trusted', 'What makes you feel trusted?'),
  DeckCard(
    'closer/hard-to-receive',
    'Which is hardest for you to accept: help, praise, presents or quiet?',
  ),
  DeckCard(
    'closer/know-better',
    'Which part of your life would you like me to know better?',
  ),
  DeckCard('closer/missing-someone', 'What do you do when you miss someone?'),
  DeckCard('closer/more-slowly', 'What would you like us to do more slowly?'),
  DeckCard(
    'closer/tell-me-anyway',
    'What do you hope I know without being told? Tell me anyway.',
  ),
  DeckCard('closer/feel-brave', 'When do you feel brave?'),
  DeckCard(
    'closer/small-promise',
    'What small promise would you like to make to yourself this month?',
  ),
  DeckCard(
    'closer/kinds-of-silence',
    'Which kind of silence do you like, and which kind do you not?',
  ),
  DeckCard(
    'closer/keep-asking',
    'Which question do you hope I never stop asking you?',
  ),
  DeckCard(
    'closer/home',
    'What does home mean to you, if it is not a building?',
  ),
  DeckCard('closer/really-rested', 'What would help you feel properly rested?'),
  DeckCard(
    'closer/kind-to-yourself',
    'What is one kind thing you could say to yourself tonight? Say it aloud.',
  ),
  DeckCard(
    'closer/take-one-worry',
    'If you could carry one of my worries for a day, which would you pick?',
  ),
  DeckCard(
    'closer/when-it-is-hard',
    'What do we do well when things are difficult?',
  ),
];

/// Thank you.
const List<DeckCard> thanksCards = [
  DeckCard(
    'thanks/easier-day',
    'Which small thing I do makes your day easier?',
  ),
  DeckCard(
    'thanks/very-specific',
    'Thank me for one thing from this week. Be very specific.',
  ),
  DeckCard(
    'thanks/noticed',
    'What have I done lately that you noticed and did not mention?',
  ),
  DeckCard(
    'thanks/boring-thing',
    'Thank me for something I probably think is boring.',
  ),
  DeckCard(
    'thanks/by-being-there',
    'When did I make something easier just by being there?',
  ),
  DeckCard(
    'thanks/helped-to-hear',
    'What did I say that helped, even if I have forgotten it?',
  ),
  DeckCard(
    'thanks/meal-or-cup',
    'Thank me for one meal, cup or snack. Why that one?',
  ),
  DeckCard(
    'thanks/with-others',
    'What do I do for other people that you like to see?',
  ),
  DeckCard(
    'thanks/stubborn',
    'Which of my stubborn habits are you, honestly, a bit grateful for?',
  ),
  DeckCard(
    'thanks/no-lesson',
    'What did you pick up from me without a lesson?',
  ),
  DeckCard(
    'thanks/from-today',
    'Thank each other for something from today. Tiny is fine.',
  ),
  DeckCard(
    'thanks/someone-else',
    'Who else has been good to us lately? Send them one line, now.',
  ),
  DeckCard('thanks/waited', 'When did I wait for you, and did it kindly?'),
  DeckCard(
    'thanks/remembered',
    'What did I remember that you were glad I remembered?',
  ),
  DeckCard(
    'thanks/finish-this',
    'Finish this: "You may not know it, but it helped when you..."',
  ),
  DeckCard('thanks/into-a-room', 'What do I bring into a room?'),
  DeckCard('thanks/did-not-do', 'Thank me for something I did not do.'),
  DeckCard('thanks/good-joke', 'Which of my jokes has truly earned its place?'),
  DeckCard('thanks/on-my-side', 'When did you feel I was on your side?'),
  DeckCard(
    'thanks/nobody-claps',
    'What do I do every week that nobody claps for? Clap now.',
  ),
  DeckCard(
    'thanks/three-words',
    'Thank me in exactly three words. Then three different ones.',
  ),
  DeckCard(
    'thanks/small-hand',
    'Which good thing in your life did I have a small hand in?',
  ),
  DeckCard(
    'thanks/yourself-first',
    'Thank yourself for something first. Then me.',
  ),
  DeckCard(
    'thanks/still-in-use',
    'What did I make, mend or find that you still use?',
  ),
  DeckCard(
    'thanks/right-time',
    'Which message from me arrived at just the right time?',
  ),
  DeckCard(
    'thanks/hearing-from-me',
    'What is it like to see me, or hear from me, at the end of a long day?',
  ),
  DeckCard(
    'thanks/liked-the-question',
    'Which of my questions did you like being asked?',
  ),
  DeckCard(
    'thanks/never-gave-back',
    'What have you borrowed from me and never given back? A phrase counts.',
  ),
  DeckCard(
    'thanks/ordinary-moment',
    'Pick an ordinary moment from this week. Thank me for being in it.',
  ),
  DeckCard('thanks/more-gently', 'What do I do more gently than most people?'),
  DeckCard(
    'thanks/ten-seconds',
    'Look at me for ten seconds. Then say the first thank you that comes.',
  ),
  DeckCard(
    'thanks/tomorrow',
    'What will you probably want to thank me for tomorrow? No pressure on me at all.',
  ),
];
