import SwiftUI

/// The iPhone's theme on a black screen.
struct Look: Equatable {
  var accent = Color(argb: 0xFF7EF29A)
  var onAccent = Color(argb: 0xFF0B1A10)
  var warm = Color(argb: 0xFFFFC145)
  var streak = Color(argb: 0xFFFF8A3D)
  let danger = Color(red: 1, green: 0.36, blue: 0.36)
  let panel = Color.white.opacity(0.12)
  let quiet = Color.white.opacity(0.62)

  init(_ c: ThemeColors?) {
    guard let c else { return }
    // A light theme's colors are dark enough for paper; here they have to shine.
    func lit(_ v: UInt32) -> Color {
      guard !c.dark else { return Color(argb: v) }
      let p = [16, 8, 0].map { Double((v >> UInt32($0)) & 0xFF) / 255 }, top = max(p.max() ?? 0, 0.01), up = max(1, 0.92 / top)
      return Color(red: min(1, p[0] * up * 0.8 + 0.2), green: min(1, p[1] * up * 0.8 + 0.2), blue: min(1, p[2] * up * 0.8 + 0.2))
    }
    accent = lit(c.accent)
    onAccent = c.dark ? Color(argb: c.onAccent) : .black
    warm = lit(c.warm)
    streak = lit(c.streak)
  }

  func zone(_ z: Int?) -> Color {
    switch z {
    case 1: return .gray
    case 2: return accent
    case 3: return warm
    case 4: return streak
    case 5: return danger
    default: return danger
    }
  }
}

private struct LookKey: EnvironmentKey { static let defaultValue = Look(nil) }
extension EnvironmentValues {
  var look: Look {
    get { self[LookKey.self] }
    set { self[LookKey.self] = newValue }
  }
}

/// A press that shows, without the system's grey capsule.
struct PadStyle: ButtonStyle {
  var fill: Color
  var ink: Color = .white
  var radius: CGFloat = 14
  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .foregroundStyle(ink)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .background(fill, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
      .opacity(configuration.isPressed ? 0.6 : 1)
      .scaleEffect(configuration.isPressed ? 0.96 : 1)
      .contentShape(Rectangle())
  }
}
