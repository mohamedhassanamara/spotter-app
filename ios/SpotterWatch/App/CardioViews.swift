import SwiftUI
#if canImport(WatchCore)
import WatchCore
#endif
import WatchKit

private func dayLabel(_ iso: String) -> String {
  let names = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
  let parts = iso.split(separator: "-").compactMap { Int($0) }
  guard parts.count == 3 else { return iso }
  var comps = DateComponents(); comps.year = parts[0]; comps.month = parts[1]; comps.day = parts[2]
  guard let d = Calendar(identifier: .gregorian).date(from: comps) else { return iso }
  let wd = (Calendar(identifier: .gregorian).component(.weekday, from: d) + 5) % 7
  return "\(names[wd]) \(parts[2])"
}

private func statusText(_ d: CardioDay) -> String {
  switch d.status {
  case "done": return "Done ✓"
  case "moved": return "Moved to \(d.movedTo.map(dayLabel) ?? "another day") ✓"
  case "missed": return "Still to do"
  case "skipped": return "Skipped"
  case "planned": return "Planned"
  default: return "Rest"
  }
}

private func statusColor(_ s: String) -> Color {
  switch s {
  case "done", "moved": return Theme.mint
  case "missed": return Theme.warning
  case "skipped", "rest": return Theme.secondary
  default: return Color.white
  }
}

/// Cardio on the Watch: the plan's progress ("Today 3/8"), today's session with its steps behind an ⓘ, the whole week, and what is still to do.
struct CardioHomeView: View {
  @EnvironmentObject var link: PhoneLink
  @State private var showSteps: CardioSessionSpec?

  var body: some View {
    if let c = link.cardio {
      List {
        Section {
          VStack(alignment: .leading, spacing: 4) {
            Text(c.plan.title).font(.system(.headline, design: .rounded)).lineLimit(2)
            Text("Week \(c.plan.week) of \(c.plan.weeks) · \(c.plan.phase)").font(.caption2).foregroundStyle(Theme.secondary)
            ProgressView(value: c.plan.planned == 0 ? 0 : Double(c.plan.done) / Double(c.plan.planned)).tint(Theme.mint)
            Text("Today \(c.plan.weekDone)/\(c.plan.weekPlanned)").font(.caption.weight(.semibold)).foregroundStyle(Theme.mint)
          }
          .listRowBackground(Theme.card)
        }
        if let today = c.todaySession, let spec = today.session {
          Section("Today") {
            VStack(alignment: .leading, spacing: 6) {
              HStack {
                Text(spec.title).font(.system(.body, design: .rounded).weight(.bold)).lineLimit(2)
                Spacer(minLength: 0)
                Button { showSteps = spec } label: { Image(systemName: "info.circle") }.buttonStyle(.plain).accessibilityLabel("Steps")
              }
              Text("\(spec.minutes) min").font(.caption2).foregroundStyle(Theme.secondary)
              NavigationLink("Start") { CardioSetupView(spec: spec) }.buttonStyle(PrimaryButtonStyle()).accessibilityIdentifier("cardio-start")
            }
            .listRowBackground(Theme.card)
          }
        } else if c.stillToDo.isEmpty {
          Text("Rest day").font(.footnote).foregroundStyle(Theme.secondary).listRowBackground(Color.clear)
        }
        if !c.stillToDo.isEmpty {
          Section("Still to do") {
            ForEach(c.stillToDo, id: \.date) { d in
              if let spec = d.session {
                NavigationLink { CardioSetupView(spec: spec, canSkip: true) } label: {
                  VStack(alignment: .leading) { Text(spec.title).lineLimit(2); Text("\(dayLabel(d.date)) · \(spec.minutes) min").font(.caption2).foregroundStyle(Theme.warning) }
                }
              }
            }
          }
        }
        Section {
          NavigationLink("View plan") { CardioPlanView() }.accessibilityIdentifier("cardio-view-plan")
        }
        Section {
          Text(SyncState.label(snapshotAt: link.syncedAt, now: Date())).font(.caption2).foregroundStyle(Theme.secondary).listRowBackground(Color.clear)
          if let n = SyncState.text(SyncState.notice(snapshotAt: link.syncedAt, recommendationAt: c.readinessDate, now: Date())) { Text(n).font(.caption2).foregroundStyle(Theme.warning).listRowBackground(Color.clear) }
        }
      }
      .navigationTitle("Cardio")
      .sheet(item: Binding(get: { showSteps.map { StepsItem(spec: $0) } }, set: { if $0 == nil { showSteps = nil } })) { item in StepsSheet(spec: item.spec) }
    } else {
      VStack(spacing: 8) {
        Text("No cardio plan yet").font(.headline)
        Text("Build one in Spotter on your iPhone, then it appears here.").font(.footnote).foregroundStyle(Theme.secondary).multilineTextAlignment(.center)
      }
      .navigationTitle("Cardio")
    }
  }
}

