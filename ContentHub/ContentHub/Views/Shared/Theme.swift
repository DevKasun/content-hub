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

extension Color {
    /// A colour that switches with the window's light or dark appearance.
    init(light: String, dark: String) {
        let l = NSColor(Color(hex: light)), d = NSColor(Color(hex: dark))
        self.init(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? d : l
        })
    }
}

/// App palette. Dark values mirror the web app's --dark CSS variables; light values follow macOS's light look.
enum Theme {
    static let bg = Color(light: "#f5f6f9", dark: "#0e1017")
    static let panel = Color(light: "#ffffff", dark: "#161923")
    static let panel2 = Color(light: "#eef0f4", dark: "#1d2130")
    static let text = Color(light: "#1b1e27", dark: "#e8eaf2")
    static let muted = Color(light: "#5d6478", dark: "#9aa1b8")
    static let faint = Color(light: "#8a90a2", dark: "#6b7288")
    static let border = Color(light: "#dfe2ea", dark: "#272c3d")
    static let accent = Color(light: "#5b5bd6", dark: "#818cf8")
    static let accentSoft = Color(light: "#e6e7fb", dark: "#232744")
    static let danger = Color(light: "#d61f45", dark: "#e11d48")
}

/// The appearance choice saved in AppState.settings.theme ("auto" | "light" | "dark").
enum AppearanceMode: String, CaseIterable, Identifiable {
    case auto, light, dark
    var id: String { rawValue }

    init(setting: String) { self = AppearanceMode(rawValue: setting) ?? .auto }

    var label: String {
        switch self {
        case .auto: return "System"
        case .light: return "Light"
        case .dark: return "Dark"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .auto: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

private struct GlassSurfacesKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// When true, cards and pill buttons render as Liquid Glass (used on the Overview, over its live background).
    var glassSurfaces: Bool {
        get { self[GlassSurfacesKey.self] }
        set { self[GlassSurfacesKey.self] = newValue }
    }
}

/// The card "panel": solid on most pages. Where `glassSurfaces` is on (the Overview, over its live
/// background) it becomes a near-solid dark slab with a Liquid Glass edge, so data stays easy to read.
struct CardSurface: ViewModifier {
    var cornerRadius: CGFloat = 12
    @Environment(\.glassSurfaces) private var glass

    static let darkSlab = Color(light: "#ffffff", dark: "#0b0d14").opacity(0.9)

    @ViewBuilder func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        if glass {
            content
                .background(Self.darkSlab, in: shape)
                .clipShape(shape)
                .glassEffect(.regular, in: shape)
                .shadow(color: .black.opacity(0.35), radius: 10, y: 4)
        } else {
            content
                .background(Theme.panel)
                .clipShape(shape)
                .overlay(shape.stroke(Theme.border, lineWidth: 1))
        }
    }
}

struct CardBackground: ViewModifier {
    var padding: CGFloat = 14
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .modifier(CardSurface())
    }
}

extension View {
    func cardStyle(padding: CGFloat = 14) -> some View { modifier(CardBackground(padding: padding)) }
    func cardSurface(cornerRadius: CGFloat = 12) -> some View { modifier(CardSurface(cornerRadius: cornerRadius)) }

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
    @Environment(\.glassSurfaces) private var glass

    @ViewBuilder func makeBody(configuration: Configuration) -> some View {
        if glass {
            configuration.label
                .font(.system(size: 13, weight: .medium))
                .padding(.horizontal, 12).padding(.vertical, 7)
                .foregroundStyle(primary ? .white : Theme.text)
                .background(primary ? Theme.accent.opacity(0.9) : CardSurface.darkSlab, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .glassEffect(.regular.interactive(), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                .opacity(configuration.isPressed ? 0.85 : 1)
        } else {
            solidBody(configuration)
        }
    }

    private func solidBody(_ configuration: Configuration) -> some View {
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
