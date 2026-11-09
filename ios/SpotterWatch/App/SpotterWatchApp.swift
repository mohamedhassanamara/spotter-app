import SwiftUI
#if canImport(WatchCore)
import WatchCore
#endif
import WatchKit

@main
struct SpotterWatchApp: App {
  @WKApplicationDelegateAdaptor(WatchAppDelegate.self) private var delegate
  @StateObject private var workout = WorkoutController.shared
  @StateObject private var link = PhoneLink.shared
  @StateObject private var cardio = CardioController.shared

  var body: some Scene {
    WindowGroup {
      RootView().environmentObject(workout).environmentObject(link).environmentObject(cardio)
    }
  }
}

/// The Watch app starts only when the person opens it. The phone never launches it.
final class WatchAppDelegate: NSObject, WKApplicationDelegate {
  func applicationDidFinishLaunching() {
    PhoneLink.shared.activate()
    Task { @MainActor in
      await CardioController.shared.recoverIfNeeded()
      await WorkoutController.shared.recoverIfNeeded()
    }
  }
}
