import SwiftUI
import WatchKit

/// A cardio session: controls on the left, what to do now in the middle, the heart and then the music on the right. The same places as in a workout.
struct RunView: View {
  enum Page { case controls, now, heart, music }
  let run: CardioRun
  @Environment(\.isLuminanceReduced) private var dimmed
  @State private var page = Page.now

  var body: some View {
    if dimmed {
      RunGlance(run: run)
    } else {
      NavigationStack {
        TabView(selection: $page) {
          RunControls(page: $page).tag(Page.controls)
          NowPage(run: run).tag(Page.now)
          HeartPage().tag(Page.heart)
          NowPlayingView().tag(Page.music)
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        // The system's music page has a title of its own.
        .toolbar { if page != .music { ToolbarItem(placement: .topBarLeading) { Elapsed(run: run) } } }
      }
    }
  }
}

/// The time moved so far, in the corner of every page.
private struct Elapsed: View {
  let run: CardioRun
  @Environment(WatchModel.self) private var model
  @Environment(\.look) private var look

  var body: some View {
    HStack(spacing: 3) {
      Clock(run: run) { now in
        Text(Show.clock(run.active(now))).font(.system(size: 14, weight: .semibold, design: .rounded)).monospacedDigit()
      }
      if model.saver.isOn { Image(systemName: "leaf.fill").font(.system(size: 10)).foregroundStyle(look.warm).accessibilityLabel("Battery saver on") }
    }
    .fixedSize()
  }
}

/// Redraws on the second of the session, so the iPhone and the Watch turn over together.
private struct Clock<Content: View>: View {
  let run: CardioRun
  @ViewBuilder let content: (Date) -> Content
  var body: some View {
    TimelineView(.periodic(from: run.start.addingTimeInterval(Double(run.pausedMs) / 1000 + 0.02), by: 1)) { t in content(t.date) }
  }
}

private struct NowPage: View {
  let run: CardioRun
  @Environment(WatchModel.self) private var model
  @Environment(\.look) private var look

  var body: some View {
    Clock(run: run) { now in
      let p = run.at(now)
      if p.isOver { over(p) } else { step(p) }
    }
    .padding(.horizontal, 6)
  }

  private func step(_ p: RunPosition) -> some View {
    let bpm = model.tracked?.heart.latest, tint = look.zone(p.step.z)
    return VStack(spacing: 3) {
      HStack(alignment: .firstTextBaseline) {
        Text(p.step.n).font(.system(size: 19, weight: .bold)).foregroundStyle(tint).lineLimit(1).minimumScaleFactor(0.7)
        Spacer(minLength: 4)
        Text(run.round(at: p.index).map { "Round \($0.round)/\($0.of)" } ?? "\(p.index + 1)/\(run.steps.count)").font(.system(size: 12, weight: .semibold)).foregroundStyle(look.quiet).monospacedDigit()
      }
      Text(run.isPaused ? "Paused" : Show.clock(p.secondsLeft))
        .font(.system(size: 46, weight: .bold, design: .rounded)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
        .foregroundStyle(run.isPaused ? look.warm : .white)
        .contentTransition(.identity)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityLabel(run.isPaused ? "Paused" : "\(p.secondsLeft) seconds left")
        .accessibilityIdentifier("left")
      if let lo = p.step.lo, let hi = p.step.hi {
        RangeBar(bpm: bpm, lo: lo, hi: hi, pace: p.step.pace(bpm), tint: tint)
      } else {
        HStack(spacing: 5) {
          Beats(bpm: bpm, color: look.zone(model.zone))
          Spacer()
          Text("Go by effort").font(.system(size: 12, weight: .semibold)).foregroundStyle(look.quiet)
        }
      }
      Spacer(minLength: 0)
      Text(say(p)).font(.system(size: 13, weight: .semibold)).foregroundStyle(model.said == nil ? look.quiet : .white)
        .lineLimit(1).minimumScaleFactor(0.75).frame(maxWidth: .infinity, alignment: .leading)
      StepsBar(run: run, index: p.index, done: Double(p.secondsIn) / Double(max(1, p.step.s)))
    }
  }

  private func say(_ p: RunPosition) -> String {
    if let s = model.said { return s }
    guard let n = p.next else { return "Last part" }
    return "Next: \(n.n) \(Show.clock(n.s))"
  }

  private func over(_ p: RunPosition) -> some View {
    VStack(spacing: 7) {
      Image(systemName: "checkmark.seal.fill").font(.system(size: 30)).foregroundStyle(look.accent)
      Text("All done").font(.headline)
      Text((p.over ?? 0) < 60 ? "\(run.total / 60) min as planned" : "+\(Show.clock(p.over ?? 0)) on top").font(.footnote).foregroundStyle(look.quiet).monospacedDigit()
      Button("Finish") { model.finish() }
        .font(.headline).buttonStyle(PadStyle(fill: look.accent, ink: look.onAccent)).frame(height: 44).accessibilityIdentifier("finish")
      Text("Or keep moving; it still counts.").font(.system(size: 11)).foregroundStyle(look.quiet)
    }
  }
}

private struct Beats: View {
  let bpm: Double?
  let color: Color
  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: 3) {
      Image(systemName: "heart.fill").font(.system(size: 13)).foregroundStyle(color)
      Text(bpm.map { "\(Int($0.rounded()))" } ?? "--").font(.system(size: 22, weight: .bold, design: .rounded)).monospacedDigit()
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(bpm.map { "Heart rate \(Int($0.rounded()))" } ?? "No heart rate yet")
  }
}

/// Where the heart rate should be and where it is.
private struct RangeBar: View {
  let bpm: Double?
  let lo: Int
  let hi: Int
  let pace: RunPace
  let tint: Color
  @Environment(\.look) private var look

