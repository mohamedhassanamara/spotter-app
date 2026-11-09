import SwiftUI
#if canImport(WatchCore)
import WatchCore
#endif

struct RootView: View {
  @EnvironmentObject var workout: WorkoutController
  @EnvironmentObject var link: PhoneLink
  @EnvironmentObject var cardio: CardioController
  @AppStorage("seenIntro") private var seenIntro = false

  var body: some View {
    Group {
      if cardio.stage == .rating || cardio.stage == .summary {
        CardioEndView()
      } else if cardio.session != nil, cardio.stage != .idle {
        CardioSessionView()
      } else if workout.stage == .summary, let sum = workout.summary {
        SummaryView(summary: sum)
      } else if workout.session != nil, workout.stage != .idle {
        SessionView()
      } else {
        HomeView()
      }
    }
    .background(Theme.bg)
    .sheet(isPresented: Binding(get: { !seenIntro && workout.stage == .idle }, set: { if !$0 { seenIntro = true } })) { IntroView { seenIntro = true } }
  }
}

/// First run: what starting where means.
struct IntroView: View {
  var done: () -> Void
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 10) {
        Text("Start here").font(.system(.title3, design: .rounded).weight(.bold)).foregroundStyle(Theme.mint)
        Text("A workout started on the Watch shows live on your iPhone and works without it.").font(.footnote)
        Text("A workout started on the phone stays on the phone: no heart rate, nothing here.").font(.footnote).foregroundStyle(Theme.secondary)
        Button("Got it", action: done).buttonStyle(PrimaryButtonStyle()).padding(.top, 6)
      }
      .padding(.horizontal, 4)
    }
  }
}

struct HomeView: View {
  @EnvironmentObject var workout: WorkoutController
  @EnvironmentObject var link: PhoneLink
  @State private var starting = false

  private var notice: String? {
    if link.newerSchemaSeen { return "Update Spotter on the Watch: your phone is newer." }
    return SyncState.text(SyncState.notice(snapshotAt: link.syncedAt, now: Date()))
  }

  var body: some View {
    NavigationStack {
      List {
        Section {
          if let next = link.nextRoutine {
            VStack(alignment: .leading, spacing: 6) {
              Text("TODAY").font(.system(size: 11, weight: .bold)).foregroundStyle(Theme.mint)
              NavigationLink(value: next.id) {
                Text(next.name).font(.system(.headline, design: .rounded)).lineLimit(2)
              }
              Text("\(next.exercises.count) exercises").font(.caption2).foregroundStyle(Theme.secondary)
              Button("Start") { start(next) }.buttonStyle(PrimaryButtonStyle()).disabled(starting).accessibilityIdentifier("start-today")
            }
            .listRowBackground(Theme.card)
          } else {
            Text("No routines yet. Open Spotter on your iPhone to sync them.").font(.footnote).foregroundStyle(Theme.secondary).listRowBackground(Color.clear)
          }
        }
        Section {
          NavigationLink(destination: CardioHomeView()) {
            VStack(alignment: .leading, spacing: 2) {
              Text("Cardio").font(.system(.headline, design: .rounded))
              if let c = link.cardio { Text("Today \(c.plan.weekDone)/\(c.plan.weekPlanned) · week \(c.plan.week) of \(c.plan.weeks)").font(.caption2).foregroundStyle(Theme.secondary) } else { Text("Plan from your iPhone").font(.caption2).foregroundStyle(Theme.secondary) }
            }
          }
          .accessibilityIdentifier("cardio-home")
        }
        let others = link.routines.filter { $0.id != link.nextRoutine?.id }
        if !others.isEmpty {
          Section("Routines") {
            ForEach(others, id: \.id) { r in
              NavigationLink(value: r.id) { VStack(alignment: .leading) { Text(r.name).lineLimit(2); Text("\(r.exercises.count) exercises").font(.caption2).foregroundStyle(Theme.secondary) } }
            }
          }
        }
        Section {
          Text(SyncState.label(snapshotAt: link.syncedAt, now: Date())).font(.caption2).foregroundStyle(Theme.secondary).listRowBackground(Color.clear)
          if let n = notice { Text(n).font(.caption2).foregroundStyle(Theme.warning).listRowBackground(Color.clear) }
        }
      }
      .navigationTitle("Spotter")
      .navigationDestination(for: Int.self) { id in
        if let r = link.routines.first(where: { $0.id == id }) { RoutinePreviewView(routine: r) { start(r) } }
      }
    }
  }

  private func start(_ r: RoutineSpec) {
    starting = true
    Task {
      await workout.start(routine: r)
      starting = false
    }
  }
}

/// The routine's exercises: what you are about to do.
struct RoutinePreviewView: View {
  let routine: RoutineSpec
  var start: () -> Void
  var body: some View {
    List {
      Section {
        ForEach(routine.exercises, id: \.id) { e in
          VStack(alignment: .leading, spacing: 2) {
            Text(e.name).lineLimit(2).font(.system(.body, design: .rounded).weight(.semibold))
            Text(summary(e)).font(.caption2).foregroundStyle(Theme.secondary)
          }
        }
      }
      Section { Button("Start", action: start).buttonStyle(PrimaryButtonStyle()).listRowBackground(Color.clear).accessibilityIdentifier("start-routine") }
    }
    .navigationTitle(routine.name)
  }

  private func summary(_ e: ExerciseSpec) -> String {
    guard let s = e.sets.first else { return "\(e.repMin)–\(e.repMax) reps" }
    return "\(e.sets.count) × \(s.r) @ \(formatKg(s.w)) kg" + (e.superset == nil ? "" : " · superset")
  }
}
