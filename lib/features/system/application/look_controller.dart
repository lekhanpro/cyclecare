import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../reminders/application/reminders_controller.dart';
import '../data/system_bridge.dart';
import '../domain/app_look.dart';
import '../domain/look_switch.dart';

/// Reads which icon the app has, and finishes a change that was cut short.
/// Before the first frame, so no notification is written under a wrong name.
Future<void> loadCurrentLook([
  SystemBridge bridge = const SystemBridge(),
]) async {
  CurrentLook.value = await LookSwitcher(bridge).settle() ?? CurrentLook.value;
}

class LookController extends Notifier<AppLook> {
  @override
  AppLook build() => CurrentLook.value;

  /// Changes the icon and the name. False when Android did not do it; then the
  /// app still has the look it had.
  Future<bool> choose(AppLook look) async {
    if (look == state) return true;
    final bridge = ref.read(systemBridgeProvider);
    final now = await LookSwitcher(bridge).change(look);
    if (now == null) return false;
    CurrentLook.value = now;
    state = now;
    await bridge.lookChanged();
    // Reminders already set carry the old name.
    try {
      await ref.read(remindersControllerProvider.notifier).refreshSchedule();
    } catch (_) {
      // The reminders page says so itself, and the next start sets them again.
    }
    return now == look;
  }
}

final appLookProvider = NotifierProvider<LookController, AppLook>(
  LookController.new,
);