  var body: some View {
    VStack(spacing: 2) {
      HStack(alignment: .firstTextBaseline) {
        Beats(bpm: bpm, color: pace == .right ? look.accent : pace == .none ? look.quiet : look.warm)
        Spacer()
        Text("\(lo)–\(hi)").font(.system(size: 15, weight: .semibold, design: .rounded)).monospacedDigit().foregroundStyle(tint).accessibilityLabel("Range \(lo) to \(hi)")
      }
      GeometryReader { g in
        // The range is the middle half, so "a little over" looks like it.
        let w = g.size.width, span = Double(max(1, hi - lo)), at = bpm.map { min(1, max(0, 0.25 + ($0 - Double(lo)) / span * 0.5)) }
        ZStack(alignment: .leading) {
          Capsule().fill(look.panel)
          Capsule().fill(tint.opacity(0.75)).frame(width: w * 0.5).offset(x: w * 0.25)
          if let at { Capsule().fill(.white).frame(width: 5, height: 14).offset(x: (w - 5) * at) }
        }
        .frame(height: 8).frame(maxHeight: .infinity)
      }
      .frame(height: 14)
      .accessibilityHidden(true)
    }
  }
}

/// The whole session: each step as long as it takes, the hard ones higher.
/// The session as the profile of a course, the same picture as on the phone: up where it gets harder, lit up to where you are.
private struct StepsBar: View {
  let run: CardioRun
  let index: Int
  let done: Double
  @Environment(\.look) private var look
  private static let rise: [Double] = [0.24, 0.52, 0.68, 0.84, 1]

  var body: some View {
    Canvas { ctx, size in
      let all = Double(max(1, run.total)), top = 5.0, steps = run.steps
      func rise(_ s: RunStep) -> Double { Self.rise[min(4, max(0, s.z - 1))] }
      let lift = max(1, 0.74 / (steps.map(rise).max() ?? 1))
      func y(_ s: RunStep) -> Double { top + (size.height - top) * (1 - rise(s) * (s.z == 1 ? 1 : lift)) }
      var edges = [0.0]
      for s in steps { edges.append(edges.last! + Double(s.s) / all * size.width) }
      var line = Path(), stops = [Gradient.Stop(color: look.zone(steps[0].z), location: 0)]
      line.move(to: CGPoint(x: 0, y: y(steps[0])))
      for i in 0..<max(0, steps.count - 1) {
        let x = edges[i + 1], d = min(1.8, min(edges[i + 1] - edges[i], edges[i + 2] - edges[i + 1]) * 0.16), a = y(steps[i]), b = y(steps[i + 1])
        line.addLine(to: CGPoint(x: x - d, y: a))
        line.addCurve(to: CGPoint(x: x + d, y: b), control1: CGPoint(x: x, y: a), control2: CGPoint(x: x, y: b))
        stops.append(.init(color: look.zone(steps[i].z), location: (x - d) / size.width))
        stops.append(.init(color: look.zone(steps[i + 1].z), location: (x + d) / size.width))
      }
      line.addLine(to: CGPoint(x: size.width, y: y(steps[steps.count - 1])))
      stops.append(.init(color: look.zone(steps[steps.count - 1].z), location: 1))
      var area = line
      area.addLine(to: CGPoint(x: size.width, y: size.height))
      area.addLine(to: CGPoint(x: 0, y: size.height))
      area.closeSubpath()
      let across = GraphicsContext.Shading.linearGradient(Gradient(stops: stops), startPoint: .zero, endPoint: CGPoint(x: size.width, y: 0))
      let head = edges[index] + (edges[index + 1] - edges[index]) * min(1, max(0, done))
      // The part under way stands out from the ones around it.
      let now = CGRect(x: edges[index], y: y(steps[index]), width: edges[index + 1] - edges[index], height: size.height - y(steps[index]))
      ctx.fill(Path(roundedRect: now, cornerRadius: 1.5), with: .color(look.zone(steps[index].z).opacity(0.35)))
      for (from, to, strength) in [(head, Double(size.width), 0.4), (0, head, 1)] where to > from {
        var c = ctx
        c.clip(to: Path(CGRect(x: from, y: 0, width: to - from, height: size.height)))
        c.opacity = 0.35 * strength
        c.fill(area, with: across)
        c.opacity = strength
        c.stroke(line, with: across, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
      }
      let at = CGPoint(x: min(size.width - 4, max(4, head)), y: y(steps[index]))
      ctx.fill(Path(ellipseIn: CGRect(x: at.x - 5, y: at.y - 5, width: 10, height: 10)), with: .color(.black))
      ctx.fill(Path(ellipseIn: CGRect(x: at.x - 3.5, y: at.y - 3.5, width: 7, height: 7)), with: .color(.white))
    }
    .frame(minHeight: 22, maxHeight: 40)
    .accessibilityHidden(true)
  }
}

private struct RunControls: View {
  @Environment(WatchModel.self) private var model
  @Environment(\.look) private var look
  @Binding var page: RunView.Page
  @State private var ending = false

