import SwiftUI
import WatchKit

/// The workout: controls on the left, the set in the middle, the heart rate and then the music on the right, as in the Workout app.
struct WorkoutView: View {
  enum Page { case controls, log, heart, music }
  @Environment(WatchModel.self) private var model
  @Environment(\.look) private var look
  @Environment(\.isLuminanceReduced) private var dimmed
  @State private var page = Page.log

  var body: some View {
    if dimmed {
      GlanceView()
    } else {
      NavigationStack {
        TabView(selection: $page) {
          ControlsPage(page: $page).tag(Page.controls)
          SetPage().tag(Page.log)
          HeartPage().tag(Page.heart)
          NowPlayingView().tag(Page.music)
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        // The system's music page has a title of its own.
        .toolbar { if page != .music { ToolbarItem(placement: .topBarLeading) { HeartBadge() } } }
      }
    }
  }
}

/// Watches up to 42 mm: too low for everything at its normal size, and what doesn't fit would slide under the timer and the clock.
private let small = WKInterfaceDevice.current().screenBounds.height < 224

/// The heart rate in the corner of every page; the clock is in the other.
private struct HeartBadge: View {
  @Environment(WatchModel.self) private var model
  @Environment(\.look) private var look

  var body: some View {
    HStack(spacing: 3) {
      if let bpm = model.tracked?.heart.latest {
        HStack(spacing: 3) {
          Image(systemName: "heart.fill").font(.system(size: 11)).foregroundStyle(look.zone(model.zone))
          Text("\(Int(bpm.rounded()))").font(.system(size: 14, weight: .semibold, design: .rounded)).monospacedDigit()
        }
        .accessibilityElement(children: .ignore).accessibilityLabel("Heart rate \(Int(bpm.rounded()))")
      } else if let s = model.session {
        Text(s.start, style: .timer).font(.system(size: 14, weight: .semibold, design: .rounded)).monospacedDigit().frame(maxWidth: 58, alignment: .leading)
      }
      if model.saver.isOn { Image(systemName: "leaf.fill").font(.system(size: 10)).foregroundStyle(look.warm).accessibilityLabel("Battery saver on") }
    }
    .fixedSize()
  }
}

/// The set to do, or the rest before it.
private struct SetPage: View {
  @Environment(WatchModel.self) private var model
  var body: some View {
    if model.current == nil { AllDoneView() } else if model.isResting { RestPage() } else { LogPage() }
  }
}

// MARK: - the set

private struct LogPage: View {
  @Environment(WatchModel.self) private var model
  @Environment(\.look) private var look
  @State private var asking = false
  @State private var listing = false

  var body: some View {
    if let s = model.session, let p = model.current, let v = model.values {
      let ex = s.exercises[p.ex], set = ex.sets[p.set]
      VStack(spacing: 5) {
        Button { listing = true } label: {
          VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 3) {
              Text(ex.n).font(.system(size: 15, weight: .bold)).lineLimit(1).minimumScaleFactor(0.75)
              Image(systemName: "chevron.down").font(.system(size: 9, weight: .bold)).foregroundStyle(look.quiet)
            }
            Text(detail(s, p, ex, set)).font(.system(size: 12, weight: .medium)).foregroundStyle(look.accent).lineLimit(1).minimumScaleFactor(0.8)
          }
          .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(.plain)
        .accessibilityHint("Shows all exercises")

        NumberPad(kind: set.kind, grid: ex.grid, weight: v.weight, reps: v.reps) { w, r in model.change { d, _, _ in d.weight = w; d.reps = r } } middle: {
          if set.e != nil { EffortRow(effort: v.effort) { e in model.change { d, _, _ in d.effort = e } } }
        } action: {
          Button { if !model.log() { asking = true } } label: { Image(systemName: "checkmark").font(.system(size: 22, weight: .heavy)) }
            .buttonStyle(PadStyle(fill: look.accent, ink: look.onAccent))
            .accessibilityLabel("Log set")
            .accessibilityIdentifier("log")
            .handGestureShortcutIfAvailable()
        }
        .id(set.a)

        if !small { Text(next(s)).font(.system(size: 11)).foregroundStyle(look.quiet).lineLimit(1).minimumScaleFactor(0.8) }
      }
      .padding(.horizontal, 4)
      .padding(.top, small ? 0 : 5)
      .sheet(isPresented: $asking) { ReasonSheet() }
      .sheet(isPresented: $listing) { ExerciseList() }
    }
  }

