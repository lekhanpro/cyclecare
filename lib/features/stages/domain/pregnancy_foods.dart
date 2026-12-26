// Foods to avoid or take care with in pregnancy, as a searchable list.
//
// Our own words from:
//  NHS  Foods to avoid in pregnancy (read December 2026).
//  FDA  Advice about eating fish (FDA and EPA, 2021); Food safety for
//       pregnant women (FDA).
//  ACOG Nutrition during pregnancy (patient FAQ).
// Where advice differs between countries, both are given with their source.

enum FoodAdvice {
  avoid('Avoid'),
  limit('Limit'),
  careful('Fine if prepared carefully');

  const FoodAdvice(this.label);
  final String label;
}

enum FoodSource {
  nhs('NHS', 'https://www.nhs.uk/pregnancy/keeping-well/foods-to-avoid/'),
  fdaFish(
    'FDA and EPA',
    'https://www.fda.gov/food/consumers/advice-about-eating-fish',
  ),
  fda(
    'FDA',
    'https://www.fda.gov/food/people-risk-foodborne-illness/food-safety-pregnant-women-and-their-unborn-babies',
  ),
  acog(
    'ACOG',
    'https://www.acog.org/womens-health/faqs/nutrition-during-pregnancy',
  );

  const FoodSource(this.label, this.url);
  final String label;
  final String url;
}

class FoodItem {
  const FoodItem({
    required this.name,
    required this.advice,
    required this.why,
    required this.sources,
    this.instead,
    this.also = const [],
  });

  final String name;
  final FoodAdvice advice;
  final String why;

  /// What is fine, or how to make it fine.
  final String? instead;

  /// Other names people search for.
  final List<String> also;
  final List<FoodSource> sources;

  bool matches(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return [
      name,
      why,
      instead ?? '',
      ...also,
    ].any((text) => text.toLowerCase().contains(q));
  }
}

/// Every item whose words contain [query], in the order of [pregnancyFoods].
List<FoodItem> searchFoods(String query) => [
  for (final f in pregnancyFoods)
    if (f.matches(query)) f,
];

