import SwiftUI
import WatchKit

/// Idle, running and finished screens. Glanceable: the step and its timer, the target range, the live heart rate.
struct RootView: View {
  @EnvironmentObject private var manager: WorkoutManager

  var body: some View {
    switch manager.stage {
    case .idle: IdleView()
    case .starting: ProgressView("Starting…")
    case .running, .paused, .ending: SessionView()
    case .finished: FinishedView()
    }
  }
}

struct IdleView: View {
  var body: some View {
    VStack(spacing: 8) {
      Image(systemName: "heart.text.square.fill").font(.system(size: 34)).foregroundStyle(Palette.mint)
      Text("Spotter").font(.headline)
      Text("Start a cardio session on your iPhone.").font(.footnote).multilineTextAlignment(.center).foregroundStyle(.secondary)
    }
  }
}

struct SessionView: View {
  @EnvironmentObject private var manager: WorkoutManager
  @State private var confirmEnd = false

  private func mmss(_ s: Double) -> String {
    let t = max(0, Int(s.rounded(.down)))
    return String(format: "%d:%02d", t / 60, t % 60)
  }

  private var hrColor: Color {
    switch manager.zoneStatus {
    case .inRange: return Palette.mint
    case .high: return Palette.red
    case .low: return Palette.yellow
    case .none: return .white
    }
  }

  var body: some View {
    let p = manager.position
    VStack(spacing: 2) {
      HStack {
        Text((p?.step.label ?? manager.plan?.title ?? "Session").uppercased()).font(.system(size: 13, weight: .semibold)).foregroundStyle(Palette.mint).lineLimit(1)
        Spacer()
        Image(systemName: manager.phoneReachable ? "iphone" : "iphone.slash").font(.system(size: 11)).foregroundStyle(.secondary)
      }
      Text(p == nil ? mmss(manager.elapsed) : mmss(p!.secondsLeft))
        .font(.system(size: 46, weight: .bold, design: .rounded)).monospacedDigit().minimumScaleFactor(0.6)
      HStack(alignment: .firstTextBaseline, spacing: 4) {
        Image(systemName: "heart.fill").font(.system(size: 18)).foregroundStyle(hrColor)
        Text(manager.heartRate.map { String(Int($0.rounded())) } ?? "--").font(.system(size: 38, weight: .bold, design: .rounded)).monospacedDigit().foregroundStyle(hrColor)
        Text("bpm").font(.system(size: 12)).foregroundStyle(.secondary)
      }
      if let r = p?.step.range {
        Text("Target \(Int(r.lowerBound))–\(Int(r.upperBound))").font(.system(size: 13, weight: .medium)).foregroundStyle(.secondary)
      } else if p?.step.byEffort == true {
        Text("Go by effort").font(.system(size: 13, weight: .medium)).foregroundStyle(.secondary)
      }
      if let next = p?.next {
        Text("Next: \(next.label) \(mmss(next.seconds))").font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
      }
      Spacer(minLength: 2)
      HStack(spacing: 6) {
        Button(manager.stage == .paused ? "Resume" : "Pause") { manager.stage == .paused ? manager.resume() : manager.pause() }
          .disabled(manager.stage == .ending)
        Button("End") { confirmEnd = true }.tint(Palette.red).disabled(manager.stage == .ending)
      }
      .font(.system(size: 14, weight: .semibold))
    }
    .padding(.horizontal, 4)
    .confirmationDialog("End this session?", isPresented: $confirmEnd, titleVisibility: .visible) {
      Button("End and save", role: .destructive) { manager.end(save: true) }
      Button("Keep going", role: .cancel) {}
    }
  }
}

struct FinishedView: View {
  @EnvironmentObject private var manager: WorkoutManager

  var body: some View {
    VStack(spacing: 8) {
      Image(systemName: "checkmark.circle.fill").font(.system(size: 36)).foregroundStyle(Palette.mint)
      Text("Session saved").font(.headline)
      Text("See the results on your iPhone.").font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
      Button("Done") { manager.dismissSummary() }
    }
  }
}

enum Palette {
  static let mint = Color(red: 0.494, green: 0.949, blue: 0.604)
  static let red = Color(red: 1.0, green: 0.365, blue: 0.424)
  static let yellow = Color(red: 1.0, green: 0.757, blue: 0.271)
}