  private func detail(_ s: WatchSession, _ p: (ex: Int, set: Int), _ ex: WatchExercise, _ set: WatchSet) -> String {
    var out = s.label(ex: p.ex, set: p.set)
    if let a = set.min, let b = set.max { out += a == b ? " · \(a) reps" : " · \(a)–\(b) reps" }
    let n = ex.sets[...p.set].filter { $0.kind == .working }.count - 1
    if set.kind == .working, ex.last.indices.contains(n) { out += " · last \(Show.weight(ex.last[n].w))×\(ex.last[n].r)" }
    return out
  }

  private func next(_ s: WatchSession) -> String {
    guard let n = model.following else { return "Last set" }
    let e = s.exercises[n.ex], target = Show.target(e.sets[n.set])
    return n.ex == model.current?.ex ? "Next: \(target)" : "Next: \(e.n) \(target)"
  }
}

private extension View {
  /// Double tap (index finger and thumb) logs the set, hands free.
  @ViewBuilder func handGestureShortcutIfAvailable() -> some View {
    if #available(watchOS 11.0, *) { handGestureShortcut(.primaryAction) } else { self }
  }
}

/// Weight and reps, moved by the Digital Crown or − and +. The weight only stops at loads the gym has.
struct NumberPad<Middle: View, Action: View>: View {
  let kind: SetKind
  let grid: [Double]
  let weight: Double
  let reps: Int
  let onChange: (Double, Int) -> Void
  @ViewBuilder let middle: Middle
  @ViewBuilder let action: Action

  @Environment(\.look) private var look
  @State private var onReps = false
  @State private var crown = 0.0
  @State private var turned = 0
  @FocusState private var focused: Bool

  var body: some View {
    VStack(spacing: 5) {
      HStack(spacing: 5) {
        cell(weight == 0 ? "BW" : Show.weight(weight), "KG", selected: !onReps) { onReps = false }
        cell("\(reps)", kind == .hold ? "SEC" : "REPS", selected: onReps) { onReps = true }
      }
      .frame(minHeight: small ? 38 : 44, maxHeight: 62)
      .focusable()
      .focused($focused)
      .digitalCrownRotation($crown, from: -10_000, through: 10_000, by: 1, sensitivity: .low, isContinuous: false, isHapticFeedbackEnabled: true)
      .onChange(of: crown) { _, v in
        let at = Int(v.rounded())
        if at != turned { step(at - turned); turned = at }
      }
      .onAppear { focused = true }

      middle

      HStack(spacing: 5) {
        Button { step(-1) } label: { Image(systemName: "minus").font(.system(size: 17, weight: .bold)) }
          .buttonStyle(PadStyle(fill: look.panel)).frame(width: 44)
          .accessibilityLabel(onReps ? "Fewer" : "Lighter")
        action
        Button { step(1) } label: { Image(systemName: "plus").font(.system(size: 17, weight: .bold)) }
          .buttonStyle(PadStyle(fill: look.panel)).frame(width: 44)
          .accessibilityLabel(onReps ? "More" : "Heavier")
      }
      .frame(minHeight: small ? 34 : 38, maxHeight: 46)
    }
  }

  private func step(_ n: Int) {
    if onReps { onChange(weight, max(kind == .hold ? 5 : 1, min(999, reps + n * (kind == .hold ? 5 : 1)))) }
    else { onChange(WeightGrid.moved(weight, by: n, on: grid), reps) }
  }

