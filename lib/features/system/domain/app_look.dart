/// An icon and a name the app can have on the home screen.
///
/// [id] is shared with Android (system/LauncherLooks.kt), where each look is an
/// activity-alias. Android keeps the choice, not a stored setting of ours: that
/// way it survives an update and cannot disagree with the icon in sight.
enum AppLook {
  classic('classic', 'Classic', 'CycleCare'),
  roseGlass('rose_glass', 'Rose glass', 'CycleCare'),
  nightGarden('night_garden', 'Night garden', 'CycleCare'),
  plumDrop('plum_drop', 'Plum drop', 'CycleCare'),
  paperFlower('paper_flower', 'Paper flower', 'CycleCare'),
  calendar('calendar', 'Calendar', 'Calendar'),
  notes('notes', 'Notes', 'Notes'),
  weather('weather', 'Weather', 'Weather'),
  moon('moon', 'Moon', 'Moon');

  const AppLook(this.id, this.title, this.appName);

  final String id;

  /// What the picture is called where one is chosen.
  final String title;

  /// The name under the icon, and in everything that carries it.
  final String appName;

  /// Whether it hides which app this is.
  bool get discreet => appName != 'CycleCare';

  /// What the name of a file saved or shared starts with.
  String get fileName => discreet ? id : 'cyclecare';

  /// From tool/brand/launcher/build.py, square; a launcher cuts the shape.
  String get picture => 'assets/launcher/$id.png';

  /// The drawable in the status bar. Our mark would give the app away.
  String get statusIcon =>
      '@drawable/ic_stat_${discreet ? id : 'cyclecare'}';

  static AppLook? byId(Object? id) {
    for (final look in values) {
      if (look.id == id) return look;
    }
    return null;
  }

  static List<AppLook> get named => [
    for (final look in values)
      if (!look.discreet) look,
  ];

  static List<AppLook> get hidden => [
    for (final look in values)
      if (look.discreet) look,
  ];
}

/// The look the app has now, for code without a provider: notifications are
/// also written by services that no screen owns.
abstract final class CurrentLook {
  static AppLook value = AppLook.classic;
}
