// "About me": up to ten small things the tracking person writes down for their
// partner. All optional, and nothing is sent until something is typed. A partner
// without a connection can fill the same lines on their own phone, by asking.

/// One line. Only the id travels with the words, so never rename one.
enum AboutLine {
  comfortFood('Comfort food', 'Toast with too much butter', 'nutrition'),
  drink('Tea, coffee or something else', 'Strong tea, no sugar', 'warm_drink'),
  treat('A small treat', 'The good chocolate', 'cravings'),
  film('A film for a bad day', 'Anything with a dog in it', 'film_night'),
  music('Music that helps', 'The old playlist, not too loud', 'relax_sounds'),
  heatPad(
    'Where the heat pad lives',
    'Top shelf, behind the towels',
    'comfort',
  ),
  products('Things to buy', 'The green pack of pads, size 3', 'shopping_bag'),
  hardDay('On a hard day, please', 'Take dinner off my hands', 'care_other'),
  notThis('What not to do', 'Do not tell me to relax', 'not_that'),
  call('Who to call if you need help', 'My sister, she knows', 'phone_call');

  const AboutLine(this.label, this.example, this.symbol);
  final String label;

  /// Shown faintly in the empty field.
  final String example;

  /// An AppSymbol name.
  final String symbol;

  static const int maxLength = 80;

  static AboutLine? fromId(Object? id) {
    for (final line in values) {
      if (line.name == id) return line;
    }
    return null;
  }

  /// Reads `{id: words}`. What this version does not know, or what is empty, is
  /// left out.
  static Map<AboutLine, String> read(Object? json) => {
    if (json is Map)
      for (final line in values)
        if (json[line.name] case final String words
            when words.trim().isNotEmpty)
          line: clip(words),
  };

  static Map<String, String> write(Map<AboutLine, String> about) => {
    for (final line in values)
      if (about[line] case final words? when words.trim().isNotEmpty)
        line.name: clip(words),
  };

  static String clip(String words) {
    final text = words.trim();
    return text.length > maxLength ? text.substring(0, maxLength).trim() : text;
  }
}
