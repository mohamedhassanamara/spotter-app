import AudioToolbox
import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var liveActivityBridge: LiveActivityBridge?
  private var cardioHealthBridge: CardioHealthBridge?
  private var soundBridge: SoundBridge?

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
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "SoundBridge") {
      soundBridge = SoundBridge(registrar: registrar)
    }
  }
}

/// Plays the app's short sounds. System sounds follow the silent switch and leave music alone.
final class SoundBridge {
  private var ids: [String: SystemSoundID] = [:]

  init(registrar: FlutterPluginRegistrar) {
    for name in ["plate", "done"] {
      guard let url = Self.url(name, registrar) else { continue }
      var id: SystemSoundID = 0
      if AudioServicesCreateSystemSoundID(url as CFURL, &id) == kAudioServicesNoError { ids[name] = id }
    }
    // A notification only finds its sound in Library/Sounds or at the top of the app.
    if let from = Self.url("ready", registrar), let library = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask).first {
      let folder = library.appendingPathComponent("Sounds"), to = folder.appendingPathComponent("ready.wav")
      try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
      if !FileManager.default.fileExists(atPath: to.path) { try? FileManager.default.copyItem(at: from, to: to) }
    }
    FlutterMethodChannel(name: "spotter/sound", binaryMessenger: registrar.messenger()).setMethodCallHandler { [weak self] call, result in
      if call.method == "play", let name = call.arguments as? String, let id = self?.ids[name] { AudioServicesPlaySystemSound(id) }
      result(nil)
    }
  }

  private static func url(_ name: String, _ registrar: FlutterPluginRegistrar) -> URL? {
    Bundle.main.path(forResource: registrar.lookupKey(forAsset: "assets/sounds/\(name).wav"), ofType: nil).map { URL(fileURLWithPath: $0) }
  }
}
