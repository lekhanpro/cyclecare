import Flutter
import UIKit
import UserNotifications
import flutter_local_notifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let privacyCover = PrivacyCover()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Needed for a reminder to show while the app is open, and for its buttons.
    UNUserNotificationCenter.current().delegate = self as UNUserNotificationCenterDelegate
    keepRecordsOutOfBackups()
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    // "Taken" and "Snooze" run without the app, in an engine of their own.
    FlutterLocalNotificationsPlugin.setPluginRegistrantCallback { registry in
      GeneratedPluginRegistrant.register(with: registry)
    }
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    privacyCover.listen(on: engineBridge.applicationRegistrar.messenger())
  }

  /// The records stay on this phone, as on Android, where backup is switched
  /// off in the manifest. Without this, iCloud Backup would copy the folder.
  private func keepRecordsOutOfBackups() {
    let files = FileManager.default
    guard
      var folder = try? files.url(
        for: .applicationSupportDirectory, in: .userDomainMask,
        appropriateFor: nil, create: true)
    else { return }
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    try? folder.setResourceValues(values)
  }
}

/// Covers the app while it is not in front, so the app switcher shows no
/// records. Dart side: lib/core/platform/privacy_screen_bridge.dart.
///
/// iOS has no switch to block screenshots, so this does not claim to.
private final class PrivacyCover: NSObject {
  private var secure = false
  private var covers: [UIView] = []

  func listen(on messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: "com.lekhanpro.cyclecare/privacy", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "setSecure", let self = self else {
        result(FlutterMethodNotImplemented)
        return
      }
      self.secure = call.arguments as? Bool ?? true
      result(true)
    }
    let center = NotificationCenter.default
    center.addObserver(
      self, selector: #selector(hide(_:)),
      name: UIScene.willDeactivateNotification, object: nil)
    center.addObserver(
      self, selector: #selector(show(_:)),
      name: UIScene.didActivateNotification, object: nil)
  }

  @objc private func hide(_ notification: Notification) {
    guard secure, covers.isEmpty, let scene = notification.object as? UIWindowScene else { return }
    for window in scene.windows {
      let cover = UIView(frame: window.bounds)
      cover.autoresizingMask = [.flexibleWidth, .flexibleHeight]
      cover.backgroundColor = .systemBackground
      window.addSubview(cover)
      covers.append(cover)
    }
  }

  @objc private func show(_ notification: Notification) {
    covers.forEach { $0.removeFromSuperview() }
    covers = []
  }
}