  private func cell(_ value: String, _ unit: String, selected: Bool, _ tap: @escaping () -> Void) -> some View {
    Button { tap(); focused = true } label: {
      VStack(spacing: -2) {
        Text(value).font(.system(size: small ? 26 : 30, weight: .bold, design: .rounded)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.5)
        Text(unit).font(.system(size: 10, weight: .bold)).foregroundStyle(selected ? look.accent : look.quiet)
      }
      .padding(.horizontal, 4)
    }
    .buttonStyle(PadStyle(fill: selected ? look.accent.opacity(0.18) : look.panel))
    .overlay { if selected { RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(look.accent, lineWidth: 1.5) } }
    .accessibilityLabel("\(value) \(unit.lowercased())")
    .accessibilityAddTraits(selected ? .isSelected : [])
  }
}

/// How many reps were left at the end of the set.
struct EffortRow: View {
  let effort: Int?
  let onPick: (Int) -> Void
  @Environment(\.look) private var look

  var body: some View {
    HStack(spacing: 4) {
      Text("Reps\nleft").font(.system(size: 9, weight: .semibold)).foregroundStyle(look.quiet).fixedSize()
      ForEach(0..<4) { e in
        Button { onPick(e) } label: { Text(["0", "1", "2", "3+"][e]).font(.system(size: 14, weight: .bold, design: .rounded)) }
          .buttonStyle(PadStyle(fill: effort == e ? look.warm : look.panel, ink: effort == e ? .black : .white, radius: 10))
          .accessibilityLabel(["No reps left", "One rep left", "Two reps left", "Three or more reps left"][e])
          .accessibilityAddTraits(effort == e ? .isSelected : [])
      }
    }
    .frame(minHeight: 26, maxHeight: small ? 28 : 32)
  }
}

private struct ReasonSheet: View {
  @Environment(WatchModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @Environment(\.look) private var look

  var body: some View {
    List {
      Text("Heavier than planned and short on reps. What happened?").font(.footnote).foregroundStyle(look.quiet).listRowBackground(Color.clear)
      ForEach(model.deck.live.reasons) { r in
        Button(r.label) { _ = model.log(why: r.id); dismiss() }
      }
    }
  }
}

private struct ExerciseList: View {
  @Environment(WatchModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @Environment(\.look) private var look

  var body: some View {
    if let s = model.session {
      List {
        // A Yellow or Red day: this exercise at last time's weights, or lighter.
        if let i = model.current?.ex, s.exercises[i].canSwitch {
          let full = s.exercises[i].day == "full"
          Button { model.feelGood(!full, exercise: i); dismiss() } label: {
            Label(full ? "This one lighter" : "This one at last time's weights", systemImage: full ? "arrow.down.right" : "bolt.fill").font(.footnote.weight(.semibold)).foregroundStyle(look.warm)
          }
        }
        ForEach(Array(s.exercises.enumerated()), id: \.element.a) { i, e in
        Button { model.pick(exercise: i); dismiss() } label: {
          HStack {
            VStack(alignment: .leading, spacing: 1) {
              Text(e.n).font(.footnote.weight(.semibold)).lineLimit(2)
              Text("\(e.sets.filter { $0.isDone }.count) of \(e.sets.count) sets").font(.caption2).foregroundStyle(look.quiet)
            }
            Spacer()
            if e.isDone { Image(systemName: "checkmark.circle.fill").foregroundStyle(look.accent) }
            else if i == model.current?.ex { Image(systemName: "arrowtriangle.right.fill").font(.caption).foregroundStyle(look.accent) }
          }
        }
        .disabled(e.isDone)
        }
      }
    }
  }
}

// MARK: - the rest

private struct RestPage: View {
  @Environment(WatchModel.self) private var model
  @Environment(\.look) private var look
  @State private var correcting = false