struct StepsItem: Identifiable { let spec: CardioSessionSpec; var id: String { spec.key } }

/// The session's steps (of the recommended variant) as a list: what is coming.
struct StepsSheet: View {
  let spec: CardioSessionSpec
  var body: some View {
    List {
      if let v = spec.recommendedVariant {
        ForEach(Array(v.blocks.enumerated()), id: \.offset) { _, b in
          if b.reps > 1 { Text("\(b.reps) ×").font(.caption2.weight(.bold)).foregroundStyle(Theme.secondary) }
          ForEach(Array(b.steps.enumerated()), id: \.offset) { _, s in
            HStack {
              RoundedRectangle(cornerRadius: 2).fill(Theme.zones[min(4, max(0, s.z - 1))]).frame(width: 4, height: 22)
              Text(s.l).lineLimit(1)
              Spacer(minLength: 0)
              Text(formatClock(s.s)).font(.caption2).foregroundStyle(Theme.secondary).monospacedDigit()
            }
          }
        }
      }
    }
    .navigationTitle(spec.title)
  }
}

/// Monday to Sunday with the state of every day.
struct CardioPlanView: View {
  @EnvironmentObject var link: PhoneLink
  var body: some View {
    List {
      if let c = link.cardio {
        ForEach(c.days, id: \.date) { d in
          HStack {
            VStack(alignment: .leading, spacing: 1) {
              Text(dayLabel(d.date)).font(.system(.body, design: .rounded).weight(d.date == c.today ? .bold : .regular)).foregroundStyle(d.date == c.today ? Theme.mint : Theme.text)
              if let s = d.session { Text("\(s.title) · \(s.minutes) min").font(.caption2).foregroundStyle(Theme.secondary).lineLimit(1) }
            }
            Spacer(minLength: 0)
            Text(statusText(d)).font(.caption2.weight(.semibold)).foregroundStyle(statusColor(d.status)).multilineTextAlignment(.trailing)
          }
        }
      }
    }
    .navigationTitle("Week")
  }
}

/// Machine, then intensity, then Start.
struct CardioSetupView: View {
  @EnvironmentObject var link: PhoneLink
  @EnvironmentObject var cardio: CardioController
  let spec: CardioSessionSpec
  var canSkip = false
  @State private var machine: String
  @State private var variantId: String
  @State private var starting = false
  @State private var confirmSkip = false
  @Environment(\.dismiss) private var dismiss

  init(spec: CardioSessionSpec, canSkip: Bool = false) {
    self.spec = spec
    self.canSkip = canSkip
    _machine = State(initialValue: spec.modality)
    _variantId = State(initialValue: spec.recommendedVariant?.id ?? "planned")
  }

  private static let names = ["outdoorRun": "Outdoor run", "treadmill": "Treadmill", "bike": "Indoor bike", "stairMachine": "Stair machine", "elliptical": "Elliptical"]
  private var machines: [String] { let m = link.cardio?.machines ?? []; return m.isEmpty ? [spec.modality] : m }
  private var variant: VariantSpec? { spec.variants.first { $0.id == variantId } ?? spec.recommendedVariant }

