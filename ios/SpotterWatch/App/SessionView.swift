import SwiftUI
#if canImport(WatchCore)
import WatchCore
#endif
import WatchKit

/// The workout, in pages like Apple's Workout app: logging in the middle of attention, controls one swipe away, live stats the other way.
struct SessionView: View {
  @EnvironmentObject var workout: WorkoutController
  @Environment(\.isLuminanceReduced) private var dimmed
  @State private var page = 0

  var body: some View {
    if dimmed {
      AlwaysOnView()
    } else {
      TabView(selection: $page) {
        LoggingPage().tag(0)
        ControlsPage().tag(1)
        StatsPage().tag(2)
      }
      .tabViewStyle(.page(indexDisplayMode: .never))
    }
  }
}

/// Always-On: only the timer, the heart rate and the set, dimmed.
struct AlwaysOnView: View {
  @EnvironmentObject var workout: WorkoutController
  var body: some View {
    VStack(spacing: 6) {
      Text(formatClock(workout.elapsed)).font(.system(size: 34, weight: .semibold, design: .rounded)).monospacedDigit()
      Text(workout.heartRate.map { "\(Int($0.rounded())) bpm" } ?? "–").font(.system(size: 22, design: .rounded)).foregroundStyle(Theme.secondary)
      if let s = workout.session {
        Text("\(s.currentExercise.spec.name) · set \(s.setNumber)/\(s.setsTotal)").font(.footnote).lineLimit(1).foregroundStyle(Theme.secondary)
      }
    }
    .foregroundStyle(Color(white: 0.75))
  }
}

struct LoggingPage: View {
  @EnvironmentObject var workout: WorkoutController
  @State private var crown = 0.0
  @State private var lastCrown = 0
  @State private var showActions = false
  @State private var now = Date()
  private let tick = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

  var body: some View {
    if let s = workout.session {
      let set = s.currentSet
      VStack(spacing: 4) {
        header(s)
        if let r = s.rest, r.endsAt > now { restPill(r) }
        HStack(spacing: 6) {
          tile(label: "KG", value: formatKg(s.draftWeight), focused: s.focus == .weight) { workout.mutate { $0.focus = .weight } }
          tile(label: "REPS", value: String(s.draftReps), focused: s.focus == .reps) { workout.mutate { $0.focus = .reps } }
        }
        Text(prevText(s)).font(.system(size: 11)).foregroundStyle(Theme.secondary).lineLimit(1)
        HStack(spacing: 6) {
          if !set.warmup {
            Button { workout.mutate { $0.cycleEffort() } } label: {
              Text(effortLabel(s.draftEffort)).font(.system(size: 15, weight: .bold, design: .rounded)).frame(width: 44, height: 44)
                .background(Theme.raised, in: Circle())
            }
            .buttonStyle(.plain).accessibilityLabel("Effort").accessibilityValue(effortLabel(s.draftEffort))
          }
          Button { workout.complete() } label: { Image(systemName: "checkmark").font(.system(size: 22, weight: .heavy)) }
            .buttonStyle(PrimaryButtonStyle()).accessibilityLabel("Complete set").accessibilityIdentifier("complete-set")
            .disabled(!set.pending)
        }
      }
      .padding(.horizontal, 4)
      .focusable(true)
      .digitalCrownRotation($crown, from: -10_000, through: 10_000, by: 1, sensitivity: .medium, isContinuous: true, isHapticFeedbackEnabled: true)
      .onChange(of: crown) { _, v in
        let i = Int(v.rounded())
        let d = i - lastCrown
        lastCrown = i
        if d != 0 { workout.mutate { $0.adjust(by: d) } }
      }
      .onReceive(tick) { now = $0 }
      .sheet(isPresented: $showActions) { ActionsSheet() }
    }
  }

