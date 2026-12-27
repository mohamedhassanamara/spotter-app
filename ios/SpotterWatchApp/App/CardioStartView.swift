import SwiftUI

/// Cardio on the Watch's first page: the session of the plan, else a way to an easy one.
struct CardioRows: View {
  @Environment(WatchModel.self) private var model
  @Environment(\.look) private var look
  let plan: CardioPlan

  var body: some View {
    let today = WatchModel.day(), open = plan.open(on: today), done = plan.doneToday && plan.date == today
    if let s = open.first, let o = s.picked {
      NavigationLink { CardioStartView(plan: plan, session: s) } label: {
        VStack(alignment: .leading, spacing: 2) {
          Text(s.date == today ? "CARDIO TODAY" : "CARDIO FROM \(s.day.uppercased())").font(.system(size: 11, weight: .bold)).foregroundStyle(look.warm)
          Text(o.title(on: plan.machine(s.machine))).font(.headline).lineLimit(2).minimumScaleFactor(0.8)
          Text("\(o.minutes) min · \(plan.machine(s.machine).label)").font(.caption2).foregroundStyle(look.quiet)
        }
        .padding(.vertical, 3)
      }
      .listRowBackground(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(look.warm.opacity(0.14)))
      .accessibilityIdentifier("cardio-today")
      ForEach(open.dropFirst()) { s in
        NavigationLink { CardioStartView(plan: plan, session: s) } label: { row("From \(s.day)", "\(s.picked?.minutes ?? 0) min · \(plan.machine(s.machine).label)", "figure.run") }
      }
    }
    NavigationLink { EasyList(plan: plan) } label: { row("Easy cardio", done ? "Today's session is done" : "20 to 60 min, any machine", done ? "checkmark.circle.fill" : "figure.run") }
      .accessibilityIdentifier("cardio-easy")
  }

  private func row(_ title: String, _ detail: String, _ icon: String) -> some View {
    HStack(spacing: 7) {
      Image(systemName: icon).font(.system(size: 16, weight: .semibold)).foregroundStyle(look.warm).frame(width: 20)
      VStack(alignment: .leading, spacing: 1) {
        Text(title).font(.headline).lineLimit(1)
        Text(detail).font(.caption2).foregroundStyle(look.quiet).lineLimit(2)
      }
    }
  }
}

private struct EasyList: View {
  let plan: CardioPlan
  var body: some View {
    List(plan.easy) { o in
      NavigationLink(o.label) { CardioStartView(plan: plan, session: nil, easy: o) }.font(.headline).accessibilityIdentifier("easy-\(o.id)")
    }
    .navigationTitle("Easy cardio")
  }
}

/// Start at the top; below it what can be changed: how hard, and on what.
struct CardioStartView: View {
  @Environment(WatchModel.self) private var model
  @Environment(\.look) private var look
  let plan: CardioPlan
  let session: PlannedCardio?
  var easy: RunOption?
  @State private var option: String?
  @State private var machine: String?

  private var options: [RunOption] { session?.options ?? [] }
  private var chosen: RunOption? { easy ?? options.first { $0.id == option } ?? session?.picked }
  private var on: Machine { plan.machine(machine ?? session?.machine ?? model.lastMachine ?? "") }

  var body: some View {
    if let o = chosen {
      let m = on, steps = o.steps(on: m)
      List {
        VStack(alignment: .leading, spacing: 8) {
          VStack(alignment: .leading, spacing: 1) {
            Text(o.title(on: m)).font(.headline).lineLimit(2)
            Text("\(o.minutes) min · \(m.label)").font(.caption2).foregroundStyle(look.quiet)
          }
          Button { model.start(plan, o, on: m, key: session?.key) } label: { Label("Start", systemImage: "play.fill").font(.headline) }
            .buttonStyle(PadStyle(fill: look.accent, ink: look.onAccent)).frame(height: 42).accessibilityIdentifier("cardio-start")
        }
        .listRowBackground(Color.clear)
        .listRowInsets(EdgeInsets(top: 0, leading: 4, bottom: 4, trailing: 4))
        if options.count > 1 {
          Section("How hard") { ForEach(options) { x in pick(x.label, "\(x.minutes) min", x.id == o.id) { option = x.id } } }
        }
        Section("On") { ForEach(plan.ordered) { x in pick(x.label, nil, x.id == m.id) { machine = x.id } } }
        Section("Parts") {
          ForEach(Array(short(steps).enumerated()), id: \.offset) { _, s in
            HStack {
              RoundedRectangle(cornerRadius: 2).fill(look.zone(s.z)).frame(width: 4, height: 24)
              VStack(alignment: .leading, spacing: 0) {
                Text(s.n).font(.footnote.weight(.semibold))
                if let lo = s.lo, let hi = s.hi { Text("\(lo)–\(hi) bpm").font(.caption2).foregroundStyle(look.quiet) } else { Text("By effort").font(.caption2).foregroundStyle(look.quiet) }
              }
              Spacer()
              Text(s.time).font(.footnote).monospacedDigit().foregroundStyle(look.quiet)
            }
          }
        }
      }
      .navigationTitle("Cardio")
    }
  }

  private func pick(_ title: String, _ detail: String?, _ selected: Bool, _ tap: @escaping () -> Void) -> some View {
    Button(action: tap) {
      HStack {
        VStack(alignment: .leading, spacing: 0) {
          Text(title).font(.footnote.weight(.semibold))
          if let detail { Text(detail).font(.caption2).foregroundStyle(look.quiet) }
        }
        Spacer()
        if selected { Image(systemName: "checkmark").font(.footnote.weight(.bold)).foregroundStyle(look.accent) }
      }
    }
    .accessibilityAddTraits(selected ? .isSelected : [])
  }

  private struct Line { var n: String; var z: Int; var lo: Int?; var hi: Int?; var time: String }

  /// Repeats of the same pair of steps are said once: "8 × 1:00".
  private func short(_ steps: [RunStep]) -> [Line] {
    var out: [Line] = [], i = 0
    func line(_ s: RunStep, _ n: Int) -> Line { Line(n: s.n, z: s.z, lo: s.lo, hi: s.hi, time: n > 1 ? "\(n) × \(Show.clock(s.s))" : Show.clock(s.s)) }
    while i < steps.count {
      var n = 1
      if i + 1 < steps.count { while i + 2 * n + 1 < steps.count, steps[i + 2 * n] == steps[i], steps[i + 2 * n + 1] == steps[i + 1] { n += 1 } }
      if n > 1 {
        out += [line(steps[i], n), line(steps[i + 1], n)]
        i += 2 * n
      } else {
        out.append(line(steps[i], 1))
        i += 1
      }
    }
    return out
  }
}

extension CardioPlan {
  func machine(_ id: String) -> Machine {
    machines.first { $0.id == id } ?? ordered.first ?? Machine(id: "treadmill", label: "Treadmill", activity: "running", indoor: true, offset: 0, plan: false, run: true)
  }
}