  var body: some View {
    List {
      Section("Where") {
        ForEach(machines, id: \.self) { m in
          Button { machine = m } label: { HStack { Text(Self.names[m] ?? m); Spacer(); if machine == m { Image(systemName: "checkmark").foregroundStyle(Theme.mint) } } }
        }
      }
      Section("How hard") {
        ForEach(spec.variants, id: \.id) { v in
          Button { variantId = v.id } label: {
            VStack(alignment: .leading, spacing: 2) {
              HStack {
                Text(v.label).font(.system(.body, design: .rounded).weight(.semibold)).lineLimit(2)
                Spacer(minLength: 0)
                if variantId == v.id { Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.mint) }
              }
              Text("\(v.minutes) min" + (v.loadPct == 0 ? "" : " · load \(v.loadPct > 0 ? "+" : "")\(v.loadPct)%") + (v.recommended == true ? " · recommended" : "")).font(.caption2).foregroundStyle(Theme.secondary)
              if let w = v.why { Text(w).font(.caption2).foregroundStyle(Theme.secondary) }
              if let w = v.warning { Text(w).font(.caption2).foregroundStyle(Theme.warning) }
            }
          }
          .buttonStyle(.plain)
        }
      }
      Section {
        Button("Start") { start() }.buttonStyle(PrimaryButtonStyle()).disabled(starting || variant == nil).listRowBackground(Color.clear).accessibilityIdentifier("cardio-go")
        if canSkip || true {
          Button("Skip this session") { confirmSkip = true }.font(.footnote).foregroundStyle(Theme.secondary).listRowBackground(Color.clear)
        }
      }
    }
    .navigationTitle(spec.title)
    .confirmationDialog("Skip this session?", isPresented: $confirmSkip, titleVisibility: .visible) {
      Button("Skip it", role: .destructive) { link.skipCardio(key: spec.key); dismiss() }
      Button("Keep it", role: .cancel) {}
    }
  }

  private func start() {
    guard let v = variant, let c = link.cardio else { return }
    starting = true
    Task {
      await cardio.start(spec: spec, variant: v, modality: machine, zones: c.zones(for: machine))
      starting = false
    }
  }
}

/// The running session, in pages: the step with its countdown and heart rate; controls; stats.
struct CardioSessionView: View {
  @EnvironmentObject var cardio: CardioController
  @Environment(\.isLuminanceReduced) private var dimmed

  var body: some View {
    if let s = cardio.session {
      let p = s.position(active: cardio.active)
      if dimmed {
        VStack(spacing: 4) {
          Text(formatClock(p.secondsLeft)).font(.system(size: 38, weight: .semibold, design: .rounded)).monospacedDigit()
          Text(cardio.heartRate.map { "\(Int($0.rounded())) bpm" } ?? "–").font(.system(size: 22, design: .rounded))
          Text(p.step.label).font(.footnote).foregroundStyle(Theme.secondary)
        }
      } else {
        TabView {
          CardioMainPage(session: s, position: p)
          CardioControlsPage()
          CardioStatsPage(session: s)
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
      }
    }
  }
}

struct CardioMainPage: View {
  @EnvironmentObject var cardio: CardioController
  let session: CardioSession
  let position: CardioSession.Position

  private var zoneColor: Color { Theme.zones[min(4, max(0, position.step.zone - 1))] }
  private var hrColor: Color { cardio.zoneStatus == "in" ? Theme.mint : (cardio.zoneStatus == "none" ? Theme.text : Theme.warning) }

