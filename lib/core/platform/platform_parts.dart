import 'package:flutter/foundation.dart';

/// Whether the parts written in Kotlin are there: home screen widgets, the
/// quick settings tile, other icons and names, Health Connect.
///
/// Screens leave their entries out where this is false, so nobody taps a row
/// that can do nothing.
bool get hasAndroidParts =>
    !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

bool get isIphone => !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
