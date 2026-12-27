import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var liveActivityBridge: LiveActivityBridge?
  private var cardioHealthBridge: CardioHealthBridge?
  private var widgetBridge: WidgetBridge?
  private var watchBridge: WatchBridge?
  private var screen: FlutterMethodChannel?
  private var landscape = false

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Lets flutter_local_notifications present the rest-timer alert while the app is in the foreground.
    UNUserNotificationCenter.current().delegate = self
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  /// Upright on a phone, also while starting, except when the live cardio screen asked to turn.
  override func application(_ application: UIApplication, supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
    UIDevice.current.userInterfaceIdiom == .pad ? .all : landscape ? .allButUpsideDown : .portrait
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    // Rest timer Live Activity (lock screen + Dynamic Island).
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "LiveActivityBridge") {
      liveActivityBridge = LiveActivityBridge(messenger: registrar.messenger())
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "CardioHealthBridge") {
      cardioHealthBridge = CardioHealthBridge(messenger: registrar.messenger())
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "WidgetBridge") {
      widgetBridge = WidgetBridge(messenger: registrar.messenger())
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "WatchBridge") {
      watchBridge = WatchBridge(messenger: registrar.messenger())
    }
    // Keeps the screen on while a cardio session is followed on it, and lets that one screen turn on its side.
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "ScreenBridge") {
      screen = FlutterMethodChannel(name: "spotter/screen", binaryMessenger: registrar.messenger())
      screen?.setMethodCallHandler { [weak self] call, result in
        let on = call.arguments as? Bool ?? false
        switch call.method {
        case "keepOn": UIApplication.shared.isIdleTimerDisabled = on
        case "landscape": self?.landscape = on
        default: result(FlutterMethodNotImplemented); return
        }
        result(nil)
      }
    }
  }
}