  var body: some View {
    VStack(spacing: 2) {
      Text(position.finished ? "Time's up" : position.step.label).font(.system(size: 15, weight: .bold, design: .rounded)).lineLimit(1).foregroundStyle(zoneColor)
      ZStack {
        Circle().stroke(Theme.raised, lineWidth: 6)
        Circle().trim(from: 0, to: position.step.seconds == 0 ? 1 : Double(position.secondsIn) / Double(position.step.seconds)).stroke(zoneColor, style: StrokeStyle(lineWidth: 6, lineCap: .round)).rotationEffect(.degrees(-90))
        Text(formatClock(position.secondsLeft)).font(.system(size: 34, weight: .semibold, design: .rounded)).monospacedDigit()
      }
      .frame(width: 96, height: 96)
      HStack(spacing: 4) {
        Image(systemName: "heart.fill").font(.system(size: 12)).foregroundStyle(Theme.danger)
        Text(cardio.heartRate.map { "\(Int($0.rounded()))" } ?? "–").font(.system(size: 22, weight: .bold, design: .rounded)).foregroundStyle(hrColor).monospacedDigit()
        if let lo = position.step.low, let hi = position.step.high { Text("\(lo)–\(hi)").font(.system(size: 12)).foregroundStyle(Theme.secondary) } else { Text("by effort").font(.system(size: 12)).foregroundStyle(Theme.secondary) }
      }
      if session.modality != "outdoorRun" && session.modality != "treadmill" {
        HStack(spacing: 8) {
          Button { cardio.adjustLevel(by: -1) } label: { Image(systemName: "minus") }.buttonStyle(.plain).frame(width: 36, height: 28)
          Text("Level \(session.level.map { String(Int($0)) } ?? "–")").font(.system(size: 12)).foregroundStyle(Theme.secondary)
          Button { cardio.adjustLevel(by: 1) } label: { Image(systemName: "plus") }.buttonStyle(.plain).frame(width: 36, height: 28)
        }
      } else if let n = position.next {
        Text("Next: \(n.label)").font(.system(size: 11)).foregroundStyle(Theme.secondary).lineLimit(1)
      }
    }
  }
}

struct CardioControlsPage: View {
  @EnvironmentObject var cardio: CardioController
  @State private var confirmEnd = false
  var body: some View {
    VStack(spacing: 6) {
      Button { cardio.stage == .paused ? cardio.resume() : cardio.pause() } label: { Label(cardio.stage == .paused ? "Resume" : "Pause", systemImage: cardio.stage == .paused ? "play.fill" : "pause.fill") }.buttonStyle(QuietButtonStyle())
      HStack(spacing: 6) {
        Button { cardio.skipStep() } label: { Image(systemName: "forward.end.fill") }.buttonStyle(QuietButtonStyle()).accessibilityLabel("Skip step")
        Button { WKInterfaceDevice.current().enableWaterLock() } label: { Image(systemName: "drop.fill") }.buttonStyle(QuietButtonStyle()).accessibilityLabel("Lock")
      }
      Button { confirmEnd = true } label: { Label("End", systemImage: "xmark") }.buttonStyle(PrimaryButtonStyle(color: Theme.danger, fg: .white))
    }
    .padding(.horizontal, 4)
    .confirmationDialog("End session?", isPresented: $confirmEnd, titleVisibility: .visible) {
      Button("Save workout") { cardio.end(save: true) }
      Button("Discard", role: .destructive) { cardio.end(save: false) }
      Button("Keep going", role: .cancel) {}
    }
  }
}

struct CardioStatsPage: View {
  @EnvironmentObject var cardio: CardioController
  let session: CardioSession
  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      Text(formatClock(cardio.active)).font(.system(size: 34, weight: .semibold, design: .rounded)).monospacedDigit().foregroundStyle(Theme.mint)
      Text("of \(formatClock(session.totalSeconds))").font(.caption2).foregroundStyle(Theme.secondary)
      Text("\(Int(cardio.kcal.rounded())) kcal").font(.system(size: 17, design: .rounded))
      Text(cardio.mirrorConnected ? "Live on iPhone" : "iPhone not connected").font(.system(size: 11)).foregroundStyle(cardio.mirrorConnected ? Theme.mint : Theme.secondary)
    }
    .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 6)
  }
}

/// After the workout is saved: the emoji rating, then the summary.
struct CardioEndView: View {
  @EnvironmentObject var cardio: CardioController
  var body: some View {
    if cardio.stage == .rating {
      VStack(spacing: 8) {
        Text("How did it feel?").font(.system(.headline, design: .rounded))
        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 6) {
          ForEach([("easy", "😌"), ("justRight", "🙂"), ("hard", "😮‍💨"), ("couldntFinish", "😵")], id: \.0) { r in
            Button { cardio.rate(r.0) } label: { Text(r.1).font(.system(size: 30)).frame(maxWidth: .infinity, minHeight: 48).background(Theme.raised, in: RoundedRectangle(cornerRadius: 14)) }.buttonStyle(.plain).accessibilityLabel(r.0)
          }
        }
        Button("Skip") { cardio.rate(nil) }.font(.footnote).foregroundStyle(Theme.secondary)
      }
      .padding(.horizontal, 4)
    } else if let s = cardio.summary {
      ScrollView {
        VStack(alignment: .leading, spacing: 6) {
          Text(s.saved ? "Saved to Health" : "Done").font(.system(.headline, design: .rounded)).foregroundStyle(Theme.mint)
          Text(s.title).font(.footnote).foregroundStyle(Theme.secondary)
          row("Time", formatClock(s.seconds))
          if let p = s.inZonePct { row("In zone", "\(Int(p.rounded()))%") }
          if let a = s.avgHr { row("Avg HR", "\(Int(a.rounded())) bpm") }
          if let m = s.maxHr { row("Max HR", "\(Int(m.rounded())) bpm") }
          Button("Done") { cardio.dismissSummary() }.buttonStyle(PrimaryButtonStyle()).padding(.top, 6)
        }
        .padding(.horizontal, 4)
      }
    }
  }
  private func row(_ k: String, _ v: String) -> some View {
    HStack { Text(k).foregroundStyle(Theme.secondary); Spacer(); Text(v).fontWeight(.semibold).monospacedDigit() }.font(.system(size: 15, design: .rounded))
  }
}