  private func header(_ s: StrengthSession) -> some View {
    VStack(spacing: 0) {
      HStack(spacing: 2) {
        Button { workout.mutate { $0.previousExercise() } } label: { Image(systemName: "chevron.left").font(.system(size: 12)) }.buttonStyle(.plain).opacity(s.cursor.ex > 0 ? 1 : 0.25).frame(width: 24, height: 28)
        Text(s.currentExercise.spec.name).font(.system(size: 14, weight: .semibold, design: .rounded)).lineLimit(1).minimumScaleFactor(0.7).frame(maxWidth: .infinity)
        Button { workout.mutate { $0.nextExercise() } } label: { Image(systemName: "chevron.right").font(.system(size: 12)) }.buttonStyle(.plain).opacity(s.cursor.ex < s.exercises.count - 1 ? 1 : 0.25).frame(width: 24, height: 28)
      }
      HStack(spacing: 6) {
        Text(setLabel(s)).font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.mint)
        Spacer(minLength: 0)
        Button { showActions = true } label: { Image(systemName: "ellipsis.circle").font(.system(size: 16)) }.buttonStyle(.plain).accessibilityLabel("More")
      }
    }
  }

  private func setLabel(_ s: StrengthSession) -> String {
    let set = s.currentSet
    if set.warmup { return "Warm-up" }
    if set.drop { return "Drop set" }
    return "Set \(s.setNumber)/\(s.setsTotal)" + (s.currentExercise.spec.superset == nil ? "" : " · superset")
  }

  private func prevText(_ s: StrengthSession) -> String {
    guard let p = s.prevForCurrent else { return s.currentSet.warmup ? "Warm-up sets are not rated" : " " }
    return "PREV \(formatKg(p.w)) × \(p.r)"
  }

  private func tile(label: String, value: String, focused: Bool, tap: @escaping () -> Void) -> some View {
    Button(action: tap) {
      VStack(spacing: 0) {
        Text(label).font(.system(size: 10, weight: .bold)).foregroundStyle(focused ? Theme.mint : Theme.secondary)
        Text(value).font(.system(size: 28, weight: .bold, design: .rounded)).monospacedDigit().minimumScaleFactor(0.6).lineLimit(1)
      }
      .frame(maxWidth: .infinity, minHeight: 56)
      .background(Theme.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
      .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(focused ? Theme.mint : .clear, lineWidth: 2))
    }
    .buttonStyle(.plain)
    .accessibilityLabel(label == "KG" ? "Weight" : "Reps").accessibilityValue(value)
  }

  private func restPill(_ r: RestState) -> some View {
    HStack(spacing: 6) {
      Image(systemName: "timer").font(.system(size: 12))
      Text("Rest \(formatClock(Int(r.endsAt.timeIntervalSince(now).rounded(.up))))").font(.system(size: 13, weight: .bold, design: .rounded)).monospacedDigit()
      Spacer(minLength: 0)
      Button("Skip") { workout.mutate { $0.skipRest() } }.font(.system(size: 12)).buttonStyle(.plain).foregroundStyle(Theme.secondary)
    }
    .padding(.horizontal, 10).padding(.vertical, 4)
    .background(Theme.mint.opacity(0.18), in: Capsule())
    .foregroundStyle(Theme.mint)
  }
}

/// The less common actions of a set: undo, add a set, skip, add a drop.
struct ActionsSheet: View {
  @EnvironmentObject var workout: WorkoutController
  @Environment(\.dismiss) private var dismiss

  var body: some View {
    List {
      if let s = workout.session {
        Button { workout.undo(); dismiss() } label: { Label("Undo last set", systemImage: "arrow.uturn.backward") }.disabled(!s.canUndo)
        Button { workout.mutate { $0.addSet() }; dismiss() } label: { Label("Add set", systemImage: "plus") }
        Button { workout.mutate { $0.skipSet() }; dismiss() } label: { Label("Skip set", systemImage: "forward.end") }.disabled(!s.currentSet.pending)
        Button { workout.mutate { $0.addDrop() }; dismiss() } label: { Label("Add drop (−20%)", systemImage: "arrow.down.to.line") }
      }
    }
    .navigationTitle("Set")
  }
}

