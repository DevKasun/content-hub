import SwiftUI
import AppKit

extension Color {
    init(hex: String) {
        var s = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        s.removeAll { $0 == "#" }
        var value: UInt64 = 0
        Scanner(string: s).scanHexInt64(&value)
        let r, g, b: UInt64
        (r, g, b) = (value >> 16 & 0xFF, value >> 8 & 0xFF, value & 0xFF)
        self.init(.sRGB, red: Double(r) / 255, green: Double(g) / 255, blue: Double(b) / 255, opacity: 1)
    }

    /// Round-trips a ColorPicker selection back into the "#rrggbb" format Brand stores.
    var hexString: String {
        let c = NSColor(self).usingColorSpace(.sRGB) ?? NSColor(calibratedRed: 0.39, green: 0.4, blue: 0.95, alpha: 1)
        let r = Int(round(c.redComponent * 255))
        let g = Int(round(c.greenComponent * 255))
        let b = Int(round(c.blueComponent * 255))
        return String(format: "#%02x%02x%02x", r, g, b)
    }
}

/// Palette mirrors the web app's --dark CSS variables so the native app keeps the same look.
enum Theme {
    static let bg = Color(hex: "#0e1017")
    static let panel = Color(hex: "#161923")
    static let panel2 = Color(hex: "#1d2130")
    static let text = Color(hex: "#e8eaf2")
    static let muted = Color(hex: "#9aa1b8")
    static let faint = Color(hex: "#6b7288")
    static let border = Color(hex: "#272c3d")
    static let accent = Color(hex: "#818cf8")
    static let accentSoft = Color(hex: "#232744")
    static let danger = Color(hex: "#e11d48")
}

struct CardBackground: ViewModifier {
    var padding: CGFloat = 14
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(Theme.panel)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Theme.border, lineWidth: 1))
    }
}

extension View {
    func cardStyle(padding: CGFloat = 14) -> some View { modifier(CardBackground(padding: padding)) }

    func tagStyle(color: Color) -> some View {
        self
            .font(.system(size: 12))
            .padding(.horizontal, 8).padding(.vertical, 2)
            .background(color.opacity(0.1))
            .foregroundStyle(color)
            .clipShape(Capsule())
    }

    func plainTagStyle() -> some View {
        self
            .font(.system(size: 12))
            .padding(.horizontal, 8).padding(.vertical, 2)
            .background(Theme.panel2)
            .foregroundStyle(Theme.muted)
            .clipShape(RoundedRectangle(cornerRadius: 6))
    }
}

struct PillButtonStyle: ButtonStyle {
    var primary: Bool = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .medium))
            .padding(.horizontal, 12).padding(.vertical, 7)
            .background(primary ? Theme.accent : Theme.panel)
            .foregroundStyle(primary ? .white : Theme.text)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(primary ? .clear : Theme.border, lineWidth: 1))
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

struct ChipButtonStyle: ButtonStyle {
    var on: Bool = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13))
            .padding(.horizontal, 10).padding(.vertical, 4)
            .background(on ? Theme.accentSoft : Theme.panel)
            .foregroundStyle(on ? Theme.accent : Theme.muted)
            .clipShape(Capsule())
            .overlay(Capsule().stroke(on ? Theme.accent : Theme.border, lineWidth: 1))
    }
}