  var body: some View {
    if let s = model.session, let end = s.restEnd, let p = model.current {
      let until = Date(timeIntervalSince1970: end / 1000), e = s.exercises[p.ex], set = e.sets[p.set]
      VStack(spacing: 6) {
        ZStack {
          if model.saver.animates {
            TimelineView(.animation(minimumInterval: 0.25)) { t in
              ring(max(0, until.timeIntervalSince(t.date)) / Double(max(1, s.restTotal ?? 1)))
            }
          } else {
            TimelineView(.periodic(from: .now, by: 5)) { t in ring(max(0, until.timeIntervalSince(t.date)) / Double(max(1, s.restTotal ?? 1))) }
          }
          VStack(spacing: -2) {
            Text("REST").font(.system(size: 10, weight: .bold)).foregroundStyle(look.quiet)
            Text(timerInterval: Date.now...max(until, .now.addingTimeInterval(1)), countsDown: true)
              .font(.system(size: 23, weight: .bold, design: .rounded)).monospacedDigit().multilineTextAlignment(.center).minimumScaleFactor(0.6)
              .frame(width: 74)
          }
        }
        .frame(minHeight: 70, maxHeight: 98)
        HStack(spacing: 5) {
          Button("−15") { model.adjustRest(-15) }.buttonStyle(PadStyle(fill: look.panel))
          Button { model.skipRest() } label: { Image(systemName: "forward.fill") }
            .buttonStyle(PadStyle(fill: look.accent, ink: look.onAccent)).accessibilityLabel("Skip rest").accessibilityIdentifier("skip")
          Button("+15") { model.adjustRest(15) }.buttonStyle(PadStyle(fill: look.panel))
        }
        .font(.system(size: 15, weight: .bold, design: .rounded))
        .frame(minHeight: 30, maxHeight: 38)
        HStack(spacing: 5) {
          VStack(alignment: .leading, spacing: 0) {
            Text(e.n).font(.system(size: 12, weight: .semibold)).lineLimit(1)
            Text("\(s.label(ex: p.ex, set: p.set)) · \(Show.target(set))").font(.system(size: 12, weight: .bold)).foregroundStyle(look.accent).lineLimit(1).minimumScaleFactor(0.7)
          }
          .frame(maxWidth: .infinity, alignment: .leading)
          if model.lastDone != nil {
            Button { correcting = true } label: { Image(systemName: "pencil").font(.system(size: 14, weight: .bold)) }
              .buttonStyle(PadStyle(fill: look.panel, radius: 10)).frame(width: 34, height: 30).accessibilityLabel("Change the last set")
          }
        }
      }
      .padding(.horizontal, 4)
      .sheet(isPresented: $correcting) { if let last = model.lastDone { CorrectSheet(set: last) } }
    }
  }

  private func ring(_ f: Double) -> some View {
    ZStack {
      Circle().stroke(look.panel, lineWidth: 7)
      Circle().trim(from: 0, to: min(1, f)).stroke(look.accent, style: StrokeStyle(lineWidth: 7, lineCap: .round)).rotationEffect(.degrees(-90))
    }
    .padding(4)
  }
}

/// The last set again: its weight, reps and effort.
private struct CorrectSheet: View {
  @Environment(WatchModel.self) private var model
  @Environment(\.dismiss) private var dismiss
  @Environment(\.look) private var look
  let set: WatchSet
  @State private var weight = 0.0
  @State private var reps = 0
  @State private var effort: Int?

  var body: some View {
    let grid = model.session?.position(of: set.a).map { model.session!.exercises[$0.ex].grid } ?? []
    VStack(spacing: 5) {
      NumberPad(kind: set.kind, grid: grid, weight: weight, reps: reps) { weight = $0; reps = $1 } middle: {
        if set.e != nil { EffortRow(effort: effort) { effort = $0 } }
      } action: {
        Button("Save") { model.correct(set, weight: weight, reps: reps, effort: effort); dismiss() }
          .font(.headline).buttonStyle(PadStyle(fill: look.accent, ink: look.onAccent))
      }
    }
    .padding(.horizontal, 4)
    .navigationTitle("Last set")
    .onAppear { weight = set.w; reps = set.r; effort = set.e }
  }
}

private struct AllDoneView: View {
  @Environment(WatchModel.self) private var model
  @Environment(\.look) private var look