const List<FoodItem> pregnancyFoods = [
  FoodItem(
    name: 'Unpasteurised milk and dairy',
    advice: FoodAdvice.avoid,
    why: 'Can carry listeria, which can harm a baby.',
    instead: 'Pasteurised milk, yoghurt, cream and ice cream are fine.',
    also: ['raw milk', 'goat milk', 'sheep milk', 'yogurt', 'paneer', 'cream'],
    sources: [FoodSource.nhs, FoodSource.fda],
  ),
  FoodItem(
    name: 'Soft mould-ripened and soft blue cheese',
    advice: FoodAdvice.careful,
    why: 'Can carry listeria.',
    instead:
        'Cook it until steaming hot. Pasteurised hard cheeses and most '
        'pasteurised soft cheeses, such as mozzarella, feta and cottage '
        'cheese, are fine.',
    also: [
      'brie',
      'camembert',
      'chevre',
      'gorgonzola',
      'roquefort',
      'danish blue',
    ],
    sources: [FoodSource.nhs],
  ),
  FoodItem(
    name: 'Raw or undercooked meat',
    advice: FoodAdvice.avoid,
    why: 'A small chance of toxoplasmosis.',
    instead: 'Cook it until there is no pink or blood left.',
    also: ['rare steak', 'beef', 'pork', 'lamb', 'chicken', 'poultry'],
    sources: [FoodSource.nhs],
  ),
  FoodItem(
    name: 'Liver and liver products',
    advice: FoodAdvice.avoid,
    why: 'Very high in vitamin A, which can harm a baby.',
    also: ['liver sausage', 'haggis'],
    sources: [FoodSource.nhs],
  ),
  FoodItem(
    name: 'Supplements with vitamin A, and fish liver oil',
    advice: FoodAdvice.avoid,
    why: 'Too much vitamin A can harm a baby.',
    instead: 'Ask a pharmacist for a pregnancy vitamin.',
    also: ['cod liver oil', 'retinol', 'multivitamin'],
    sources: [FoodSource.nhs],
  ),
  FoodItem(
    name: 'Game shot with lead',
    advice: FoodAdvice.avoid,
    why: 'May contain lead.',
    also: ['goose', 'partridge', 'pheasant', 'venison'],
    sources: [FoodSource.nhs],
  ),
  FoodItem(
    name: 'Cold cured meats',
    advice: FoodAdvice.careful,
    why: 'Can carry listeria or toxoplasmosis.',
    instead: 'Cook until steaming hot.',
    also: ['salami', 'pepperoni', 'chorizo', 'prosciutto', 'parma ham'],
    sources: [FoodSource.nhs],
  ),
  FoodItem(
    name: 'Deli meats and hot dogs',
    advice: FoodAdvice.careful,
    why: 'Can carry listeria.',
    instead:
        'In the US, heat them until steaming hot. In the UK, keep cold cooked '
        'meats chilled and eat them before the use-by date.',
    also: ['ham', 'luncheon meat', 'cold cuts', 'sausages'],
    sources: [FoodSource.fda, FoodSource.nhs],
  ),
  FoodItem(
    name: 'Pâté and meat spreads',
    advice: FoodAdvice.careful,
    why: 'Can carry listeria.',
    instead:
        'NHS: keep meat or vegetable pâté chilled and eat it before the '
        'use-by date. FDA: choose shelf-stable or canned, not refrigerated.',
    also: ['pate', 'meat spread'],
    sources: [FoodSource.nhs, FoodSource.fda],
  ),
  FoodItem(
    name: 'Raw or runny eggs',
    advice: FoodAdvice.careful,
    why: 'Can carry salmonella.',
    instead:
        'UK: hen eggs with the British Lion stamp are fine raw or runny. '
        'Elsewhere, cook eggs until the yolk is firm or use pasteurised eggs. '
        'Duck, goose and quail eggs should always be cooked through.',
    also: ['mayonnaise', 'mousse', 'egg', 'duck egg', 'quail egg'],
    sources: [FoodSource.nhs, FoodSource.fda],
  ),
  FoodItem(
    name: 'Raw fish and raw shellfish',
    advice: FoodAdvice.avoid,
    why: 'Can carry listeria and other germs, even after freezing.',
    instead: 'Sushi made with cooked fish or shellfish is fine.',
    also: ['sushi', 'sashimi', 'oysters', 'ceviche', 'prawns', 'shrimp'],
    sources: [FoodSource.nhs, FoodSource.fda],
  ),
  FoodItem(
    name: 'Cold-smoked fish and cold cooked prawns',
    advice: FoodAdvice.careful,
    why: 'Can carry listeria.',
    instead: 'Cook until steaming hot.',
    also: ['smoked salmon', 'lox', 'gravlax'],
    sources: [FoodSource.nhs, FoodSource.fda],
  ),
  FoodItem(
    name: 'Fish high in mercury',
    advice: FoodAdvice.avoid,
    why: 'Mercury can harm a baby’s nervous system.',
    instead:
        'Many fish are good to eat. The FDA and EPA list best choices, such '
        'as salmon, sardines and cod.',
    also: [
      'shark',
      'swordfish',
      'marlin',
      'king mackerel',
      'tilefish',
      'bigeye tuna',
      'orange roughy',
    ],
    sources: [FoodSource.nhs, FoodSource.fdaFish],
  ),
  FoodItem(
    name: 'Tuna',
    advice: FoodAdvice.limit,
    why: 'Contains some mercury.',
    instead: 'NHS: no more than 4 cans or 2 steaks a week.',
    also: ['canned tuna', 'tuna steak'],
    sources: [FoodSource.nhs, FoodSource.fdaFish],
  ),
  FoodItem(
    name: 'Oily fish',
    advice: FoodAdvice.limit,
    why: 'Good for you, but holds pollutants.',
    instead: 'NHS: no more than 2 portions a week.',
    also: ['salmon', 'trout', 'mackerel', 'sardines', 'herring'],
    sources: [FoodSource.nhs],
  ),
  FoodItem(
    name: 'Alcohol',
    advice: FoodAdvice.avoid,
    why: 'No amount is known to be safe in pregnancy.',
    also: ['wine', 'beer', 'spirits', 'drinking'],
    sources: [FoodSource.nhs, FoodSource.acog],
  ),
  FoodItem(
    name: 'Caffeine',
    advice: FoodAdvice.limit,
    why: 'A lot is linked with miscarriage and stillbirth.',
    instead:
        'Under 200 mg a day. A mug of instant coffee has about 100 mg, a mug '
        'of tea about 75 mg.',
    also: ['coffee', 'tea', 'cola', 'energy drink', 'chocolate'],
    sources: [FoodSource.nhs, FoodSource.acog],
  ),
  FoodItem(
    name: 'Herbal teas',
    advice: FoodAdvice.limit,
    why: 'Little is known about them in pregnancy.',
    instead:
        'NHS: no more than 4 cups a day, and avoid teas with liquorice root.',
    also: ['peppermint', 'chamomile', 'liquorice', 'licorice'],
    sources: [FoodSource.nhs],
  ),
  FoodItem(
    name: 'Raw sprouts',
    advice: FoodAdvice.careful,
    why: 'Can carry germs such as E. coli and salmonella.',
    instead: 'Cook them thoroughly.',
    also: ['bean sprouts', 'alfalfa', 'mung'],
    sources: [FoodSource.fda],
  ),
  FoodItem(
    name: 'Unpasteurised juice',
    advice: FoodAdvice.avoid,
    why: 'Can carry germs.',
    instead: 'Choose pasteurised juice.',
    also: ['fresh juice', 'cider'],
    sources: [FoodSource.fda],
  ),
  FoodItem(
    name: 'Unwashed fruit, salad and vegetables',
    advice: FoodAdvice.careful,
    why: 'Soil can carry toxoplasmosis.',
    instead: 'Wash them well.',
    also: ['salad', 'fruit', 'vegetables'],
    sources: [FoodSource.nhs],
  ),
  FoodItem(
    name: 'Ready-made sandwiches, salads and cut fruit',
    advice: FoodAdvice.careful,
    why: 'Can carry listeria if kept warm.',
    instead: 'Keep chilled and eat before the use-by date.',
    also: ['melon', 'sandwich', 'prepacked'],
    sources: [FoodSource.nhs],
  ),
  FoodItem(
    name: 'Enoki mushrooms',
    advice: FoodAdvice.careful,
    why: 'Can carry listeria.',
    instead: 'Cook thoroughly.',
    also: ['mushroom'],
    sources: [FoodSource.nhs],
  ),
];

const String foodsUnwell =
    'If you ate something on this list and feel unwell, or are being sick or '
    'have diarrhoea for more than 2 days, call your midwife or doctor.';
