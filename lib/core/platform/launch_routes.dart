// ─────────────────────────────────────────────────────────────────────────────
// Launch routes
//
// Everything that can open CycleCare from outside the Flutter UI — a home
// screen widget, a launcher shortcut, a reminder notification, a push message —
// arrives as a `cyclecare://<key>` URI. This file is the single allow-list that
// turns such a URI into an in-app route.
//
// It is deliberately strict:
//
//  * only the `cyclecare` scheme, and only the keys below, are accepted;
//  * no path segments, user info, port or fragment may ride along;
//  * query parameters are never forwarded, so a link cannot smuggle state into
//    a screen.
//
// Anything else maps to null and the app simply opens where it was. Navigation
// itself never bypasses the app lock or onboarding — see LaunchRouteListener.
// ─────────────────────────────────────────────────────────────────────────────

/// The URI scheme used by widgets, shortcuts and notification payloads.
const String kLaunchScheme = 'cyclecare';

/// Every accepted launch key, mapped to the in-app route it opens.
///
/// `period-start` opens Home with a confirmation request. Home must ask before
/// recording anything: a launcher tap is never an automatic write.
const Map<String, String> kLaunchRoutes = {
  'home': '/home',
  'log': '/log',
  'calendar': '/calendar',
  'insights': '/insights',
  'reminders': '/reminders',
  'period-start': '/home?action=period-start',
  'birth-control': '/birth-control',
  'pregnancy': '/pregnancy',
  'breast-check': '/breast-check',
  'period-products': '/period-products',
  'partner': '/partner',
  'breathe': '/breathe',
};

/// Builds the launch URI for [key]. Throws if [key] is not allow-listed, so a
/// typo in a payload fails in tests instead of silently opening nothing.
String launchUriFor(String key) {
  if (!kLaunchRoutes.containsKey(key)) {
    throw ArgumentError.value(key, 'key', 'Not an allow-listed launch route');
  }
  return '$kLaunchScheme://$key';
}

/// The app route for [uri], or null when it is not an allow-listed launch URI.
String? parseLaunchRoute(Uri uri) {
  if (uri.scheme.toLowerCase() != kLaunchScheme) return null;
  if (uri.userInfo.isNotEmpty || uri.hasPort || uri.hasFragment) return null;
  if (uri.path.isNotEmpty && uri.path != '/') return null;
  return kLaunchRoutes[uri.host.toLowerCase()];
}

/// [parseLaunchRoute] for untrusted strings, such as a notification payload or
/// a push message's `route` field. Null for anything unparseable.
String? parseLaunchRouteString(String? raw) {
  if (raw == null) return null;
  final trimmed = raw.trim();
  if (trimmed.isEmpty || trimmed.length > 256) return null;
  final uri = Uri.tryParse(trimmed);
  if (uri == null) return null;
  return parseLaunchRoute(uri);
}
