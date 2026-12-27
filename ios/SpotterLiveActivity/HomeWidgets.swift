import SwiftUI
import WidgetKit

// The home and lock screen widgets. They draw the app's own art (the rank emblem and Spotter are pictures the app rendered) in the colors
// of the theme in use, and work out "today" themselves, so a widget is right in the morning even if the app was not opened.

struct SpotterEntry: TimelineEntry {
    let date: Date
    let data: SpotterWidgetData?
}

struct SpotterProvider: TimelineProvider {
    func placeholder(in context: Context) -> SpotterEntry { SpotterEntry(date: Date(), data: .preview) }

    func getSnapshot(in context: Context, completion: @escaping (SpotterEntry) -> Void) {
        completion(SpotterEntry(date: Date(), data: SpotterWidgetData.load() ?? (context.isPreview ? .preview : nil)))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<SpotterEntry>) -> Void) {
        let now = Date(), data = SpotterWidgetData.load(), midnight = WidgetDay.nextMidnight(after: now)
        completion(Timeline(entries: [SpotterEntry(date: now, data: data), SpotterEntry(date: midnight, data: data)], policy: .after(midnight.addingTimeInterval(3600))))
    }
}

extension SpotterWidgetData {
    /// What the widget gallery shows before the app has been opened.
    static var preview: SpotterWidgetData {
        let today = Date(), key = WidgetDay.key(today)
        let days = [0, 1, 3, 4].map { WidgetDay.key(today.addingTimeInterval(-86_400 * Double($0))) }
        return SpotterWidgetData(
            next: .init(name: "Upper", exercises: ["Bench Press", "Lat Pulldown", "Shoulder Press"], sets: 18, minutes: 60),
            streak: .init(days: 12, day: key, trained: true, chance: WidgetDay.key(today.addingTimeInterval(86_400 * 3)), trainedDays: days),
            rank: .init(label: "Gold 2", rr: 64, progress: 0.64, color: 0xFFFFD25A),
            level: .init(level: 14, progress: 0.4)
        )
    }
}

// MARK: - pieces

private struct Look {
    let p: SpotterWidgetData.Palette
    init(_ d: SpotterWidgetData?) { p = d?.palette ?? .init() }
    var accent: Color { Color(argb: p.accent) }
    var onAccent: Color { Color(argb: p.onAccent) }
    var warm: Color { Color(argb: p.warm) }
    var streak: Color { Color(argb: p.streak) }
    var panel: Color { Color(argb: p.panel) }
    var background: Color { Color(argb: p.background) }
    var track: Color { Color(argb: p.track) }
    var text: Color { Color(argb: p.text) }
    var secondary: Color { Color(argb: p.secondary) }
}

private struct Panel: View {
    let look: Look
    let glow: Color
    var body: some View {
        ZStack {
            LinearGradient(colors: [look.panel, look.background], startPoint: .top, endPoint: .bottom)
            RadialGradient(colors: [glow.opacity(0.28), .clear], center: .topTrailing, startRadius: 0, endRadius: 190)
        }
    }
}

private struct Art: View {
    let name: String
    var body: some View {
        if let url = SpotterWidgetData.folder?.appendingPathComponent(name), let image = UIImage(contentsOfFile: url.path) {
            Image(uiImage: image).resizable().scaledToFit()
        }
    }
}

private struct Eyebrow: View {
    let text: String
    let color: Color
    var body: some View { Text(text).font(.system(size: 11, weight: .heavy, design: .rounded)).kerning(0.5).foregroundStyle(color).lineLimit(1) }
}

private struct Bar: View {
    let value: Double
    let color: Color
    let track: Color
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(track)
                Capsule().fill(color).frame(width: max(6, g.size.width * min(1, max(0, value))))
            }
        }
        .frame(height: 6)
    }
}

private struct WeekDots: View {
    let streak: SpotterWidgetData.Streak?
    let date: Date
    let look: Look
    var size: CGFloat = 15
    var letters = true
    private static let names = ["M", "T", "W", "T", "F", "S", "S"]

