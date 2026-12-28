import '../../platform/web_place.dart';
import 'web_table.dart';
import 'web_vault.dart';

/// Everything the web version needs from the browser. Tests use a fake one.
abstract interface class WebHost {
  WebPlace get place;
  WebTable get table;
  DeviceKeys get deviceKeys;
  Passkeys get passkeys;

  /// Makes this the one tab that writes. False while another one is, unless
  /// [takeOver]: then the other one is asked to finish and let go first.
  Future<bool> claim({bool takeOver = false});

  /// Called when another tab asks for the place. What it returns is waited
  /// for before the place is given up.
  set onAsked(Future<void> Function() handler);

  /// Called when this tab has lost its place.
  set onLost(void Function() handler);

  /// Whether the browser promised not to clear this site by itself. Null when
  /// it cannot say.
  Future<bool?> promised();

  /// Asks for that promise and returns the browser's answer.
  Future<bool?> askPromise();

  /// Firefox shows a question of its own, so it must follow a tap.
  bool get promiseNeedsTap;

  /// A note outside the database that records were kept here, so losing them
  /// can be told apart from a first visit. It says nothing else.
  bool get keptBefore;
  set keptBefore(bool value);

  /// Clears everything of this site except the program files kept for offline
  /// use, and the database last. Returns the places that still hold something.
  Future<List<String>> wipe();

  void reload();
}

/// Caches with this start hold the program for offline use, never anything
/// about a person.
const String programCachePrefix = 'cyclecare-app-';
