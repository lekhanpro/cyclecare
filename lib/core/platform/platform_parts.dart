import 'package:flutter/foundation.dart';

/// Whether the parts written in Kotlin are there: home screen widgets, the
/// quick settings tile, other icons and names, Health Connect.
///
/// Screens leave their entries out where this is false, so nobody taps a row
/// that can do nothing.
bool get hasAndroidParts =>
    !isWebApp && defaultTargetPlatform == TargetPlatform.android;

bool get isIphone => !isWebApp && defaultTargetPlatform == TargetPlatform.iOS;

/// The web version, in a browser or on a home screen.
bool get isWebApp => kIsWeb || (kDebugMode && debugWebApp);

/// Lets a test look at what the web version shows.
@visibleForTesting
bool debugWebApp = false;

/// Whether the phone itself posts a notice while the app is closed. A web app
/// without a server cannot be woken, so it only shows what is due while open.
bool get canNotifyWhenClosed => !isWebApp;

/// Whether a notice can be kept off the lock screen from inside the app.
/// Elsewhere only the phone's own settings can.
bool get canHideFromLockScreen => !isIphone && !isWebApp;
