import SwiftUI

/// Mint Dark on the Watch: near-black, mint accent, big targets, one primary action per screen.
enum Theme {
  static let bg = Color(red: 0.043, green: 0.051, blue: 0.067)
  static let card = Color(red: 0.094, green: 0.102, blue: 0.125)
  static let raised = Color(red: 0.137, green: 0.149, blue: 0.180)
  static let mint = Color(red: 0.494, green: 0.949, blue: 0.604)
  static let onMint = Color(red: 0.03, green: 0.09, blue: 0.05)
  static let text = Color.white
  static let secondary = Color(white: 0.62)
  static let warning = Color(red: 1.0, green: 0.75, blue: 0.25)
  static let danger = Color(red: 1.0, green: 0.36, blue: 0.40)
  static let zones: [Color] = [Color(white: 0.6), Color(red: 0.49, green: 0.95, blue: 0.60), Color(red: 1.0, green: 0.85, blue: 0.3), Color(red: 1.0, green: 0.6, blue: 0.25), Color(red: 1.0, green: 0.36, blue: 0.4)]
}

/// The one big button of a screen.
struct PrimaryButtonStyle: ButtonStyle {
  var color: Color = Theme.mint
  var fg: Color = Theme.onMint
  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .font(.system(size: 17, weight: .bold, design: .rounded))
      .foregroundStyle(fg)
      .frame(maxWidth: .infinity, minHeight: 48)
      .background(color.opacity(configuration.isPressed ? 0.7 : 1), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
  }
}

struct QuietButtonStyle: ButtonStyle {
  func makeBody(configuration: Configuration) -> some View {
    configuration.label
      .font(.system(size: 15, weight: .semibold, design: .rounded))
      .foregroundStyle(Theme.text)
      .frame(maxWidth: .infinity, minHeight: 44)
      .background(Theme.raised.opacity(configuration.isPressed ? 0.6 : 1), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
  }
}

func formatKg(_ w: Double) -> String { w == w.rounded() ? String(Int(w)) : String(format: "%.1f", w) }
func formatClock(_ seconds: Int) -> String {
  let s = max(0, seconds)
  return s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, (s % 3600) / 60, s % 60) : String(format: "%d:%02d", s / 60, s % 60)
}
func effortLabel(_ e: Int?) -> String { switch e { case nil: return "–"; case 0: return "F"; case 3: return "3+"; default: return String(e!) } }
