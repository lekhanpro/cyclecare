import 'dart:math' as math;

import 'relax_sound.dart';

/// How many sounds play together at most.
const int kMaxRelaxLayers = 3;

/// Where a slider starts for a sound just added.
const double kDefaultRelaxVolume = 0.7;

/// Sleep timer choices, in minutes. Null is no timer.
const List<int?> kSleepTimerMinutes = [null, 15, 30, 60];

/// One sound in the mix, at a volume from 0 to 1.
class RelaxLayer {
  const RelaxLayer(this.sound, this.volume);

  final RelaxSound sound;
  final double volume;

  /// What the player multiplies samples by. A slider feels even when its
  /// middle sounds about half as loud, which a square does well enough.
  double get gain => volume * volume;

  Map<String, Object> toJson() => {'id': sound.id, 'volume': volume};

  @override
  bool operator ==(Object other) =>
      other is RelaxLayer && other.sound == sound && other.volume == volume;

  @override
  int get hashCode => Object.hash(sound, volume);
}

/// Why a sound could not be added.
enum RelaxMixRefusal { full }

/// Up to [kMaxRelaxLayers] sounds and a sleep timer. Immutable.
class RelaxMix {
  const RelaxMix({this.layers = const [], this.timerMinutes = 30});

  final List<RelaxLayer> layers;

  /// Null when the sound plays until it is stopped.
  final int? timerMinutes;

  bool get isEmpty => layers.isEmpty;
  bool get isFull => layers.length >= kMaxRelaxLayers;

  bool contains(RelaxSound sound) => layers.any((l) => l.sound == sound);

  double? volumeOf(RelaxSound sound) {
    for (final layer in layers) {
      if (layer.sound == sound) return layer.volume;
    }
    return null;
  }

  /// Adds [sound], or takes it out if it is in. A fourth is refused: the
  /// mix stays as it was and [onRefused] says why.
  RelaxMix toggle(
    RelaxSound sound, {
    void Function(RelaxMixRefusal)? onRefused,
  }) {
    if (contains(sound)) {
      return copyWith(
        layers: [
          for (final layer in layers)
            if (layer.sound != sound) layer,
        ],
      );
    }
    if (isFull) {
      onRefused?.call(RelaxMixRefusal.full);
      return this;
    }
    return copyWith(
      layers: [...layers, RelaxLayer(sound, kDefaultRelaxVolume)],
    );
  }

  RelaxMix withVolume(RelaxSound sound, double volume) => copyWith(
    layers: [
      for (final layer in layers)
        layer.sound == sound
            ? RelaxLayer(sound, volume.clamp(0.0, 1.0).toDouble())
            : layer,
    ],
  );

  RelaxMix withTimer(int? minutes) => RelaxMix(
    layers: layers,
    timerMinutes: kSleepTimerMinutes.contains(minutes) ? minutes : null,
  );

  RelaxMix copyWith({List<RelaxLayer>? layers}) =>
      RelaxMix(layers: layers ?? this.layers, timerMinutes: timerMinutes);

  Duration? get timer =>
      timerMinutes == null ? null : Duration(minutes: timerMinutes!);

  Map<String, Object?> toJson() => {
    'sounds': [for (final layer in layers) layer.toJson()],
    'timer': timerMinutes,
  };

  /// Reads what [toJson] wrote. Anything it does not know is left out, so an
  /// older or damaged value still opens: an unknown sound, a fourth layer, a
  /// volume out of range, a timer that is not offered.
  static RelaxMix fromJson(Object? json) {
    if (json is! Map) return const RelaxMix();
    final layers = <RelaxLayer>[];
    final sounds = json['sounds'];
    if (sounds is List) {
      for (final entry in sounds) {
        if (entry is! Map || layers.length >= kMaxRelaxLayers) continue;
        final sound = RelaxSound.byId(entry['id'] as String?);
        final volume = entry['volume'];
        if (sound == null || layers.any((l) => l.sound == sound)) continue;
        layers.add(
          RelaxLayer(
            sound,
            volume is num && volume.isFinite
                ? volume.toDouble().clamp(0.0, 1.0)
                : kDefaultRelaxVolume,
          ),
        );
      }
    }
    final timer = json.containsKey('timer') ? json['timer'] : 30;
    return RelaxMix(
      layers: layers,
      timerMinutes: timer is int && kSleepTimerMinutes.contains(timer)
          ? timer
          : null,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is RelaxMix &&
      other.timerMinutes == timerMinutes &&
      other.layers.length == layers.length &&
      [
        for (var i = 0; i < layers.length; i++) other.layers[i] == layers[i],
      ].every((same) => same);

  @override
  int get hashCode => Object.hash(timerMinutes, Object.hashAll(layers));
}

/// How long the sleep timer takes to fade the sound away at its end.
///
/// Long enough not to be noticed by someone falling asleep; a quarter of a
/// short timer, so most of it still plays at the chosen volume.
Duration sleepFadeFor(Duration timer) {
  const longest = Duration(minutes: 3);
  final quarter = timer ~/ 4;
  return quarter < longest ? quarter : longest;
}

/// The volume, from 1 to 0, with [remaining] left on a timer that fades over
/// [fade]. The native player computes the same curve sample by sample
/// (`RelaxEngine.fadeGain` in Kotlin): the square of a straight line, which
/// sounds like an even fade rather than one that drops at the end.
double sleepFadeGain(Duration remaining, Duration fade) {
  if (remaining <= Duration.zero) return 0;
  if (fade <= Duration.zero || remaining >= fade) return 1;
  final x = remaining.inMicroseconds / fade.inMicroseconds;
  return math.pow(x, 2).toDouble();
}