  var body: some View {
    VStack(spacing: 8) {
      Image(systemName: "checkmark.seal.fill").font(.system(size: 34)).foregroundStyle(look.accent)
      Text("All sets done").font(.headline)
      Button("Finish workout") { model.finish() }
        .font(.headline).buttonStyle(PadStyle(fill: look.accent, ink: look.onAccent)).frame(height: 44).accessibilityIdentifier("finish")
      Button("Add a set") { model.addSet() }.font(.footnote.weight(.semibold)).buttonStyle(PadStyle(fill: look.panel)).frame(height: 34)
    }
    .padding(.horizontal, 6)
  }
}

// MARK: - the heart

struct HeartPage: View {
  @Environment(WatchModel.self) private var model
  @Environment(\.look) private var look

  var body: some View {
    let t = model.tracked, bpm = t?.heart.latest
    ScrollView {
      VStack(alignment: .leading, spacing: 6) {
        if model.recording == .idle && t != nil {
          Text("Not recording. Allow Health for Spotter in the Watch's Settings to record heart rate and calories.").font(.footnote).foregroundStyle(look.quiet)
        }
        HStack(alignment: .firstTextBaseline, spacing: 4) {
          Text(bpm.map { "\(Int($0.rounded()))" } ?? "--").font(.system(size: 40, weight: .bold, design: .rounded)).monospacedDigit()
          Image(systemName: "heart.fill").font(.system(size: 16)).foregroundStyle(look.zone(model.zone)).symbolEffect(.pulse, isActive: bpm != nil && model.saver.animates)
          Spacer()
          if let z = model.zone { Text("Zone \(z)").font(.system(size: 13, weight: .bold)).foregroundStyle(look.zone(z)) }
        }
        if let t, model.saver.showsGraph {
          HeartChart(points: t.heart.steps(from: t.heart.graphStart(now: Date()), to: Date(), count: 50), color: look.danger).frame(height: 52)
        }
        ZoneBar(zone: model.zone)
        HStack {
          Fact(value: "\(Int(t?.kcal.rounded() ?? 0))", unit: "KCAL")
          Fact(value: t?.heart.average.map { "\(Int($0.rounded()))" } ?? "--", unit: "AVG")
          Fact(value: t?.heart.highest.map { "\(Int($0.rounded()))" } ?? "--", unit: "MAX")
        }
        if let m = t?.metres, m >= 10 { Fact(value: Show.km(m), unit: "KM") }
        if let s = model.session, s.run == nil {
          HStack {
            Text(s.start, style: .timer).font(.system(size: 15, weight: .semibold, design: .rounded)).monospacedDigit()
            Spacer()
            Text("\(s.doneCount)/\(s.workingSets.count) sets").font(.system(size: 13)).foregroundStyle(look.quiet)
          }
        }
        if model.saver.isOn {
          Label(model.lowPower ? "Low Power Mode: saving battery" : "Battery saver on", systemImage: "leaf.fill").font(.caption2).foregroundStyle(look.warm)
        }
      }
      .padding(.horizontal, 6)
    }
  }
}

private struct ZoneBar: View {
  let zone: Int?
  @Environment(\.look) private var look
  var body: some View {
    HStack(spacing: 3) {
      ForEach(1..<6) { z in Capsule().fill(look.zone(z).opacity(z == zone ? 1 : 0.25)).frame(height: z == zone ? 8 : 5) }
    }
    .frame(height: 8)
    .accessibilityHidden(true)
  }
}

struct Fact: View {
  let value: String
  let unit: String
  @Environment(\.look) private var look
  var body: some View {
    VStack(alignment: .leading, spacing: -1) {
      Text(value).font(.system(size: 18, weight: .bold, design: .rounded)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
      Text(unit).font(.system(size: 9, weight: .bold)).foregroundStyle(look.quiet)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .accessibilityElement(children: .combine)
  }
}

// MARK: - controls

private struct ControlsPage: View {
  @Environment(WatchModel.self) private var model
  @Environment(\.look) private var look
  @Binding var page: WorkoutView.Page
  @State private var ending = false

  var body: some View {
    ScrollView {
      LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible())], spacing: 6) {
        pad("End", "xmark", look.danger) { ending = true }.accessibilityIdentifier("end")
        pad(model.recording == .paused ? "Resume" : "Pause", model.recording == .paused ? "play.fill" : "pause.fill", look.warm) { model.togglePause() }
          .disabled(model.recording != .running && model.recording != .paused)
        if let good = model.session?.feelsGood {
          pad(good ? "Lighter" : "I feel good", good ? "arrow.down.right" : "bolt.fill", look.warm) { model.feelGood(!good); page = .log }.accessibilityIdentifier("day")
        }
        pad("Add set", "plus", look.accent) { model.addSet(); page = .log }
        pad("Undo", "arrow.uturn.backward", .white) { model.undo(); page = .log }.disabled(model.lastDone == nil)
        pad("Lock", "drop.fill", .cyan) { page = .log; WKInterfaceDevice.current().enableWaterLock() }
        pad(model.deck.saver ? "Saver on" : "Saver", "leaf.fill", model.deck.saver ? look.warm : .white) { model.setSaver(!model.deck.saver) }
        pad("Music", "music.note", .pink) { page = .music }.accessibilityIdentifier("music")
      }
      .padding(.horizontal, 4)
    }
    .confirmationDialog(title, isPresented: $ending, titleVisibility: .visible) {
      if (model.session?.doneCount ?? 0) > 0 { Button("Finish and save") { model.finish() } }
      Button("Discard workout", role: .destructive) { model.discard() }
      Button("Keep going", role: .cancel) {}
    }
  }

