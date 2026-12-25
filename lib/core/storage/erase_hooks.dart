import 'dart:async';

/// Work another part of the app must do before everything is erased, such as
/// ending partner connections on the server while the credentials still exist.
typedef EraseHook = Future<void> Function();

/// A small registry, so erasing does not need to know about partner sharing.
///
/// Rules for a hook:
///  * Throw when the work could not be done, for example while offline. The
///    person is told, and erasing goes on: a phone without signal must never
///    be a reason to keep health records on it.
///  * Never write a retry queue or any other record. Everything local is
///    deleted straight after the hooks have run.
class EraseHooks {
  EraseHooks._();

  static final Map<String, EraseHook> _hooks = {};

  /// Registers [hook] under [name], replacing an earlier one with that name.
  /// The name is shown to the person when the hook fails, so write it as the
  /// thing left undone: "Partner connections".
  static void register(String name, EraseHook hook) => _hooks[name] = hook;

  static void unregister(String name) => _hooks.remove(name);

  /// Runs every hook at the same time and returns the names of those that
  /// failed or were still running after [timeout].
  static Future<List<String>> runAll({
    Duration timeout = const Duration(seconds: 12),
  }) async {
    final failed = <String>[];
    await Future.wait([
      for (final MapEntry(key: name, value: hook) in _hooks.entries.toList())
        Future<void>.sync(hook)
            .timeout(timeout)
            .catchError((Object _) => failed.add(name)),
    ]);
    return failed;
  }
}
