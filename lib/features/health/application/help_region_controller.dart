import 'dart:ui' show PlatformDispatcher;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/help_lines.dart';

/// The phone's own country, from its region setting. Never from location.
final deviceCountryProvider = Provider<String?>(
  (_) => PlatformDispatcher.instance.locale.countryCode,
);

/// The country whose help numbers are shown: the one the person chose, or the
/// phone's region.
final helpRegionProvider = NotifierProvider<HelpRegionNotifier, HelpRegion>(
  HelpRegionNotifier.new,
);

class HelpRegionNotifier extends Notifier<HelpRegion> {
  static const storageKey = 'cc.health.help_region';

  @override
  HelpRegion build() {
    _load();
    return helpRegionFor(ref.watch(deviceCountryProvider));
  }

  Future<void> _load() async {
    final stored = (await SharedPreferences.getInstance()).getString(
      storageKey,
    );
    if (stored != null) state = helpRegionFor(stored);
  }

  Future<void> choose(HelpRegion region) async {
    state = region;
    await (await SharedPreferences.getInstance()).setString(
      storageKey,
      region.code,
    );
  }
}