  private var title: String {
    guard let s = model.session else { return "End workout?" }
    let left = s.workingSets.count - s.doneCount
    return s.doneCount == 0 ? "No sets logged yet" : left == 0 ? "All sets done" : left == 1 ? "1 set is still open" : "\(left) sets are still open"
  }

  private func pad(_ name: String, _ icon: String, _ color: Color, _ action: @escaping () -> Void) -> some View { Pad(name: name, icon: icon, color: color, action: action) }
}

/// A button of the controls page.
struct Pad: View {
  let name: String
  let icon: String
  let color: Color
  let action: () -> Void

  var body: some View {
    Button(action: action) {
      VStack(spacing: 3) {
        Image(systemName: icon).font(.system(size: 19, weight: .bold)).foregroundStyle(color)
        Text(name).font(.system(size: 12, weight: .semibold))
      }
    }
    .buttonStyle(PadStyle(fill: color.opacity(0.2)))
    .frame(height: 56)
  }
}

// MARK: - wrist down

/// Always On: what matters at a glance, with nothing that moves.
private struct GlanceView: View {
  @Environment(WatchModel.self) private var model
  @Environment(\.look) private var look

  var body: some View {
    if let s = model.session {
      VStack(alignment: .leading, spacing: 4) {
        if model.isResting, let end = s.restEnd {
          Text("REST").font(.system(size: 11, weight: .bold)).foregroundStyle(look.quiet)
          Text(timerInterval: Date.now...max(Date(timeIntervalSince1970: end / 1000), .now.addingTimeInterval(1)), countsDown: true)
            .font(.system(size: 40, weight: .semibold, design: .rounded)).monospacedDigit()
        }
        if let p = model.current {
          Text(s.exercises[p.ex].n).font(.system(size: 15, weight: .semibold)).lineLimit(2)
          Text(Show.target(s.exercises[p.ex].sets[p.set])).font(.system(size: model.isResting ? 17 : 26, weight: .semibold, design: .rounded)).foregroundStyle(look.accent)
          Text(s.label(ex: p.ex, set: p.set)).font(.caption2).foregroundStyle(look.quiet)
        }
        Spacer(minLength: 0)
        if let b = model.tracked?.heart.latest { Label("\(Int(b.rounded()))", systemImage: "heart").font(.footnote).foregroundStyle(look.quiet) }
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
      .padding(8)
    }
  }
}
