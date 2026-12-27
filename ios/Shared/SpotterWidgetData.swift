import Foundation
import SwiftUI

/// What the app leaves for its home and lock screen widgets, in the App Group both can read. The widgets never open the database: the app
/// writes this small file whenever something on it changes (lib/features/widgets/data/widget_sync.dart) and the system redraws them.
struct SpotterWidgetData: Codable, Equatable {
    static let group = "group.com.hassan.spotter.beta"
    static let file = "widgets.json"
    static let emblem = "emblem.png"
    static let spotter = "spotter.png"

    struct Palette: Codable, Equatable {
        var accent: UInt32 = 0xFF7EF29A
        var onAccent: UInt32 = 0xFF0B1A10
        var warm: UInt32 = 0xFFFFC145
        var streak: UInt32 = 0xFFFF8A3D
        var background: UInt32 = 0xFF0E1013
        var panel: UInt32 = 0xFF17191E
        var track: UInt32 = 0xFF2A2E35
        var text: UInt32 = 0xFFFFFFFF
        var secondary: UInt32 = 0xFF9AA0A6
        var dark: Bool = true
    }

    struct Next: Codable, Equatable {
        var name: String
        var exercises: [String]
        var sets: Int
        /// Roughly how long it takes, from the sets and rests in it.
        var minutes: Int
    }

    struct Active: Codable, Equatable {
        var name: String
        var startedAt: Double
        var done: Int
        var total: Int
        var exercise: String
        var target: String
    }

    struct Streak: Codable, Equatable {
        /// The streak on [day] ("2026-12-27"), today included when it was trained.
        var days: Int
        var day: String
        var trained: Bool
        /// The last day a workout still keeps it; nil without a streak.
        var chance: String?
        /// The days trained lately.
        var trainedDays: [String]
    }

    struct Rank: Codable, Equatable {
        var label: String
        var rr: Int
        var progress: Double
        var color: UInt32
    }

    struct Level: Codable, Equatable {
        var level: Int
        var progress: Double
    }

    struct Readiness: Codable, Equatable {
        var score: Int
        var label: String
        var color: UInt32
        var day: String
    }

    var palette = Palette()
    var next: Next?
    var active: Active?
    var streak: Streak?
    var rank: Rank?
    var level: Level?
    var readiness: Readiness?

    static var folder: URL? { FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group) }

    static func load() -> SpotterWidgetData? {
        guard let url = folder?.appendingPathComponent(file), let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(SpotterWidgetData.self, from: data)
    }
}

/// Calendar days as the app writes them, so a widget can work out "today" on its own after midnight without the app running.
enum WidgetDay {
    private static let calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.firstWeekday = 2
        return c
    }()

    static func key(_ date: Date) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    static func date(_ key: String) -> Date? {
        let p = key.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: p[0], month: p[1], day: p[2]))
    }

    static func between(_ a: String, _ b: String) -> Int {
        guard let x = date(a), let y = date(b) else { return 0 }
        return calendar.dateComponents([.day], from: x, to: y).day ?? 0
    }

    static func week(of date: Date) -> [Date] {
        let day = calendar.startOfDay(for: date)
        let back = (calendar.component(.weekday, from: day) + 5) % 7
        return (0..<7).compactMap { calendar.date(byAdding: .day, value: $0 - back, to: day) }
    }

    static func nextMidnight(after date: Date) -> Date {
        calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: date)) ?? date.addingTimeInterval(86_400)
    }
}

extension SpotterWidgetData.Streak {
    enum Mood { case trained, safe, lastChance, none }

    func trainedOn(_ key: String) -> Bool { trainedDays.contains(key) }

    /// The streak as it stands on [date], even when the app has not been opened since: a rest day counts once it is over, and the streak
    /// is gone the day after the last chance.
    func days(on date: Date) -> Int {
        let today = WidgetDay.key(date)
        guard days > 0, let chance, today <= chance else { return trainedOn(today) ? days : 0 }
        let passed = WidgetDay.between(day, today)
        return passed <= 0 ? days : days + passed - (trained ? 1 : 0)
    }

    func mood(on date: Date) -> Mood {
        let today = WidgetDay.key(date)
        if trainedOn(today) { return .trained }
        if days(on: date) == 0 { return .none }
        return today == chance ? .lastChance : .safe
    }
}

extension Color {
    /// 0xAARRGGBB.
    init(argb: UInt32) {
        self.init(.sRGB,
                  red: Double((argb >> 16) & 0xFF) / 255,
                  green: Double((argb >> 8) & 0xFF) / 255,
                  blue: Double(argb & 0xFF) / 255,
                  opacity: Double((argb >> 24) & 0xFF) / 255)
    }
}
