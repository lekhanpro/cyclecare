// ─────────────────────────────────────────────────────────────────────────────
// What somebody wears during a period, and how long it may stay
//
// Sources for the hours:
//  • Tampons: FDA "Facts on tampons" and CDC "Healthy Habits: Menstrual
//    Hygiene": change every 4 to 8 hours, never longer than 8.
//  • Cups and discs: FDA "Menstrual cups": empty typically every 8 to 12 hours,
//    up to 12, and follow the leaflet.
//  • Pads: CDC, same page: every few hours, however light the flow.
//  • Period pants: no health service gives a number, so theirs is a choice and
//    the label decides.
//
// Names are stored, so existing ones never change. New ones are appended.
// ─────────────────────────────────────────────────────────────────────────────

enum PeriodProduct {
  pad(
    'Pad',
    'pad',
    sizes: ['Liner', 'Regular', 'Long', 'Night'],
    hours: [3, 4, 6],
    usual: 4,
    guidance: 'Change it every few hours, however light the flow is.',
  ),
  tampon(
    'Tampon',
    'tampon',
    sizes: ['Light', 'Regular', 'Super', 'Super plus'],
    hours: [4, 6, 8],
    usual: 6,
    limit: 8,
    guidance:
        'Change it every 4 to 8 hours, and never leave one in for more '
        'than 8. Use the lowest absorbency you need.',
  ),
  cup(
    'Cup',
    'cup',
    sizes: ['Small', 'Medium', 'Large'],
    hours: [8, 10, 12],
    usual: 8,
    limit: 12,
    guidance:
        'Empty it as its leaflet says, usually every 8 to 12 hours. Never '
        'longer than 12.',
  ),
  disc(
    'Disc',
    'disc',
    sizes: ['Small', 'Regular'],
    hours: [8, 10, 12],
    usual: 8,
    limit: 12,
    guidance:
        'Empty or change it as its leaflet says, usually every 8 to 12 hours. '
        'Never longer than 12.',
  ),
  pants(
    'Period pants',
    'pants',
    sizes: ['Light', 'Medium', 'Heavy'],
    hours: [6, 8, 12],
    usual: 8,
    guidance:
        'The label says how long yours last. Change sooner if they feel wet.',
  );

  const PeriodProduct(
    this.label,
    this._art, {
    required this.sizes,
    required this.hours,
    required this.usual,
    required this.guidance,
    this.limit,
  });

  final String label;
  final String _art;
  final List<String> sizes;

  /// Reminder times to choose from. None is later than [limit].
  final List<int> hours;
  final int usual;

  /// The longest it may stay in, in hours. Null for what is worn outside.
  final int? limit;
  final String guidance;

  /// Worn inside, so it can cause toxic shock and must not be forgotten.
  bool get inside => limit != null;

  /// Measured in millilitres by its own marks.
  bool get holds => this == cup || this == disc;

  /// "your tampon", "your period pants".
  String get yours => 'your ${label.toLowerCase()}';

  String get symbol => 'product_$_art';

  static PeriodProduct? named(Object? name) =>
      values.where((p) => p.name == name).firstOrNull;
}

/// How full it was, as somebody judges by eye.
enum Fullness {
  light('A little'),
  half('About half'),
  full('Full');

  const Fullness(this.label);
  final String label;

  String symbolOn(PeriodProduct product) => '${product._art}_$name';

  static Fullness? named(Object? name) =>
      values.where((f) => f.name == name).firstOrNull;
}

/// Clots against a coin of about 2.5 cm, the size the NHS names.
enum ClotSize {
  small('Small clots', 'clots_small'),
  large('Large clots', 'clots_large');

  const ClotSize(this.label, this.symbol);
  final String label;
  final String symbol;

  static ClotSize? named(Object? name) =>
      values.where((c) => c.name == name).firstOrNull;
}
