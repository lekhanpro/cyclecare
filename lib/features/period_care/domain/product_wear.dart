import 'package:flutter/foundation.dart' show immutable;

import '../../../core/utils/calendar_day.dart';
import '../../health/domain/urgent_advice.dart';
import '../../tracking/domain/cycle_models.dart';
import 'period_product.dart';

/// A product and its size.
typedef ProductChoice = ({PeriodProduct product, String? size});

/// One product from when it went on until it came off. A change ends one and
/// begins the next.
@immutable
class ProductWear {
  const ProductWear({
    required this.id,
    required this.product,
    required this.on,
    this.size,
    this.off,
    this.gone = false,
    this.fullness,
    this.leaked = false,
    this.clots,
    this.faint = false,
    this.ml,
  });

  final String id;
  final PeriodProduct product;
  final String? size;
  final DateTime on;

  /// Null while it is worn, and when nobody knows: see [gone].
  final DateTime? off;

  /// It is off, at a time nobody noted.
  final bool gone;

  /// Null means not said, never empty.
  final Fullness? fullness;

  /// Bled through to clothes or bedding. False means not said.
  final bool leaked;
  final ClotSize? clots;
  final bool faint;

  /// Read from the marks of a cup or disc.
  final int? ml;

  bool get isWorn => off == null && !gone;

  ProductChoice get choice => (product: product, size: size);

  /// "Tampon, regular".
  String get label =>
      size == null ? product.label : '${product.label}, ${size!.toLowerCase()}';

  /// Real time that passed, whatever the clocks did in between.
  Duration wornAt(DateTime now) {
    final passed = (off ?? now).difference(on);
    return passed.isNegative ? Duration.zero : passed;
  }

  /// When it must be out at the latest. Null for what is worn outside.
  DateTime? get mustBeOut =>
      product.limit == null ? null : on.add(Duration(hours: product.limit!));

  bool isOverdue(DateTime now) =>
      isWorn && mustBeOut != null && now.isAfter(mustBeOut!);

  /// The day it counts for: when it came off, or went on if that is unknown.
  DateTime get day => calendarDay(off ?? on);

  ProductWear copyWith({
    PeriodProduct? product,
    Object? size = _keep,
    DateTime? on,
    Object? off = _keep,
    bool? gone,
    Object? fullness = _keep,
    bool? leaked,
    Object? clots = _keep,
    bool? faint,
    Object? ml = _keep,
  }) => ProductWear(
    id: id,
    product: product ?? this.product,
    size: size == _keep ? this.size : size as String?,
    on: on ?? this.on,
    off: off == _keep ? this.off : off as DateTime?,
    gone: gone ?? this.gone,
    fullness: fullness == _keep ? this.fullness : fullness as Fullness?,
    leaked: leaked ?? this.leaked,
    clots: clots == _keep ? this.clots : clots as ClotSize?,
    faint: faint ?? this.faint,
    ml: ml == _keep ? this.ml : ml as int?,
  );

  static const Object _keep = Object();

  Map<String, Object?> toJson() => {
    'id': id,
    'product': product.name,
    if (size != null) 'size': size,
    'on': on.toIso8601String(),
    if (off != null) 'off': off!.toIso8601String(),
    if (gone) 'gone': true,
    if (fullness != null) 'fullness': fullness!.name,
    if (leaked) 'leaked': true,
    if (clots != null) 'clots': clots!.name,
    if (faint) 'faint': true,
    if (ml != null) 'ml': ml,
  };

  /// Null for a row without a product or a time: neither is ever guessed.
  static ProductWear? fromJson(Map<String, Object?> json) {
    final product = PeriodProduct.named(json['product']);
    final on = DateTime.tryParse('${json['on']}');
    final id = json['id'];
    if (product == null || on == null || id is! String) return null;
    final ml = json['ml'];
    return ProductWear(
      id: id,
      product: product,
      size: json['size'] is String ? json['size']! as String : null,
      on: on,
      off: DateTime.tryParse('${json['off']}'),
      gone: json['gone'] == true,
      fullness: Fullness.named(json['fullness']),
      leaked: json['leaked'] == true,
      clots: ClotSize.named(json['clots']),
      faint: json['faint'] == true,
      ml: ml is int && ml >= 0 ? ml : null,
    );
  }
}

/// What is worn at [now]. [wears] are newest first.
///
/// A tampon, cup or disc counts until somebody says it is out: forgetting one is
/// what the timer is there to prevent. A pad nobody ended was changed long ago.
ProductWear? wornNow(List<ProductWear> wears, DateTime now) {
  final latest = wears.firstOrNull;
  if (latest == null || !latest.isWorn) return null;
  if (latest.product.inside) return latest;
  return latest.wornAt(now) < const Duration(hours: 24) ? latest : null;
}

/// How long one soaked pad or tampon may last and still count as "every hour".
/// A little over, because nobody changes on the minute.
const Duration _hourly = Duration(minutes: 75);

/// Advice for what the last changes say, or null. Null is not reassurance.
///
/// Two soaked pads or tampons in a row that each lasted about an hour are two
/// hours of soaking one an hour, which is where the advice begins. Uses the
/// app's one set of urgent rules and words (`urgent_advice.dart`).
UrgentAdvice? urgentAdviceForWears(
  List<ProductWear> wears,
  DateTime now, {
  bool pregnant = false,
  bool afterBirth = false,
}) {
  final recent = [
    for (final wear in wears)
      if (now.difference(wear.off ?? wear.on) < const Duration(hours: 12)) wear,
  ];
  if (recent.isEmpty) return null;
  if (pregnant) return urgentAdvice(UrgentReason.pregnancy);
  final ended = [
    for (final wear in recent)
      if (wear.off != null) wear,
  ];
  bool soaked(ProductWear wear) =>
      !wear.product.holds &&
      wear.fullness == Fullness.full &&
      wear.wornAt(now) <= _hourly;
  final hourly = [
    for (var i = 0; i + 1 < ended.length; i++)
      soaked(ended[i]) &&
          soaked(ended[i + 1]) &&
          ended[i].on.difference(ended[i + 1].off!).abs() <=
              const Duration(minutes: 30),
  ].contains(true);
  if (!hourly && !recent.any((wear) => wear.faint)) return null;
  return urgentAdvice(
    afterBirth ? UrgentReason.pregnancy : UrgentReason.heavyBleeding,
  );
}

/// The changes that belong to [period]. A night product comes off on the
/// morning after the last day, so that morning still counts.
List<ProductWear> wearsIn(
  CycleEvent period,
  Iterable<ProductWear> wears, {
  DateTime? through,
}) {
  final first = calendarDay(period.startDate);
  final last = addCalendarDays(through ?? period.lastRecordedDay, 1);
  return [
    for (final wear in wears)
      if (!wear.day.isBefore(first) && !wear.day.isAfter(last)) wear,
  ];
}

/// "2 h 10 min", "45 min", "3 days".
String wornFor(Duration time) {
  final minutes = time.inMinutes;
  if (minutes < 1) return 'just now';
  if (minutes < 60) return '$minutes min';
  if (time.inHours >= 48) return '${time.inDays} days';
  final left = minutes % 60;
  return left == 0 ? '${time.inHours} h' : '${time.inHours} h $left min';
}
