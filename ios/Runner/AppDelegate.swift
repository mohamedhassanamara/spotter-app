import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var liveActivityBridge: LiveActivityBridge?
  private var cardioHealthBridge: CardioHealthBridge?
  private var workoutKitBridge: WorkoutKitBridge?
  private var watchBridge: WatchBridge?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Lets flutter_local_notifications present the rest-timer alert while the app is in the foreground.
    UNUserNotificationCenter.current().delegate = self
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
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
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "WorkoutKitBridge") {
      workoutKitBridge = WorkoutKitBridge(messenger: registrar.messenger())
    }
    // The Spotter Watch app: snapshot out, finished workouts in, the mirrored (read only) Watch workout.
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "WatchBridge") {
      watchBridge = WatchBridge(messenger: registrar.messenger())
    }
  }
}