  var body: some View {
    let run = model.session?.run, paused = run?.isPaused ?? false
    ScrollView {
      LazyVGrid(columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible())], spacing: 6) {
        Pad(name: "End", icon: "xmark", color: look.danger) { ending = true }.accessibilityIdentifier("end")
        Pad(name: paused ? "Resume" : "Pause", icon: paused ? "play.fill" : "pause.fill", color: look.warm) { model.togglePause(); if paused { page = .now } }.accessibilityIdentifier("pause")
        Pad(name: "Skip part", icon: "forward.fill", color: look.accent) { model.skipStep(); page = .now }.disabled(run?.at(Date()).isOver ?? true)
        Pad(name: "Lock", icon: "drop.fill", color: .cyan) { page = .now; WKInterfaceDevice.current().enableWaterLock() }
        Pad(name: model.deck.saver ? "Saver on" : "Saver", icon: "leaf.fill", color: model.deck.saver ? look.warm : .white) { model.setSaver(!model.deck.saver) }
        Pad(name: "Music", icon: "music.note", color: .pink) { page = .music }.accessibilityIdentifier("music")
      }
      .padding(.horizontal, 4)
    }
    .confirmationDialog(title(run), isPresented: $ending, titleVisibility: .visible) {
      if model.session?.isWorthKeeping(Date()) ?? false { Button("Finish and save") { model.finish() } }
      Button("Discard session", role: .destructive) { model.discard() }
      Button("Keep going", role: .cancel) {}
    }
  }

  private func title(_ run: CardioRun?) -> String {
    guard let run else { return "End session?" }
    let now = Date(), p = run.at(now)
    if run.active(now) < CardioRun.least { return "Under a minute is not kept" }
    if p.isOver { return "All done" }
    let left = run.total - run.active(now) - run.skipped
    return left < 60 ? "Almost done" : "\(left / 60) min left"
  }
}

/// Always On: the step and how long it still takes.
private struct RunGlance: View {
  let run: CardioRun
  @Environment(WatchModel.self) private var model
  @Environment(\.look) private var look

  var body: some View {
    Clock(run: run) { now in
      let p = run.at(now)
      VStack(alignment: .leading, spacing: 4) {
        Text(p.isOver ? "All done" : p.step.n).font(.system(size: 20, weight: .semibold)).foregroundStyle(look.accent)
        if run.isPaused {
          Text("Paused").font(.system(size: 34, weight: .semibold, design: .rounded))
        } else if !p.isOver {
          Text(timerInterval: now...now.addingTimeInterval(Double(max(1, p.secondsLeft))), countsDown: true)
            .font(.system(size: 44, weight: .semibold, design: .rounded)).monospacedDigit()
        }
        Spacer(minLength: 0)
        HStack {
          if let b = model.tracked?.heart.latest { Label("\(Int(b.rounded()))", systemImage: "heart") }
          Spacer()
          if let lo = p.step.lo, let hi = p.step.hi, !p.isOver { Text("\(lo)–\(hi)") }
        }
        .font(.footnote).foregroundStyle(look.quiet)
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
    .padding(8)
  }
}
