import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/app_settings_provider.dart';
import '../theme/glass_tokens.dart';
import 'platform_parts.dart';
import 'privacy_screen_sync.dart';
import 'web_frame.dart';

/// Keeps the system bars and the launch screen in step with the appearance
/// chosen in the app.
///
/// The bars are transparent over the app, so their icons have to be dark on
/// the light theme and light on the dark one, whatever the phone itself uses.
class SystemAppearanceSync extends ConsumerWidget {
  const SystemAppearanceSync({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(
      appSettingsProvider.select((value) => value.valueOrNull?.themeMode),
      (_, mode) {
        if (mode != null) {
          ref.read(privacyScreenBridgeProvider).setNightMode(mode.name);
          rememberWebLook(mode.name);
        }
      },
    );
    final mode = ref.watch(
      appSettingsSyncProvider.select((settings) => settings.themeMode),
    );
    final dark = switch (mode) {
      ThemeMode.dark => true,
      ThemeMode.light => false,
      ThemeMode.system =>
        MediaQuery.maybePlatformBrightnessOf(context) == Brightness.dark,
    };
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: styleFor(dark: dark),
      child: child,
    );
  }

  static Color _webBar({required bool dark}) =>
      GlassTokens.base(dark ? Brightness.dark : Brightness.light);

  static SystemUiOverlayStyle styleFor({required bool dark}) {
    final icons = dark ? Brightness.light : Brightness.dark;
    return SystemUiOverlayStyle(
      // On an iPhone's home screen the bar is painted by Safari, in the colour
      // of the top of the app's own backdrop.
      statusBarColor: isWebApp ? _webBar(dark: dark) : Colors.transparent,
      statusBarIconBrightness: icons,
      // iOS describes the bar behind the icons, not the icons.
      statusBarBrightness: dark ? Brightness.dark : Brightness.light,
      systemStatusBarContrastEnforced: false,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: icons,
      systemNavigationBarContrastEnforced: false,
    );
  }
}
