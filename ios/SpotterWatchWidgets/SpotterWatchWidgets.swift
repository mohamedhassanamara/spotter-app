import SwiftUI
import WidgetKit

/// On the watch face: the next workout (or the set to do) and the streak. The Watch app leaves the data in the App Group.
@main
struct SpotterWatchWidgets: WidgetBundle {
  var body: some Widget {
    NextComplication()
    StreakComplication()
  }
}

private struct Entry: TimelineEntry {
  let date: Date
  let data: SpotterWidgetData?
}

private struct Provider: TimelineProvider {
  func placeholder(in context: Context) -> Entry { Entry(date: .now, data: nil) }
  func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) { completion(Entry(date: .now, data: .load())) }
  func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
    let data = SpotterWidgetData.load(), midnight = WidgetDay.nextMidnight(after: .now)
    completion(Timeline(entries: [Entry(date: .now, data: data), Entry(date: midnight, data: data)], policy: .after(midnight.addingTimeInterval(3600))))
  }
}

private struct NextComplication: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "SpotterWatchNext", provider: Provider()) { NextView(entry: $0).containerBackground(.clear, for: .widget) }
      .configurationDisplayName("Next workout")
      .description("What you train next, or the set to do.")
      .supportedFamilies([.accessoryRectangular, .accessoryInline, .accessoryCircular, .accessoryCorner])
  }
}

private struct NextView: View {
  @Environment(\.widgetFamily) private var family
  let entry: Entry

  var body: some View {
    let a = entry.data?.active, n = entry.data?.next, color = Color(argb: entry.data?.palette.accent ?? 0xFF7EF29A)
    switch family {
    case .accessoryInline: Label(a.map { "\($0.exercise) \($0.target)" } ?? n?.name ?? "Spotter", systemImage: "dumbbell.fill")
    case .accessoryCircular:
      if let a, a.total > 0 {
        Gauge(value: Double(a.done), in: 0...Double(a.total)) { Image(systemName: "dumbbell.fill") } currentValueLabel: { Text("\(a.done)") }
          .gaugeStyle(.accessoryCircular).tint(color)
      } else { ZStack { AccessoryWidgetBackground(); Image(systemName: "dumbbell.fill").font(.title3).foregroundStyle(color).widgetAccentable() } }
    case .accessoryCorner: Image(systemName: "dumbbell.fill").font(.title3).foregroundStyle(color).widgetLabel(a.map { "\($0.done)/\($0.total) sets" } ?? n?.name ?? "Spotter")
    default:
      VStack(alignment: .leading, spacing: 1) {
        Label(a?.name ?? "Next workout", systemImage: "dumbbell.fill").font(.caption2.weight(.bold)).foregroundStyle(color).widgetAccentable()
        Text(a?.exercise ?? n?.name ?? "Open Spotter").font(.headline).lineLimit(1)
        Text(a.map { "\($0.target) · \($0.done)/\($0.total) sets" } ?? n.map { "\($0.sets) sets · \($0.minutes) min" } ?? "on your iPhone").font(.caption2).foregroundStyle(.secondary)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
  }
}

private struct StreakComplication: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "SpotterWatchStreak", provider: Provider()) { StreakView(entry: $0).containerBackground(.clear, for: .widget) }
      .configurationDisplayName("Streak")
      .description("Your streak in days.")
      .supportedFamilies([.accessoryCircular, .accessoryInline, .accessoryCorner])
  }
}

private struct StreakView: View {
  @Environment(\.widgetFamily) private var family
  let entry: Entry

  var body: some View {
    let days = entry.data?.streak?.days(on: entry.date) ?? 0, color = Color(argb: entry.data?.palette.streak ?? 0xFFFF8A3D)
    switch family {
    case .accessoryInline: Label("\(days)-day streak", systemImage: "flame.fill")
    case .accessoryCorner: Image(systemName: "flame.fill").font(.title3).foregroundStyle(color).widgetLabel("\(days) days")
    default:
      ZStack {
        AccessoryWidgetBackground()
        VStack(spacing: -1) {
          Image(systemName: "flame.fill").font(.system(size: 13)).foregroundStyle(color).widgetAccentable()
          Text("\(days)").font(.system(size: 20, weight: .bold, design: .rounded)).minimumScaleFactor(0.6)
        }
      }
      .accessibilityLabel("\(days)-day streak")
    }
  }
}
