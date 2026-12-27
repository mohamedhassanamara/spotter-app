import SwiftUI

/// Before a workout: the next one with its Start, the others below, and the battery saver.
struct HomeView: View {
  @Environment(WatchModel.self) private var model
  @Environment(\.look) private var look

  var body: some View {
    NavigationStack {
      List {
        if let next = model.deck.plan?.ordered.first {
          NextCard(routine: next)
            .listRowBackground(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(look.accent.opacity(0.16)))
          if let c = model.deck.plan?.cardio { CardioRows(plan: c) }
          ForEach(model.deck.plan?.ordered.dropFirst().map { $0 } ?? []) { r in
            NavigationLink { RoutineView(routine: r) } label: {
              VStack(alignment: .leading, spacing: 1) {
                Text(r.name).font(.headline).lineLimit(1)
                Text("\(r.setCount) sets · \(r.minutes) min").font(.caption2).foregroundStyle(look.quiet)
              }
            }
          }
          Toggle(isOn: Binding(get: { model.deck.saver }, set: { model.setSaver($0) })) {
            VStack(alignment: .leading, spacing: 1) {
              Label("Battery saver", systemImage: "leaf.fill").font(.footnote.weight(.semibold))
              Text("On from start to end of a workout").font(.caption2).foregroundStyle(look.quiet)
            }
          }
        } else {
          if let c = model.deck.plan?.cardio { CardioRows(plan: c) }
          VStack(alignment: .leading, spacing: 6) {
            Image(systemName: "iphone.gen3").font(.title2).foregroundStyle(look.accent)
            Text("Open Spotter on your iPhone").font(.headline)
            Text("Your workouts appear here. After that you can train without it.").font(.footnote).foregroundStyle(look.quiet)
          }
          .padding(.vertical, 6)
        }
      }
      .navigationTitle("Spotter")
      .toolbar {
        if let s = streak, s > 0 {
          ToolbarItem(placement: .topBarLeading) {
            Label("\(s)", systemImage: "flame.fill").labelStyle(.titleAndIcon).font(.footnote.weight(.bold)).foregroundStyle(look.streak)
              .accessibilityLabel("Streak: \(s) days")
          }
        }
      }
    }
  }

  private var streak: Int? {
    model.deck.plan?.streak.map { SpotterWidgetData.Streak(days: $0.days, day: $0.day, trained: $0.trained, chance: $0.chance, trainedDays: $0.trainedDays).days(on: Date()) }
  }
}

private struct NextCard: View {
  @Environment(WatchModel.self) private var model
  @Environment(\.look) private var look
  let routine: Routine

  var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      VStack(alignment: .leading, spacing: 1) {
        Text("NEXT").font(.system(size: 11, weight: .bold)).foregroundStyle(look.accent)
        Text(routine.name).font(.title3.weight(.bold)).lineLimit(1).minimumScaleFactor(0.7)
        Text("\(routine.exercises.count) exercises · \(routine.setCount) sets · \(routine.minutes) min").font(.caption2).foregroundStyle(look.quiet)
      }
      Button { model.start(routine) } label: { Label("Start", systemImage: "play.fill").font(.headline) }
        .buttonStyle(PadStyle(fill: look.accent, ink: look.onAccent))
        .frame(height: 42)
        .accessibilityIdentifier("start")
    }
    .padding(.vertical, 6)
  }
}

struct RoutineView: View {
  @Environment(WatchModel.self) private var model
  @Environment(\.look) private var look
  let routine: Routine

  var body: some View {
    List {
      Button { model.start(routine) } label: { Label("Start", systemImage: "play.fill").font(.headline) }
        .buttonStyle(PadStyle(fill: look.accent, ink: look.onAccent))
        .frame(height: 42)
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets())
      ForEach(routine.exercises, id: \.k) { e in
        VStack(alignment: .leading, spacing: 1) {
          Text(e.n).font(.footnote.weight(.semibold)).lineLimit(2)
          let work = e.sets.filter { $0.kind != .warmup }
          if let s = work.first { Text("\(work.count) × \(Show.target(s))").font(.caption2).foregroundStyle(look.quiet) }
        }
      }
    }
    .navigationTitle(routine.name)
  }
}
