import AppKit
import SwiftUI

/// McAnLink's peacock palette, shared with the Android app and the design
/// canvas. Orange is the primary action, teal/blue the surfaces and selection,
/// gold the ornament. Text on orange is dark for contrast.
enum Peacock {
    // Surfaces and text switch with the appearance (Settings › Appearance);
    // the light values come from the design canvas's "Mac app refresh" row.
    static let midnight = dynamic(dark: 0x071A2B, light: 0xEFE8DA)
    static let surface = dynamic(dark: 0x0C253A, light: 0xFFFDF8)
    static let surfaceHigh = dynamic(dark: 0x12304A, light: 0xF3ECDD)
    static let input = dynamic(dark: 0x0A2135, light: 0xFFFFFF)
    static let blue = Color(hex: 0x0B3D63)
    static let teal = Color(hex: 0x0E7C86)
    static let feather = Color(hex: 0x138A6B)
    /// Hairlines and ornament.
    static let gold = dynamic(dark: 0xD9A441, light: 0xB08028)
    /// Gold text, eyebrows and icons.
    static let goldLight = dynamic(dark: 0xE9C77E, light: 0x8A6414)
    static let orange = Color(hex: 0xF07F2E)
    /// Orange used as text or a link.
    static let orangeText = dynamic(dark: 0xF3A25B, light: 0xB5530F)
    /// Teal used as text ("Allowed", "Connected").
    static let tealText = dynamic(dark: 0x9FE6DC, light: 0x0A646C)
    static let okText = dynamic(dark: 0x3FD3A6, light: 0x0B6B53)
    /// Main text.
    static let ivory = dynamic(dark: 0xF5EFE3, light: 0x0B2A44)
    static let muted = dynamic(dark: 0xA9B8C6, light: 0x4E6274)
    static let soft = dynamic(dark: 0xC9D4DE, light: 0x33495C)
    static let onOrange = Color(hex: 0x1A0E05)
    /// Text on the hero gradient, which stays dark in both themes.
    static let onHero = Color(hex: 0xF5EFE3)
    static let heroMuted = Color(hex: 0xC9D4DE)
    /// A faint wash for chips and tracks.
    static let chip = dynamic(dark: 0xF5EFE3, light: 0x0B2A44, darkAlpha: 0.06, lightAlpha: 0.05)
    static let track = dynamic(dark: 0xF5EFE3, light: 0x0B2A44, darkAlpha: 0.12, lightAlpha: 0.10)
    static let selection = dynamic(dark: 0x0E7C86, light: 0x0E7C86, darkAlpha: 0.22, lightAlpha: 0.12)

    static let ground = LinearGradient(colors: [dynamic(dark: 0x0C2A44, light: 0xF7F3EA), midnight], startPoint: .top, endPoint: .bottom)
    static let sidebar = LinearGradient(colors: [dynamic(dark: 0x0B2640, light: 0xE4EEED), dynamic(dark: 0x071A2B, light: 0xF1ECE0)], startPoint: .top, endPoint: .bottom)
    static let hero = LinearGradient(colors: [teal, blue], startPoint: .topLeading, endPoint: .bottomTrailing)
    static let heroDeep = LinearGradient(colors: [teal, blue, Color(hex: 0x082A47)], startPoint: .topLeading, endPoint: .bottomTrailing)
    static let action = LinearGradient(colors: [Color(hex: 0xF59A45), Color(hex: 0xE0661F)], startPoint: .topLeading, endPoint: .bottomTrailing)

    static func dynamic(dark: UInt32, light: UInt32, darkAlpha: CGFloat = 1, lightAlpha: CGFloat = 1) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            return NSColor(hex: isDark ? dark : light, alpha: isDark ? darkAlpha : lightAlpha)
        })
    }

    /// Feather-eye motif: nested ellipses of green, gold, teal and deep blue.
    struct FeatherEye: View {
        var body: some View {
            ZStack {
                Ellipse().fill(Peacock.feather)
                Ellipse().fill(Peacock.gold).scaleEffect(x: 0.74, y: 0.74).offset(y: 1)
                Ellipse().fill(Peacock.teal).scaleEffect(x: 0.53, y: 0.54).offset(y: 2)
                Ellipse().fill(Peacock.blue).scaleEffect(x: 0.34, y: 0.35).offset(y: 3)
            }
            .aspectRatio(40.0 / 48.0, contentMode: .fit)
            .accessibilityHidden(true)
        }
    }
}

extension NSColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
    }
}

/// Type one step larger than macOS's defaults (body 15 instead of 13), so the
/// app reads comfortably from a desk. Headings use the serif display face.
enum PFont {
    static let largeTitle = Font.system(size: 30, weight: .semibold, design: .serif)
    static let title = Font.system(size: 25)
    static let title2 = Font.system(size: 20)
    static let title3 = Font.system(size: 17)
    static let headline = Font.system(size: 15, weight: .semibold)
    static let body = Font.system(size: 15)
    static let callout = Font.system(size: 14)
    static let subheadline = Font.system(size: 13.5)
    static let footnote = Font.system(size: 13)
    static let caption = Font.system(size: 13)
    static let caption2 = Font.system(size: 12)
    /// Gold small-caps eyebrow above a section.
    static let eyebrow = Font.system(size: 12, weight: .bold)
    static func display(_ size: CGFloat) -> Font { .system(size: size, weight: .semibold, design: .serif) }
}

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

/// Orange gradient capsule with dark text: the one primary-action style.
/// Disabled, it turns grey and flat so it never looks clickable.
struct PeacockPrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { Styled(configuration: configuration) }

    private struct Styled: View {
        let configuration: ButtonStyleConfiguration
        @Environment(\.isEnabled) private var enabled
        var body: some View {
            configuration.label
                .font(PFont.body.weight(.bold))
                .foregroundStyle(Peacock.onOrange)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(Peacock.action, in: Capsule())
                .saturation(enabled ? 1 : 0)
                .shadow(color: enabled ? Peacock.orange.opacity(0.35) : .clear, radius: 8, y: 3)
                .opacity(enabled ? (configuration.isPressed ? 0.85 : 1) : 0.4)
        }
    }
}

/// Dark card with a gold hairline, used for grouped content.
struct PeacockCard: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(14)
            .background(Peacock.surface, in: RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Peacock.gold.opacity(0.35)))
            .shadow(color: Color(hex: 0x0B2A44).opacity(0.08), radius: 13, y: 5)
    }
}

extension View {
    func peacockCard() -> some View { modifier(PeacockCard()) }
}
