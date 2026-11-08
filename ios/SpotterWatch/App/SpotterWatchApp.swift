import HealthKit
import SwiftUI
import WatchKit

@main
struct SpotterWatchApp: App {
  @WKApplicationDelegateAdaptor(WatchAppDelegate.self) private var delegate
  @StateObject private var manager = WorkoutManager.shared

  var body: some Scene {
    WindowGroup {
      RootView().environmentObject(manager)
    }
  }
}

/// The phone's Start button reaches the Watch here: `HKHealthStore.startWatchApp(with:)` launches this app and calls `handle(_:)` with
/// the workout configuration, and the session starts at once. The plan itself arrives through WatchConnectivity (application context).
final class WatchAppDelegate: NSObject, WKApplicationDelegate {
  func applicationDidFinishLaunching() {
    PhoneLink.shared.activate()
    Task { @MainActor in await WorkoutManager.shared.recoverIfNeeded() }
  }

  func handle(_ workoutConfiguration: HKWorkoutConfiguration) {
    Task { @MainActor in await WorkoutManager.shared.startFromPhone(configuration: workoutConfiguration) }
  }
}