    var body: some View {
        let today = WidgetDay.key(date)
        HStack(spacing: 0) {
            ForEach(Array(WidgetDay.week(of: date).enumerated()), id: \.offset) { i, day in
                let key = WidgetDay.key(day), done = streak?.trainedOn(key) ?? false
                VStack(spacing: 3) {
                    if letters {
                        Text(Self.names[i]).font(.system(size: 9, weight: .bold, design: .rounded)).foregroundStyle(key == today ? look.text : look.secondary)
                    }
                    ZStack {
                        Circle().fill(done ? look.streak : look.track)
                        if done { Image(systemName: "checkmark").font(.system(size: size * 0.5, weight: .black)).foregroundStyle(look.background) }
                        if key == today && !done { Circle().strokeBorder(look.streak, lineWidth: 1.5) }
                    }
                    .frame(width: size, height: size)
                }
                .frame(maxWidth: .infinity)
            }
        }
    }
}

private struct OpenApp: View {
    let look: Look
    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: "dumbbell.fill").font(.title2).foregroundStyle(look.accent)
            Text("Open Spotter once to fill this in").font(.system(size: 12, weight: .semibold)).multilineTextAlignment(.center).foregroundStyle(look.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private func link(_ path: String) -> URL? { URL(string: "spotterbeta://app/\(path)") }

// MARK: - next workout

struct WorkoutWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "SpotterWorkout", provider: SpotterProvider()) { e in WorkoutWidgetView(entry: e) }
            .configurationDisplayName("Next workout")
            .description("What you train next, or the workout you are in.")
            .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
    }
}

