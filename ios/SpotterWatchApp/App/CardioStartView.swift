import SwiftUI

/// Cardio on the Watch's first page: the session of the plan (or an easy one) with its Start, like the next workout; below it the other ways.
struct CardioRows: View {
  @Environment(WatchModel.self) private var model
  @Environment(\.look) private var look
  let plan: CardioPlan

  var body: some View {
    let today = WatchModel.day(), open = plan.open(on: today), done = plan.doneToday && plan.date == today
    if let s = plan.offer(on: today), let o = s.picked {
      card(s.date == today ? "CARDIO TODAY" : s.date < today ? "CARDIO FROM \(s.day.uppercased())" : "NEXT CARDIO, \(s.day.uppercased())", o, on: plan.machine(s.machine), key: s.key)
      NavigationLink { CardioStartView(plan: plan, session: s) } label: { row("Session options", "Effort, machine, parts", "slider.horizontal.3") }
        .accessibilityIdentifier("cardio-today")
      ForEach(open.dropFirst()) { s in
        NavigationLink { CardioStartView(plan: plan, session: s) } label: { row("From \(s.day)", "\(s.picked?.minutes ?? 0) min · \(plan.machine(s.machine).label)", "figure.run") }
      }
    } else if !done, let o = plan.usual {
      card("CARDIO", o, on: plan.machine(model.lastMachine ?? ""), key: nil)
    }
    if let week = plan.week, !(plan.days ?? []).isEmpty {
      NavigationLink { WeekList(plan: plan) } label: { row("Week plan", "\(week.done) of \(week.planned) done", "calendar") }
        .accessibilityIdentifier("cardio-week")
    }
    NavigationLink { EasyList(plan: plan) } label: { row("Easy cardio", done ? "Today's session is done" : "20 to 60 min, any machine", done ? "checkmark.circle.fill" : "figure.run") }
      .accessibilityIdentifier("cardio-easy")
  }

  private func card(_ over: String, _ o: RunOption, on m: Machine, key: String?) -> some View {
    VStack(alignment: .leading, spacing: 8) {
      VStack(alignment: .leading, spacing: 1) {
        Text(over).font(.system(size: 11, weight: .bold)).foregroundStyle(look.warm).lineLimit(1).minimumScaleFactor(0.7)
        Text(o.title(on: m)).font(.title3.weight(.bold)).lineLimit(2).minimumScaleFactor(0.7)
        Text("\(o.minutes) min · \(m.label)").font(.caption2).foregroundStyle(look.quiet)
      }
      Button { model.start(plan, o, on: m, key: key) } label: { Label("Start", systemImage: "play.fill").font(.headline) }
        .buttonStyle(PadStyle(fill: look.accent, ink: look.onAccent))
        .frame(height: 42)
        .accessibilityIdentifier("cardio-go")
    }
    .padding(.vertical, 6)
    .listRowBackground(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(look.warm.opacity(0.14)))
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

/// The week of the plan: what is done, what is coming; a tap opens a session with its Start.
private struct WeekList: View {
  @Environment(\.look) private var look
  let plan: CardioPlan

  var body: some View {
    let today = WatchModel.day()
    List {
      ForEach(plan.days ?? []) { d in
        if let s = plan.startable(d, on: today) {
          NavigationLink { CardioStartView(plan: plan, session: s) } label: { line(d, today, "play.circle.fill", look.accent) }.accessibilityIdentifier("day-\(d.key)")
        } else {
          line(d, today, d.done == true ? "checkmark.circle.fill" : d.skipped == true ? "minus.circle" : "flag.checkered", d.done == true ? look.accent : look.quiet)
        }
      }
    }
    .navigationTitle(plan.week.map { "Week \($0.n) of \($0.of)" } ?? "Week plan")
  }

  private func line(_ d: CardioDay, _ today: String, _ icon: String, _ color: Color) -> some View {
    HStack(spacing: 7) {
      VStack(alignment: .leading, spacing: 1) {
        Text(d.date == today ? "TODAY" : d.day.uppercased()).font(.system(size: 11, weight: .bold)).foregroundStyle(d.date == today ? look.warm : look.quiet)
        Text(d.title).font(.footnote.weight(.semibold)).lineLimit(2)
        Text(d.skipped == true ? "Skipped" : "\(d.minutes) min").font(.caption2).foregroundStyle(look.quiet)
      }
      Spacer(minLength: 0)
      Image(systemName: icon).font(.system(size: 18, weight: .semibold)).foregroundStyle(color).accessibilityHidden(d.done != true)
    }
    .padding(.vertical, 2)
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
