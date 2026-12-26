import '../../../core/theme/app_tones.dart';
import '../../../widgets/art/paper_art.dart';

/// Tones avoid rose, sage and violet, which belong to cycle data.
///
/// A sound that plays as a seamless loop, made by `tool/sounds/make_sounds.py`.
///
/// Each file holds the loop with [pad] frames of itself before and after it,
/// so the encoder's first and last block fall outside what is played. The
/// player decodes the file and plays frames `pad` to `pad + frames` round and
/// round. See `tool/sounds/sounds.json`, which this list must match (a test
/// reads it).
enum RelaxSound {
  rain(
    'rain',
    'Rain',
    'Steady rain on a roof',
    ArtScene.umbrella,
    AppTone.blue,
  ),
  waves(
    'waves',
    'Waves',
    'Slow surf on a beach',
    ArtScene.moonHills,
    AppTone.teal,
  ),
  forestWind(
    'forest_wind',
    'Forest wind',
    'Wind in the leaves',
    ArtScene.leaves,
    AppTone.honey,
  ),
  fireplace(
    'fireplace',
    'Fireplace',
    'A low fire, crackling',
    ArtScene.blanket,
    AppTone.clay,
  ),
  brownNoise(
    'brown_noise',
    'Brown noise',
    'A deep, even rush',
    ArtScene.path,
    AppTone.peach,
  ),
  softHum(
    'soft_hum',
    'Soft hum',
    'A warm, low chord',
    ArtScene.sunWindow,
    AppTone.magenta,
  ),
  nightCrickets(
    'night_crickets',
    'Night crickets',
    'Crickets on a still night',
    ArtScene.flower,
    AppTone.neutral,
  );

  const RelaxSound(
    this.id,
    this.title,
    this.description,
    this.scene,
    this.tone,
  );

  /// Stored, and the file name. Never changes.
  final String id;
  final String title;
  final String description;
  final ArtScene scene;
  final AppTone tone;

  String get asset => 'assets/sounds/$id.ogg';

  /// The loop, in frames at [rate].
  int get frames => rate * 24;
  static const int rate = 32000;
  static const int pad = 4096;

  static RelaxSound? byId(String? id) {
    for (final sound in values) {
      if (sound.id == id) return sound;
    }
    return null;
  }
}
