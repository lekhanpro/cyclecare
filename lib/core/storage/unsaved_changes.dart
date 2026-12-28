import 'package:flutter/foundation.dart';

/// Changes the store could not write: the disk is full, the phone refused, or
/// another tab has the records now.
///
/// SharedPreferences answers such a save with false and goes on handing out
/// the new value until the next start. Whoever looks at the screen believes it
/// was kept, so the app says so on every page for as long as it is true.
@immutable
class UnsavedChanges {
  const UnsavedChanges({required this.keys, required this.tryAgain});

  /// What is waiting. Names only, for tests; nobody is shown them.
  final Set<String> keys;

  /// Writes everything that is waiting once more. True when nothing is left.
  final Future<bool> Function() tryAgain;

  /// Null while everything is on the disk.
  static final ValueNotifier<UnsavedChanges?> now = ValueNotifier(null);
}
