import Charts
import SwiftUI

/// Heart rate over the workout. Moments without a reading are gaps.
struct HeartChart: View {
  let points: [Int]
  let color: Color

  private struct Dot: Identifiable { let id: Int; let bpm: Int; let run: Int }
  private var dots: [Dot] {
    var run = 0, out: [Dot] = []
    for (i, b) in points.enumerated() { if b > 0 { out.append(Dot(id: i, bpm: b, run: run)) } else { run += 1 } }
    return out
  }

  var body: some View {
    let d = dots, low = (d.map { $0.bpm }.min() ?? 60) - 5, high = (d.map { $0.bpm }.max() ?? 120) + 5
    if d.count > 1 {
      Chart(d) { p in
        AreaMark(x: .value("Time", p.id), yStart: .value("Low", low), yEnd: .value("Heart rate", p.bpm), series: .value("Part", p.run))
          .foregroundStyle(LinearGradient(colors: [color.opacity(0.45), color.opacity(0)], startPoint: .top, endPoint: .bottom))
        LineMark(x: .value("Time", p.id), y: .value("Heart rate", p.bpm), series: .value("Part", p.run))
          .foregroundStyle(color).lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
      }
      .chartYScale(domain: low...max(high, low + 20))
      .chartXAxis(.hidden)
      .chartYAxis { AxisMarks(position: .trailing, values: .automatic(desiredCount: 2)) { AxisValueLabel().font(.system(size: 9)) } }
      .accessibilityLabel("Heart rate graph, \(low + 5) to \(high - 5) beats per minute")
    } else {
      Text("Not enough readings for a graph yet").font(.caption2).foregroundStyle(.secondary).frame(maxWidth: .infinity, maxHeight: .infinity)
    }
  }
}

struct SummaryView: View {
  @Environment(WatchModel.self) private var model
  @Environment(\.look) private var look
  let done: Finished

  var body: some View {
    let s = done.session, end = model.deck.ending(of: s.sid ?? s.id) ?? model.deck.ending(of: s.id)
    ScrollView {
      VStack(alignment: .leading, spacing: 8) {
        HStack(spacing: 6) {
          Image(systemName: "checkmark.circle.fill").font(.title3).foregroundStyle(look.accent)
          VStack(alignment: .leading, spacing: 0) {
            Text(s.run.map { $0.active(done.end) * 2 < $0.total ? "Cardio saved" : "Cardio done" } ?? "Workout done").font(.headline)
            Text(s.name).font(.caption2).foregroundStyle(look.quiet)
          }
        }
        HStack {
          if let run = s.run {
            Fact(value: Show.clock(run.active(done.end)), unit: "TIME")
            Fact(value: "\(min(100, run.active(done.end) * 100 / max(1, run.total)))%", unit: "OF PLAN")
            if let m = done.metres, m >= 10 { Fact(value: Show.km(m), unit: "KM") }
          } else {
            Fact(value: Show.clock(Int(done.end.timeIntervalSince(s.start))), unit: "TIME")
            Fact(value: "\(s.doneCount)", unit: "SETS")
            Fact(value: "\(Int(s.volume.rounded()))", unit: "KG")
          }
        }
        if done.recorded {
          HeartChart(points: done.heart.steps(from: done.heart.first ?? s.start, to: done.end, count: 50), color: look.danger).frame(height: 60)
          HStack {
            Fact(value: done.heart.average.map { "\(Int($0.rounded()))" } ?? "--", unit: "AVG BPM")
            Fact(value: done.heart.highest.map { "\(Int($0.rounded()))" } ?? "--", unit: "MAX")
            Fact(value: "\(Int(done.kcal.rounded()))", unit: "KCAL")
          }
          zones
        }
        if let e = end, e.finished { earned(e) }
        health
        Button("Done") { model.finished = nil }
          .font(.headline).buttonStyle(PadStyle(fill: look.accent, ink: look.onAccent)).frame(height: 42).accessibilityIdentifier("done")
      }
      .padding(.horizontal, 6)
    }
  }

  @ViewBuilder private var zones: some View {
    let z = done.heart.zoneSeconds, all = z.reduce(0, +)
    if all > 0 {
      VStack(spacing: 3) {
        ForEach((0..<5).reversed(), id: \.self) { i in
          HStack(spacing: 5) {
            Text("Z\(i + 1)").font(.system(size: 10, weight: .bold)).foregroundStyle(look.quiet).frame(width: 18, alignment: .leading)
            GeometryReader { g in Capsule().fill(look.zone(i + 1)).frame(width: max(3, g.size.width * z[i] / all)) }.frame(height: 6)
            Text(Show.clock(Int(z[i]))).font(.system(size: 10, weight: .medium)).monospacedDigit().frame(width: 38, alignment: .trailing)
          }
        }
      }
    }
  }

  private func earned(_ e: Ending) -> some View {
    VStack(alignment: .leading, spacing: 3) {
      if let xp = e.xp, xp > 0 { Label("+\(xp) XP", systemImage: "bolt.fill").foregroundStyle(look.warm) }
      if let p = e.prs, p > 0 { Label(p == 1 ? "1 new record" : "\(p) new records", systemImage: "trophy.fill").foregroundStyle(look.warm) }
      if let l = e.level { Label("Level \(l)", systemImage: "arrow.up.circle.fill").foregroundStyle(look.accent) }
      if let r = e.rank { Label(r, systemImage: "shield.fill").foregroundStyle(look.accent) }
      if let d = e.streak, d > 0 { Label("\(d)-day streak", systemImage: "flame.fill").foregroundStyle(look.streak) }
    }
    .font(.footnote.weight(.semibold))
  }

  @ViewBuilder private var health: some View {
    Group {
      switch done.saved {
      case nil: Label("Saving to Health…", systemImage: "heart.text.square")
      case true?: Label(done.recorded ? "Saved to Health" : "Your iPhone saves it to Health", systemImage: "heart.text.square.fill")
      case false?: Label("Your iPhone saves this one to Health", systemImage: "iphone.gen3")
      }
    }
    .font(.caption2).foregroundStyle(look.quiet)
  }
}