private struct WorkoutWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: SpotterEntry

    var body: some View {
        let look = Look(entry.data), active = entry.data?.active
        content(look)
            .containerBackground(for: .widget) { Panel(look: look, glow: look.accent) }
            .widgetURL(link(active == nil ? "home" : "workout"))
    }

    @ViewBuilder private func content(_ look: Look) -> some View {
        switch family {
        case .accessoryInline:
            if let a = entry.data?.active { Label("\(a.name) · \(a.done)/\(a.total) sets", systemImage: "dumbbell.fill") }
            else if let n = entry.data?.next { Label("Next: \(n.name)", systemImage: "dumbbell.fill") }
            else { Label("Spotter", systemImage: "dumbbell.fill") }
        case .accessoryRectangular: rectangular
        case .systemMedium: medium(look)
        default: small(look)
        }
    }

    private var rectangular: some View {
        VStack(alignment: .leading, spacing: 1) {
            if let a = entry.data?.active {
                Label(a.name, systemImage: "dumbbell.fill").font(.headline).widgetAccentable().lineLimit(1)
                Text(a.exercise).lineLimit(1)
                Text("\(a.done) of \(a.total) sets").foregroundStyle(.secondary)
            } else if let n = entry.data?.next {
                Label(n.name, systemImage: "dumbbell.fill").font(.headline).widgetAccentable().lineLimit(1)
                Text(n.exercises.prefix(2).joined(separator: ", ")).lineLimit(1)
                Text("\(n.sets) sets · about \(n.minutes) min").foregroundStyle(.secondary).lineLimit(1)
            } else {
                Text("Open Spotter").font(.headline)
            }
        }
        .font(.system(size: 13))
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func start(_ text: String, _ look: Look) -> some View {
        Label(text, systemImage: "play.fill")
            .font(.system(size: 13, weight: .heavy, design: .rounded))
            .foregroundStyle(look.onAccent)
            .padding(.horizontal, 12).padding(.vertical, 7)
            .background(Capsule().fill(look.accent))
    }

    @ViewBuilder private func small(_ look: Look) -> some View {
        if let a = entry.data?.active {
            VStack(alignment: .leading, spacing: 4) {
                Eyebrow(text: "TRAINING NOW", color: look.accent)
                Text(Date(timeIntervalSince1970: a.startedAt / 1000), style: .timer)
                    .font(.system(size: 30, weight: .heavy, design: .rounded)).monospacedDigit().foregroundStyle(look.text).minimumScaleFactor(0.6).lineLimit(1)
                Text(a.exercise).font(.system(size: 14, weight: .bold)).foregroundStyle(look.text).lineLimit(2).minimumScaleFactor(0.8)
                Spacer(minLength: 0)
                Text("\(a.done) of \(a.total) sets").font(.system(size: 12, weight: .semibold)).foregroundStyle(look.secondary)
                Bar(value: a.total == 0 ? 0 : Double(a.done) / Double(a.total), color: look.accent, track: look.track)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        } else if let n = entry.data?.next {
            VStack(alignment: .leading, spacing: 2) {
                Eyebrow(text: "NEXT WORKOUT", color: look.accent)
                Text(n.name).font(.system(size: 22, weight: .heavy, design: .rounded)).foregroundStyle(look.text).lineLimit(2).minimumScaleFactor(0.6)
                Text("\(n.sets) sets · \(n.minutes) min").font(.system(size: 12, weight: .semibold)).foregroundStyle(look.secondary).lineLimit(1)
                Spacer(minLength: 0)
                HStack(alignment: .bottom) {
                    Image(systemName: "dumbbell.fill").font(.system(size: 15, weight: .black)).foregroundStyle(look.onAccent).frame(width: 38, height: 38).background(Circle().fill(look.accent))
                    Spacer()
                    Art(name: SpotterWidgetData.spotter).frame(width: 62, height: 62)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        } else {
            OpenApp(look: look)
        }
    }

    @ViewBuilder private func medium(_ look: Look) -> some View {
        if let a = entry.data?.active {
            HStack(spacing: 14) {
                small(look)
                VStack(alignment: .leading, spacing: 4) {
                    Eyebrow(text: a.name.uppercased(), color: look.secondary)
                    Text(a.target).font(.system(size: 17, weight: .bold, design: .rounded)).foregroundStyle(look.text).lineLimit(3).minimumScaleFactor(0.7)
                    Spacer(minLength: 0)
                    start("Resume", look)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            }
        } else if let n = entry.data?.next {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    Eyebrow(text: "NEXT WORKOUT", color: look.accent)
                    Text(n.name).font(.system(size: 24, weight: .heavy, design: .rounded)).foregroundStyle(look.text).lineLimit(1).minimumScaleFactor(0.6)
                    ForEach(n.exercises.prefix(2), id: \.self) { Text($0).font(.system(size: 13, weight: .medium)).foregroundStyle(look.secondary).lineLimit(1) }
                    if n.exercises.count > 2 { Text("and \(n.exercises.count - 2) more").font(.system(size: 13, weight: .medium)).foregroundStyle(look.secondary) }
                    Spacer(minLength: 0)
                    HStack(spacing: 10) {
                        // The one place on a widget that starts a workout; everywhere else a tap opens the app.
                        if let url = link("start") { Link(destination: url) { start("Start", look) } }
                        Text("\(n.sets) sets · \(n.minutes) min").font(.system(size: 12, weight: .semibold)).foregroundStyle(look.secondary).lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                Art(name: SpotterWidgetData.spotter).frame(width: 96)
            }
        } else {
            OpenApp(look: look)
        }
    }
}

// MARK: - streak

struct StreakWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "SpotterStreak", provider: SpotterProvider()) { e in StreakWidgetView(entry: e) }
            .configurationDisplayName("Streak")
            .description("Your streak and this week, at a glance.")
            .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

private struct StreakWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: SpotterEntry

    private var days: Int { entry.data?.streak?.days(on: entry.date) ?? 0 }
    private var line: String {
        switch entry.data?.streak?.mood(on: entry.date) {
        case .trained: return "Done for today"
        case .safe: return "Today can be a rest day"
        case .lastChance: return "Train today to keep it"
        default: return "Train to start one"
        }
    }

    var body: some View {
        let look = Look(entry.data)
        content(look)
            .containerBackground(for: .widget) { Panel(look: look, glow: days > 0 ? look.streak : look.accent) }
            .widgetURL(link("home"))
    }

    @ViewBuilder private func content(_ look: Look) -> some View {
        switch family {
        case .accessoryInline: Label("\(days)-day streak", systemImage: "flame.fill")
        case .accessoryCircular:
            ZStack {
                AccessoryWidgetBackground()
                VStack(spacing: -2) {
                    Image(systemName: "flame.fill").font(.system(size: 15)).widgetAccentable()
                    Text("\(days)").font(.system(size: 20, weight: .heavy, design: .rounded)).minimumScaleFactor(0.6)
                }
            }
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                Label("\(days)-day streak", systemImage: "flame.fill").font(.headline).widgetAccentable()
                Text(line).font(.system(size: 13)).lineLimit(1).minimumScaleFactor(0.8)
                WeekDots(streak: entry.data?.streak, date: entry.date, look: look, size: 10, letters: false)
            }
        case .systemMedium:
            if entry.data == nil { OpenApp(look: look) } else {
                HStack(spacing: 16) {
                    count(look)
                    VStack(alignment: .leading, spacing: 10) {
                        Text(line).font(.system(size: 15, weight: .bold)).foregroundStyle(look.text).lineLimit(2)
                        WeekDots(streak: entry.data?.streak, date: entry.date, look: look, size: 20)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        default:
            if entry.data == nil { OpenApp(look: look) } else {
                VStack(alignment: .leading, spacing: 0) {
                    count(look)
                    Text(line).font(.system(size: 12, weight: .semibold)).foregroundStyle(look.secondary).lineLimit(2).minimumScaleFactor(0.8)
                    Spacer(minLength: 4)
                    WeekDots(streak: entry.data?.streak, date: entry.date, look: look, size: 14)
                }
            }
        }
    }

    private func count(_ look: Look) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 5) {
            Image(systemName: "flame.fill").font(.system(size: 26)).foregroundStyle(days > 0 ? AnyShapeStyle(LinearGradient(colors: [look.warm, look.streak], startPoint: .top, endPoint: .bottom)) : AnyShapeStyle(look.track))
            Text("\(days)").font(.system(size: 40, weight: .black, design: .rounded)).foregroundStyle(look.text).minimumScaleFactor(0.5)
            Text(days == 1 ? "day" : "days").font(.system(size: 13, weight: .bold)).foregroundStyle(look.secondary)
        }
        .lineLimit(1)
    }
}

// MARK: - rank

struct RankWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "SpotterRank", provider: SpotterProvider()) { e in RankWidgetView(entry: e) }
            .configurationDisplayName("Rank")
            .description("Your emblem and how far the next one is.")
            .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular])
    }
}

