import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/app_look.dart';
import '../domain/look_switch.dart';

/// The widgets that can be placed, by the names Android knows them by.
enum HomeWidgetKind { ring, week, quickLog, countdown, overview, companion }

/// The home screen around the app: its icon, its widgets, the tile in quick
/// settings, and what was tapped on the quick log. Kotlin side:
/// system/SystemChannel.kt.
///
/// Off Android, and in tests, every question has the answer "not here".
class SystemBridge implements LookPort {
  const SystemBridge({
    MethodChannel channel = const MethodChannel(
      'com.lekhanpro.cyclecare/system',
    ),
  }) : _channel = channel;

  final MethodChannel _channel;

  bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  Future<LooksShown?> looks() async {
    final map = await _call<Map<Object?, Object?>>('looks');
    if (map == null) return null;
    return (
      shown: {
        for (final id in map['shown'] as List<Object?>? ?? const [])
          ?AppLook.byId(id),
      },
      chosen: AppLook.byId(map['chosen']),
    );
  }

  @override
  Future<bool> setLook(AppLook look, {required bool on}) =>
      _yes('setLook', {'id': look.id, 'on': on});

  /// Redraws everything outside the app that carries its name.
  Future<void> lookChanged() => _call<bool>('lookChanged');

  /// Whether the launcher can be asked to place a widget.
  Future<bool> canPin() => _yes('canPin');

  /// Asks the launcher. True means it is asking the person now, not that the
  /// widget was placed.
  Future<bool> pin(HomeWidgetKind kind) => _yes('pinWidget', kind.name);

  /// Android 13 and later can ask to place the quick settings tile.
  Future<bool> canOfferTile() => _yes('tileOffered');
  Future<bool> offerTile() => _yes('offerTile');

  /// What was tapped on the quick log and is not in the records yet, by day.
  Future<Map<String, List<String>>> waitingLogs() async {
    final map = await _call<Map<Object?, Object?>>('waitingLogs');
    return {
      for (final MapEntry(:key, :value) in (map ?? const {}).entries)
        if (key is String && value is List)
          key: value.whereType<String>().toList(),
    };
  }

  Future<bool> logsFiled(String day, List<String> ids) =>
      _yes('logsFiled', {'day': day, 'ids': ids});

  /// Which of the quick log's choices the records have for [day].
  Future<bool> setMarks(String day, List<String> ids) =>
      _yes('setMarks', {'day': day, 'ids': ids});

  Future<bool> _yes(String method, [Object? arguments]) async =>
      await _call<bool>(method, arguments) ?? false;

  Future<T?> _call<T>(String method, [Object? arguments]) async {
    if (!supported) return null;
    try {
      return await _channel.invokeMethod<T>(method, arguments);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }
}

final systemBridgeProvider = Provider<SystemBridge>(
  (_) => const SystemBridge(),
);
