import '../pregnancy_content.dart';

/// An everyday thing about as long as the baby in a given week.
///
/// Things, not a parade of fruit, and always shown beside the measured length.
/// [mm] is the usual size of the thing along the side that is compared: bank
/// card ISO 7810, CD, A4 and tenpin have fixed sizes, the rest are ordinary
/// household sizes. A test keeps each within a tenth of the measured length.
enum WeekObject {
  pinHead(2, 'As wide as the head of a pin'),
  lentil(6, 'As wide as a lentil'),
  button(11, 'As wide as a shirt button'),
  hazelnut(17, 'As wide as a hazelnut'),
  cherry(22, 'As wide as a cherry'),
  strawberry(32, 'As long as a strawberry', upright: true),
  walnut(40, 'As long as a walnut'),
  doorKey(55, 'As long as a door key'),
  peach(72, 'As wide as a peach'),
  bankCard(86, 'As wide as a bank card'),
  mug(100, 'As tall as a mug', upright: true),
  pear(115, 'As long as a pear', upright: true),
  disc(120, 'As wide as a CD'),
  pen(142, 'As long as a pen'),
  postcard(150, 'As wide as a postcard'),
  plate(262, 'As wide as a dinner plate'),
  magazine(278, 'As tall as a magazine', upright: true),
  paper(297, 'As tall as a sheet of paper', upright: true),
  ruler(300, 'As long as a school ruler'),
  shoebox(345, 'As long as a shoebox'),
  laptop(360, 'As wide as a laptop'),
  bowlingPin(381, 'As tall as a bowling pin', upright: true),
  rollingPin(405, 'As long as a rolling pin'),
  hanger(430, 'As wide as a clothes hanger'),
  backpack(455, 'As tall as a school backpack', upright: true),
  basket(480, 'As wide as a shopping basket'),
  cushion(505, 'As wide as a sofa cushion');

  const WeekObject(this.mm, this.phrase, {this.upright = false});

  final int mm;
  final String phrase;

  /// Compared by its height, so it stands and the measure runs beside it.
  final bool upright;

  /// The closest thing for [size]. Never one that has to be explained away.
  static WeekObject of(PregnancySize size) => values.reduce(
    (a, b) =>
        (a.mm - size.lengthMm).abs() <= (b.mm - size.lengthMm).abs() ? a : b,
  );
}
