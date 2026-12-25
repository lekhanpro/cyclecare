import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

bool _registered = false;

/// Adds the works liquid_glass_widgets is built from to the licence page. The
/// tool collects the package's own licence but not its notices file.
void registerGlassLicenses() {
  if (_registered) return;
  _registered = true;
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(const [
      'liquid_glass_widgets',
    ], await rootBundle.loadString('assets/liquid-glass-notices.txt'));
  });
}