private struct RankWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: SpotterEntry

    var body: some View {
        let look = Look(entry.data), rank = entry.data?.rank
        content(look, rank)
            .containerBackground(for: .widget) { Panel(look: look, glow: rank.map { Color(argb: $0.color) } ?? look.accent) }
            .widgetURL(link("ladder"))
    }

    @ViewBuilder private func content(_ look: Look, _ rank: SpotterWidgetData.Rank?) -> some View {
        if family == .accessoryCircular {
            Gauge(value: min(1, rank?.progress ?? 0)) { Text("RR") } currentValueLabel: { Text("\(rank?.rr ?? 0)") }
                .gaugeStyle(.accessoryCircular)
        } else if entry.data == nil {
            OpenApp(look: look)
        } else if family == .systemMedium {
            HStack(spacing: 14) {
                Art(name: SpotterWidgetData.emblem).frame(width: 104)
                VStack(alignment: .leading, spacing: 5) {
                    Eyebrow(text: "OVERALL RANK", color: look.secondary)
                    Text(rank?.label ?? "Unranked").font(.system(size: 24, weight: .heavy, design: .rounded)).foregroundStyle(look.text).lineLimit(1).minimumScaleFactor(0.6)
                    if let rank { Bar(value: rank.progress, color: Color(argb: rank.color), track: look.track) }
                    Spacer(minLength: 0)
                    HStack(spacing: 14) {
                        if let l = entry.data?.level { fact("Level \(l.level)", "\(Int((l.progress * 100).rounded()))%", look.accent, look) }
                        if let r = entry.data?.readiness, r.day == WidgetDay.key(entry.date) { fact("Readiness", "\(r.score)", Color(argb: r.color), look) }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            }
        } else {
            VStack(spacing: 4) {
                Art(name: SpotterWidgetData.emblem).frame(maxHeight: .infinity)
                Text(rank?.label ?? "Unranked").font(.system(size: 16, weight: .heavy, design: .rounded)).foregroundStyle(look.text).lineLimit(1).minimumScaleFactor(0.7)
                if let rank { Bar(value: rank.progress, color: Color(argb: rank.color), track: look.track) }
            }
        }
    }

    private func fact(_ name: String, _ value: String, _ color: Color, _ look: Look) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(name).font(.system(size: 11, weight: .semibold)).foregroundStyle(look.secondary)
            Text(value).font(.system(size: 17, weight: .heavy, design: .rounded)).foregroundStyle(color)
        }
        .lineLimit(1)
    }
}
