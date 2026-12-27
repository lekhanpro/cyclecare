import 'dart:math' as math;

// How a flame leans, steam curls and a scene falls asleep. No drawing here.
//
// From the motion study of 27 December (`real/motion`, whose web twin it matches
// line for line). Distances are logical pixels, time is seconds. A body takes
// steps of [roomStep] whatever the screen's rate is.

const double roomStep = 1 / 240;

double _ease(double dt, double tau) => 1 - math.exp(-dt / tau);

double _hash(double i) {
  final s = math.sin(i * 127.1 + 11.7) * 43758.5453;
  return s - s.floorToDouble();
}

/// Smooth noise along a line, -1 to 1.
double roomNoise(double x) {
  final i = x.floorToDouble(), f = x - i, u = f * f * (3 - 2 * f);
  return (_hash(i) * (1 - u) + _hash(i + 1) * u) * 2 - 1;
}

/// A scene does not stop, it falls asleep: its clock slows down to nothing, so
/// nothing jumps, and then its ticker is let go.
class RoomWake {
  static const double afterOpen = 6, afterTouch = 8;

  double left = 0, rate = 0;

  /// The scene's own time.
  double t = 0;

  void poke([double seconds = afterTouch]) => left = math.max(left, seconds);

  void step(double dt) {
    left = math.max(0, left - dt);
    final to = left > 0 ? 1.0 : 0.0;
    rate += (to - rate) * _ease(dt, to > 0 ? 0.25 : 0.7);
    t += dt * rate;
  }

  bool get asleep => left <= 0 && rate < 0.01;
}

/// A flame on a spring. Its light stays within a few percent and never flashes.
class RoomFlame {
  RoomFlame([this.seed = 0]);

  /// Two candles do not move as one.
  final double seed;
  double lean = 0, gust = 0, tall = 1, light = 1;
  double _speed = 0, _wind = 0;

  void blow(double px) {
    _wind += px;
    gust = math.min(1, gust + px.abs() / 60);
  }

  void step(double dt, double time) {
    final t = time + seed * 31;
    _wind *= math.exp(-dt / 0.28);
    gust *= math.exp(-dt / 0.55);
    const w = 2 * math.pi * 1.55;
    final idle = 1.5 * roomNoise(t * 0.55) + 0.7 * roomNoise(t * 1.3 + 9);
    _speed += (w * w * (_wind + idle - lean) - 2 * 0.30 * w * _speed) * dt;
    lean = (lean + _speed * dt).clamp(-26.0, 26.0);
    tall = 1 + 0.030 * roomNoise(t * 1.1 + 4) - 0.20 * gust;
    light =
        1 +
        0.030 * roomNoise(t * 1.6) +
        0.018 * roomNoise(t * 4.1 + 2) -
        0.16 * gust;
  }
}
