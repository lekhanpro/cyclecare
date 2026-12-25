enum PregnancyListKind {
  todo('To-do list'),
  bagYou('For you'),
  bagBaby('For the baby'),
  bagPartner('For your birth partner'),
  preconception('Before you conceive');

  const PregnancyListKind(this.title);
  final String title;
}

/// A suggested line. Ids are stored, so never rename or reuse one.
class ListSuggestion {
  const ListSuggestion(this.id, this.text, {this.detail, this.trimester});

  final String id;
  final String text;
  final String? detail;
  final int? trimester;
}

class AddedListItem {
  const AddedListItem({
    required this.id,
    required this.kind,
    required this.text,
  });

  final String id;
  final PregnancyListKind kind;
  final String text;

  Map<String, Object?> toJson() => {'id': id, 'kind': kind.name, 'text': text};

  static AddedListItem? fromJson(Map<String, Object?> json) {
    final id = json['id'];
    final text = json['text'];
    final kind = PregnancyListKind.values
        .where((k) => k.name == json['kind'])
        .firstOrNull;
    if (id is! String || text is! String || kind == null) return null;
    return AddedListItem(id: id, kind: kind, text: text);
  }
}

/// Based on the NHS antenatal appointments, vitamins, movements and birth plan
/// pages (read December 2026). Timing differs by country and clinic, so each
/// line is a prompt to ask, not a schedule.
///
/// https://www.nhs.uk/pregnancy/your-pregnancy-care/your-antenatal-appointments/
/// https://www.nhs.uk/pregnancy/keeping-well/pregnancy-vitamins-and-supplements/
const List<ListSuggestion> pregnancyTodos = [
  ListSuggestion(
    'todo.book',
    'Book your first midwife or doctor visit',
    detail: 'In the UK this is usually between 8 and 12 weeks.',
    trimester: 1,
  ),
  ListSuggestion(
    'todo.folic',
    'Ask about folic acid',
    detail:
        'Usually 400 micrograms a day until 12 weeks. Some people need a '
        'higher dose on prescription.',
    trimester: 1,
  ),
  ListSuggestion(
    'todo.medicines',
    'Check your medicines with a doctor or pharmacist',
    detail: 'Do not stop a prescribed medicine before you have asked.',
    trimester: 1,
  ),
  ListSuggestion(
    'todo.datingScan',
    'Ask about a dating scan and screening tests',
    detail: 'Often between 11 and 14 weeks. Screening is your choice.',
    trimester: 1,
  ),
  ListSuggestion(
    'todo.midScan',
    'Check your mid-pregnancy scan is booked',
    detail: 'Often between 18 and 21 weeks.',
    trimester: 2,
  ),
  ListSuggestion(
    'todo.vaccines',
    'Ask which vaccines are offered in pregnancy',
    trimester: 2,
  ),
  ListSuggestion(
    'todo.glucose',
    'Ask if you need a glucose test',
    detail:
        'Often between 24 and 28 weeks, if you have a higher chance of '
        'gestational diabetes.',
    trimester: 2,
  ),
  ListSuggestion(
    'todo.work',
    'Find out about leave and rights at work',
    trimester: 2,
  ),
  ListSuggestion(
    'todo.preferences',
    'Write down your birth preferences',
    detail: 'There is a page for this below.',
    trimester: 3,
  ),
  ListSuggestion(
    'todo.phone',
    'Save your maternity unit number',
    detail: 'You can keep it on the "When to get help" page.',
    trimester: 3,
  ),
  ListSuggestion(
    'todo.bag',
    'Pack your hospital bag',
    detail: 'Most people have it ready a few weeks before the due date.',
    trimester: 3,
  ),
  ListSuggestion(
    'todo.travel',
    'Plan how you will get there, day or night',
    trimester: 3,
  ),
  ListSuggestion(
    'todo.carSeat',
    'Fit a car seat if you will travel home by car',
    trimester: 3,
  ),
  ListSuggestion(
    'todo.after',
    'Plan some help for the first weeks',
    detail: 'Meals, washing, and someone to talk to.',
    trimester: 3,
  ),
];

