/// The time of day in the garden.
enum SkyBand {
  dawn,
  day,
  dusk,
  night;

  static SkyBand at(DateTime now) => switch (now.hour) {
    >= 5 && < 8 => SkyBand.dawn,
    >= 8 && < 17 => SkyBand.day,
    >= 17 && < 20 => SkyBand.dusk,
    _ => SkyBand.night,
  };
}
