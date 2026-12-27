import HealthKit
import SwiftUI
import WatchKit

@main
struct SpotterWatchApp: App {
  @WKApplicationDelegateAdaptor(AppDelegate.self) private var delegate
  @Environment(\.scenePhase) private var phase

  var body: some Scene {
    WindowGroup {
      RootView()
        .environment(WatchModel.shared)
        .onChange(of: phase, initial: true) { _, now in if now == .active { WatchModel.shared.opened() } }
    }
  }
}

final class AppDelegate: NSObject, WKApplicationDelegate {
  func applicationDidFinishLaunching() { WatchModel.shared.launch() }

  /// The iPhone started a workout and opened this app for it.
  func handle(_ workoutConfiguration: HKWorkoutConfiguration) { WatchModel.shared.openedByPhone() }

  /// The app was closed by the system in the middle of a workout: it goes on.
  func handleActiveWorkoutRecovery() { WatchModel.shared.recover() }
}

struct RootView: View {
  @Environment(WatchModel.self) private var model

  var body: some View {
    Group {
      if let run = model.session?.run { RunView(run: run) }
      else if model.session != nil { WorkoutView() }
      else if let done = model.finished { SummaryView(done: done) }
      else { HomeView() }
    }
    .tint(model.look.accent)
    .environment(\.look, model.look)
    .animation(model.saver.animates ? .default : nil, value: model.session == nil)
  }
}