/// NHS Best Start in Life hospital bag checklist, 2025.
/// https://assets.nhs.uk/campaigns-cms-prod/documents/Hospital_bag_checklist-Best_Start_in_Life_NHS.pdf
const Map<PregnancyListKind, List<ListSuggestion>> hospitalBag = {
  PregnancyListKind.bagYou: [
    ListSuggestion('bag.notes', 'Birth preferences and hospital notes'),
    ListSuggestion('bag.medicines', 'Any medicines you take'),
    ListSuggestion('bag.labour', 'Loose, comfortable clothes for labour'),
    ListSuggestion('bag.gown', 'Dressing gown, slippers and socks'),
    ListSuggestion(
      'bag.night',
      'Nightwear, front-opening if you will breastfeed',
    ),
    ListSuggestion('bag.clothes', 'Three changes of comfortable clothes'),
    ListSuggestion('bag.underwear', 'Five or six pairs of underwear'),
    ListSuggestion('bag.bras', 'Two or three bras and breast pads'),
    ListSuggestion('bag.pads', 'Two packs of maternity pads'),
    ListSuggestion('bag.wash', 'Toiletries and a towel'),
    ListSuggestion('bag.snacks', 'Snacks, drinks and a water bottle'),
    ListSuggestion('bag.phone', 'Phone and a long charging cable'),
    ListSuggestion('bag.glasses', 'Glasses or contact lenses'),
  ],
  PregnancyListKind.bagBaby: [
    ListSuggestion('bag.vests', 'Bodysuits, vests and sleepsuits'),
    ListSuggestion('bag.hat', 'Hat, scratch mittens and socks'),
    ListSuggestion('bag.home', 'An outfit for going home'),
    ListSuggestion('bag.nappies', 'Nappies, and cotton wool or wipes'),
    ListSuggestion('bag.muslins', 'Muslin squares'),
    ListSuggestion('bag.blanket', 'Blanket or shawl'),
    ListSuggestion('bag.seat', 'Car seat'),
  ],
  PregnancyListKind.bagPartner: [
    ListSuggestion('bag.pClothes', 'A change of clothes'),
    ListSuggestion('bag.pWash', 'Toothbrush, toothpaste and deodorant'),
    ListSuggestion('bag.pPhone', 'Phone and charger'),
    ListSuggestion('bag.pSnacks', 'Snacks and drinks'),
    ListSuggestion('bag.pMedicines', 'Any medicines they take'),
    ListSuggestion('bag.pChange', 'Money for parking and machines'),
  ],
};

/// Topics from the NHS birth plan page.
/// https://www.nhs.uk/pregnancy/labour-and-birth/preparing-for-the-birth/how-to-make-a-birth-plan/
const List<ListSuggestion> birthPreferenceTopics = [
  ListSuggestion('pref.place', 'Where I would like to give birth'),
  ListSuggestion('pref.people', 'Who I want with me'),
  ListSuggestion('pref.moving', 'Moving around, positions and equipment'),
  ListSuggestion('pref.pain', 'Pain relief'),
  ListSuggestion('pref.pool', 'Using a birthing pool'),
  ListSuggestion('pref.assisted', 'If I need an assisted or caesarean birth'),
  ListSuggestion('pref.students', 'Students or trainees in the room'),
  ListSuggestion('pref.skin', 'Skin to skin and cutting the cord'),
  ListSuggestion('pref.feeding', 'Feeding my baby'),
  ListSuggestion('pref.vitaminK', 'Vitamin K for my baby'),
  ListSuggestion(
    'pref.other',
    'Anything else, including faith or access needs',
  ),
];

/// Suggested questions, by completed week.
List<String> questionsForWeek(int week) => switch (week) {
  < 14 => const [
    'Which tests and scans am I offered, and when?',
    'Do I need a higher dose of folic acid?',
    'Are my medicines safe to continue?',
    'Who do I call out of hours?',
  ],
  < 28 => const [
    'What did my last results show?',
    'Do I need a glucose test?',
    'When should I expect to feel my baby move?',
    'Which vaccines are offered?',
  ],
  _ => const [
    'What position is my baby in?',
    'When should I call, and on which number?',
    'What are my options for pain relief?',
    'What happens if I go past my due date?',
  ],
};
