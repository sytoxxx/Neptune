import SwiftUI

// Neptune design tokens. Every screen on iPhone and Apple Watch uses these values instead of
// raw literals. See DESIGN-SYSTEM.md for when to use which token.

enum NeptuneColor {
    /// OLED black. The root background on both platforms.
    static let abyss = Color(hex: 0x000000)
    /// Navy-black. Behind full-screen previews and secondary backgrounds.
    static let deep = Color(hex: 0x050913)
    /// Card and row surface.
    static let surface = Color(hex: 0x0B1328)
    /// Raised surface: selected rows, nested cards, controls on a surface.
    static let surfaceRaised = Color(hex: 0x131D3A)
    /// 1 pt borders on surfaces.
    static let hairline = Color.white.opacity(0.08)

    /// The single action color: buttons, links, progress, selection.
    static let ocean = Color(hex: 0x3B8CFF)
    /// Ocean on dark text contexts, highlights in the brand mark.
    static let oceanSoft = Color(hex: 0x8ABEFF)
    /// Accent for the brand mark and rare secondary emphasis. Never a button color.
    static let violet = Color(hex: 0x8B6DFF)

    static let textPrimary = Color(hex: 0xF2F5FC)
    static let textSecondary = Color(hex: 0x8F9AB5)
    static let textTertiary = Color(hex: 0x5A6480)

    static let success = Color(hex: 0x3AD5A8)
    static let warning = Color(hex: 0xFFB84D)
    static let danger = Color(hex: 0xFF5C70)
    static let viewerControl = deep.opacity(0.65)
    static let paperLoading = Color(white: 0.94)
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: opacity)
    }
}

/// 4 pt spacing grid.
enum Space {
    static let xxs: CGFloat = 4
    static let xs: CGFloat = 8
    static let sm: CGFloat = 12
    static let md: CGFloat = 16
    static let lg: CGFloat = 24
    static let xl: CGFloat = 32
    static let xxl: CGFloat = 48
    static let touchTarget: CGFloat = 44
}

/// Continuous corner radii.
enum Radius {
    static let sm: CGFloat = 10
    static let md: CGFloat = 14
    static let lg: CGFloat = 20
    static let xl: CGFloat = 28
}

enum NeptuneFont {
    static let watchControl = Font.system(size: 13, weight: .semibold)
    /// Small uppercase label above a title or section ("LIBRARY", "ON APPLE WATCH").
    static var eyebrow: Font {
        #if os(watchOS)
        .system(size: 10, weight: .semibold).width(.expanded)
        #else
        .system(size: 11, weight: .semibold).width(.expanded)
        #endif
    }
    /// Large display numerals (watch privacy clock, stats).
    static func display(_ size: CGFloat) -> Font {
        .system(size: size, weight: .light, design: .rounded).monospacedDigit()
    }
}

enum NeptuneMotion {
    /// Default spring for state changes (cards appearing, status changes).
    static let standard = Animation.spring(response: 0.42, dampingFraction: 0.88)
    /// Small, fast feedback (press states, toggling controls).
    static let quick = Animation.easeOut(duration: 0.18)

    /// Returns nil when Reduce Motion is on, so `withAnimation(NeptuneMotion.adaptive(...))`
    /// changes state without movement.
    static func adaptive(_ reduceMotion: Bool, _ animation: Animation = standard) -> Animation? {
        reduceMotion ? nil : animation
    }
}
