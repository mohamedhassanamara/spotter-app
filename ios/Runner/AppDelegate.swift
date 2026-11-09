import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var liveActivityBridge: LiveActivityBridge?
  private var cardioHealthBridge: CardioHealthBridge?
  private var workoutKitBridge: WorkoutKitBridge?
  private var heartRateBridge: HeartRateStreamBridge?
  private var cueAudioBridge: CueAudioBridge?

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
    // Live heart rate from Health, and the audio cues / screen-awake switch of the cardio session.
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "HeartRateStreamBridge") {
      heartRateBridge = HeartRateStreamBridge(messenger: registrar.messenger())
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "CueAudioBridge") {
      cueAudioBridge = CueAudioBridge(messenger: registrar.messenger())
    }
  }
}
