import 'app_look.dart';

/// Which looks have an icon on the home screen, and the last one asked for.
typedef LooksShown = ({Set<AppLook> shown, AppLook? chosen});

/// The part of Android a change of icon needs.
abstract interface class LookPort {
  Future<LooksShown?> looks();

  /// Shows or hides one icon. True when Android says it is done.
  Future<bool> setLook(AppLook look, {required bool on});
}

class LookStep {
  const LookStep.show(this.look) : on = true;
  const LookStep.hide(this.look) : on = false;

  final AppLook look;
  final bool on;

  @override
  bool operator ==(Object other) =>
      other is LookStep && other.look == look && other.on == on;

  @override
  int get hashCode => Object.hash(look, on);

  @override
  String toString() => '${on ? 'show' : 'hide'} ${look.id}';
}

/// The new icon first, then every other one away. In that order there is no
/// moment, and no way to be cut short, that leaves a phone without an icon.
List<LookStep> planLookSwitch(Set<AppLook> shown, AppLook target) => [
  if (!shown.contains(target)) LookStep.show(target),
  for (final look in AppLook.values)
    if (look != target && shown.contains(look)) LookStep.hide(look),
];

/// Carries out a change of icon, checking after each step.
class LookSwitcher {
  const LookSwitcher(this.port);

  final LookPort port;

  /// The look in force afterwards, or null when Android could not be asked. It
  /// is the old one when the new icon did not appear.
  Future<AppLook?> change(AppLook target) async {
    final before = await port.looks();
    if (before == null) return null;
    return _run(before.shown, target);
  }

  /// Finishes a change that was cut short, and brings an icon back if there is
  /// none. For the start of the app.
  Future<AppLook?> settle() async {
    final now = await port.looks();
    if (now == null) return null;
    final (:shown, :chosen) = now;
    final target = shown.contains(chosen)
        ? chosen!
        : shown.isEmpty
        ? AppLook.classic
        : AppLook.values.firstWhere(shown.contains);
    return _run(shown, target);
  }

  Future<AppLook?> _run(Set<AppLook> shown, AppLook target) async {
    for (final step in planLookSwitch(shown, target)) {
      final done = await port.setLook(step.look, on: step.on);
      // Without the new icon the old one has to stay. An old one that will not
      // go is only a second icon, and the next start tries again.
      if (!done && step.on) {
        return AppLook.values.where(shown.contains).firstOrNull;
      }
    }
    return target;
  }
}
