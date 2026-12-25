/// Something the companion brings home. No value, rarity or set to complete.
class FoundThing {
  const FoundThing(this.id, this.name, this.line);

  final String id;
  final String name;

  /// Read when it is picked up from the shelf.
  final String line;
}

/// In the order they turn up. The order is fixed, so nothing here is a prize
/// or a gamble. Ids are stored, and name the picture in the garden art: never
/// rename one.
const List<FoundThing> foundThings = [
  FoundThing('pebble', 'Smooth pebble', 'Fits a palm. Warm if you hold it.'),
  FoundThing('acorn', 'Acorn', 'The cap comes off and goes back on.'),
  FoundThing('button', 'Blue button', 'Somebody has a coat with one spare.'),
  FoundThing('feather', 'Feather', 'Falls slowly every time.'),
  FoundThing('sea_glass', 'Sea glass', 'The sea took the edges off.'),
  FoundThing('tin_cup', 'Tin cup', 'Small dent. Still holds tea.'),
  FoundThing('brass_key', 'Brass key', 'Nobody knows what it opens.'),
  FoundThing('folded_map', 'Folded map', 'Most of it is a coffee ring.'),
  FoundThing('paper_boat', 'Paper boat', 'It has already been somewhere.'),
  FoundThing('lantern', 'Small lantern', 'A soft light for late evenings.'),
  FoundThing('wool_scarf', 'Wool scarf', 'Longer than it needs to be.'),
  FoundThing('wind_chime', 'Wind chime', 'Four notes, no particular order.'),
  FoundThing(
    'old_stamp',
    'Old stamp',
    'From a country with a different name now.',
  ),
  FoundThing('teapot', 'Teapot', 'Enough for two, or for one twice.'),
  FoundThing('nest', 'Bird’s nest', 'Empty. They made another one.'),
  FoundThing('star_chart', 'Star chart', 'Turn it until it matches the sky.'),
  FoundThing(
    'striped_sock',
    'Striped sock',
    'The other one is fine, wherever it is.',
  ),
  FoundThing('music_box', 'Music box', 'Eleven seconds, then you wind it.'),
  FoundThing('seed_packet', 'Seed packet', 'The label washed off. A surprise.'),
  FoundThing('snow_globe', 'Snow globe', 'It is always winter in there.'),
  FoundThing('compass', 'Compass', 'North is that way, more or less.'),
  FoundThing(
    'quilt_square',
    'Quilt square',
    'Eight fabrics, one of them a curtain.',
  ),
  FoundThing(
    'lighthouse_postcard',
    'Lighthouse postcard',
    '“Windy. Good chips.”',
  ),
  FoundThing('moon_stone', 'Moon stone', 'Pale until the light catches it.'),
];

final Map<String, FoundThing> foundThingsById = {
  for (final thing in foundThings) thing.id: thing,
};

/// Moments needed for the first [count] things: 1, 3, 6, 10, 15, 21, 28, 36,
/// then eight more each.
int momentsForThings(int count) => count <= 0
    ? 0
    : count <= 8
    ? count * (count + 1) ~/ 2
    : 36 + (count - 8) * 8;

/// How many things [moments] have earned, up to all of them.
int thingsForMoments(int moments) {
  var count = 0;
  while (count < foundThings.length && momentsForThings(count + 1) <= moments) {
    count++;
  }
  return count;
}