struct ControlsPage: View {
  @EnvironmentObject var workout: WorkoutController
  @State private var confirmEnd = false

  var body: some View {
    VStack(spacing: 8) {
      Button { workout.stage == .paused ? workout.resume() : workout.pause() } label: {
        Label(workout.stage == .paused ? "Resume" : "Pause", systemImage: workout.stage == .paused ? "play.fill" : "pause.fill")
      }
      .buttonStyle(QuietButtonStyle()).accessibilityIdentifier("pause")
      Button { WKInterfaceDevice.current().enableWaterLock() } label: { Label("Lock", systemImage: "drop.fill") }.buttonStyle(QuietButtonStyle())
      Button { confirmEnd = true } label: { Label("End", systemImage: "xmark") }.buttonStyle(PrimaryButtonStyle(color: Theme.danger, fg: .white)).accessibilityIdentifier("end")
    }
    .padding(.horizontal, 4)
    .confirmationDialog("End workout?", isPresented: $confirmEnd, titleVisibility: .visible) {
      Button("Save workout") { workout.end(save: true) }
      Button("Discard", role: .destructive) { workout.end(save: false) }
      Button("Keep going", role: .cancel) {}
    }
  }
}

struct StatsPage: View {
  @EnvironmentObject var workout: WorkoutController

  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      Text(formatClock(workout.elapsed)).font(.system(size: 34, weight: .semibold, design: .rounded)).monospacedDigit().foregroundStyle(Theme.mint)
      HStack(spacing: 4) {
        Image(systemName: "heart.fill").foregroundStyle(Theme.danger)
        Text(workout.heartRate.map { "\(Int($0.rounded()))" } ?? "–").font(.system(size: 28, weight: .bold, design: .rounded)).monospacedDigit()
        Text("bpm").font(.caption).foregroundStyle(Theme.secondary)
      }
      Text("\(Int(workout.kcal.rounded())) kcal").font(.system(size: 17, design: .rounded)).foregroundStyle(Theme.secondary)
      if let s = workout.session { Text("\(s.workingSetCount) sets · \(Int(s.volume.rounded())) kg").font(.system(size: 15, design: .rounded)).foregroundStyle(Theme.secondary) }
      Text(workout.mirrorConnected ? "Live on iPhone" : "iPhone not connected").font(.system(size: 11)).foregroundStyle(workout.mirrorConnected ? Theme.mint : Theme.secondary)
    }
    .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 6)
  }
}

struct SummaryView: View {
  @EnvironmentObject var workout: WorkoutController
  let summary: WorkoutSummary
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 6) {
        Text(summary.saved ? "Saved to Health" : "Done").font(.system(.headline, design: .rounded)).foregroundStyle(Theme.mint)
        Text(summary.title).font(.footnote).foregroundStyle(Theme.secondary)
        row("Time", formatClock(summary.duration))
        row("Sets", "\(summary.sets)")
        row("Volume", "\(Int(summary.volume.rounded())) kg")
        if let h = summary.avgHr { row("Avg HR", "\(Int(h.rounded())) bpm") }
        if let k = summary.kcal { row("Calories", "\(Int(k.rounded())) kcal") }
        if !summary.saved { Text("Health did not save it, but your sets were sent to the phone.").font(.caption2).foregroundStyle(Theme.warning) }
        Button("Done") { workout.dismissSummary() }.buttonStyle(PrimaryButtonStyle()).padding(.top, 6).accessibilityIdentifier("summary-done")
      }
      .padding(.horizontal, 4)
    }
  }
  private func row(_ k: String, _ v: String) -> some View {
    HStack { Text(k).foregroundStyle(Theme.secondary); Spacer(); Text(v).fontWeight(.semibold).monospacedDigit() }.font(.system(size: 15, design: .rounded))
  }
}
