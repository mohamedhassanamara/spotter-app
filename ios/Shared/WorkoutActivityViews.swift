import SwiftUI
import WidgetKit

// The workout Live Activity's views. Compiled into the widget extension (which shows them on the lock screen and in the Dynamic Island)
// and into the app (which renders them to PNG for the layout checks in the integration tests: same code, same size).
//
// Budget: the lock screen gives an activity about 160 pt of height, so the layout is three tight rows: header (phase, exercise, set
// | one big timer), one row of warm-up chips, one "Next:" line.

// Mint Dark (docs/redesign): the defaults, used when the app sent no theme colors.
let activityAccent = Color(red: 0.494, green: 0.949, blue: 0.604)    // AppColors.primary  #7EF29A (mint: progress, rest)
let activityGreen = Color(red: 0.494, green: 0.949, blue: 0.604)     // AppColors.primary  #7EF29A
let activityWarm = Color(red: 1.0, green: 0.757, blue: 0.271)        // AppColors.warning  #FFC145
let activityPanel = Color(red: 0.090, green: 0.098, blue: 0.118)     // AppColors.surface  #17191E
let activitySecondary = Color(red: 0.604, green: 0.627, blue: 0.651) // AppColors.textSecondary #9AA0A6

typealias ActivityState = WorkoutActivityAttributes.ContentState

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

/// The colors the activity is drawn in: the app's theme when it sent one (every store theme), else Mint Dark.
struct ActivityPalette {
    let accent: Color, warm: Color, panel: Color, text: Color, secondary: Color
    let dark: Bool

    init(_ state: ActivityState) {
        if let p = state.palette {
            accent = Color(argb: p.accent)
            warm = Color(argb: p.warm)
            panel = Color(argb: p.panel)
            text = Color(argb: p.text)
            secondary = Color(argb: p.secondary)
            dark = p.dark
        } else {
            accent = activityAccent
            warm = activityWarm
            panel = activityPanel
            text = .white
            secondary = activitySecondary
            dark = true
        }
    }

    func tint(_ phase: String) -> Color { phase == "warmup" ? warm : accent }
}

func phaseIcon(_ phase: String) -> String {
    switch phase {
    case "warmup": return "flame.fill"
    case "rest": return "timer"
    case "done": return "checkmark.circle.fill"
    default: return "figure.strengthtraining.traditional"
    }
}

func phaseTint(_ phase: String) -> Color {
    switch phase {
    case "warmup": return activityWarm
    case "rest": return activityAccent
    default: return activityGreen
    }
}

func phaseTitle(_ phase: String) -> String {
    switch phase {
    case "warmup": return "WARM-UP"
    case "rest": return "REST"
    case "done": return "DONE"
    default: return "WORKING"
    }
}

/// The one big number: the rest countdown while resting, otherwise the workout's elapsed time.
/// All are system timers.
struct ActivityTimer: View {
    let state: ActivityState
    var size: CGFloat = 44

    var body: some View {
        Group {
            if state.phase == "rest", let start = state.restStart, let end = state.restEnd {
                Text(timerInterval: start...max(end, start.addingTimeInterval(1)), pauseTime: nil, countsDown: true, showsHours: false)
            } else {
                Text(state.workoutStart, style: .timer)
            }
        }
        .font(.system(size: size, weight: .heavy, design: .rounded))
        .monospacedDigit()
        .foregroundStyle(ActivityPalette(state).tint(state.phase))
        .lineLimit(1)
        .minimumScaleFactor(0.5)
        .multilineTextAlignment(.trailing)
        .frame(maxWidth: 150, alignment: .trailing)
    }
}

/// One row of compact warm-up chips: "25×6 ✓  40×4  50×3". Never a vertical list.
struct WarmupChips: View {
    let state: ActivityState

    var body: some View {
        let pal = ActivityPalette(state)
        return HStack(spacing: 6) {
            ForEach(Array(state.warmups.enumerated()), id: \.offset) { _, w in
                HStack(spacing: 3) {
                    Text(w.text).font(.system(size: 12, weight: .bold, design: .rounded))
                    if w.done { Image(systemName: "checkmark").font(.system(size: 9, weight: .heavy)) }
                }
                .foregroundStyle(w.done ? pal.accent : pal.text)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(Capsule().fill(w.done ? pal.accent.opacity(0.16) : pal.text.opacity(0.10)))
                .fixedSize()
            }
            if state.warmupsMore > 0 {
                Text("+\(state.warmupsMore)").font(.system(size: 11, weight: .bold)).foregroundStyle(pal.secondary)
            }
        }
        .lineLimit(1)
    }
}

/// A thin bar for the rest. [staticFraction] draws a fixed fill (used when rendering to PNG, where timer-driven bars do not render).
struct RestBar: View {
    let state: ActivityState
    var staticFraction: Double?

    var body: some View {
        let pal = ActivityPalette(state)
        if let f = staticFraction {
            GeometryReader { g in
                ZStack(alignment: .leading) {
                    Capsule().fill(pal.text.opacity(0.12))
                    Capsule().fill(pal.accent).frame(width: g.size.width * f)
                }
            }
            .frame(height: 4)
        } else if let start = state.restStart, let end = state.restEnd {
            ProgressView(timerInterval: start...max(end, start.addingTimeInterval(1)), countsDown: true) { EmptyView() } currentValueLabel: { EmptyView() }
                .tint(pal.accent)
                .frame(height: 4)
        }
    }
}

/// Lock screen content (and the Dynamic Island's expanded view uses the same pieces).
struct ActivityLockScreen: View {
    let workout: String
    let state: ActivityState
    var staticFraction: Double?

    var showChips: Bool { !state.warmups.isEmpty && state.warmups.contains { !$0.done } && state.phase != "done" }

    var body: some View {
        let pal = ActivityPalette(state)
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Label(phaseTitle(state.phase), systemImage: phaseIcon(state.phase))
                        .font(.system(size: 12, weight: .heavy))
                        .foregroundStyle(pal.tint(state.phase))
                    Text(state.exerciseName)
                        .font(.system(size: 18, weight: .bold))
                        .foregroundStyle(pal.text)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Text(state.setLabel.isEmpty ? workout : state.setLabel)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(pal.secondary)
                        .lineLimit(1)
                }
                Spacer(minLength: 4)
                ActivityTimer(state: state)
            }
            if showChips { WarmupChips(state: state) }
            HStack(spacing: 8) {
                Text(state.nextTarget)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(state.phase == "rest" || state.phase == "warmup" ? pal.text : pal.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if state.phase == "rest" { RestBar(state: state, staticFraction: staticFraction) }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }
}
