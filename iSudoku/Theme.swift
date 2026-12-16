import SwiftUI

/// Player's choice in Settings; `system` follows the device.
enum Appearance: String, CaseIterable {
    case system, light, dark
    static let key = "isudoku-appearance"

    #if os(macOS)
    var nsAppearance: NSAppearance? {
        switch self {
        case .system: return nil
        case .light: return NSAppearance(named: .aqua)
        case .dark: return NSAppearance(named: .darkAqua)
        }
    }
    #else
    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
    #endif
}

/// Graphite and muted amber, with a warm paper variant for light mode. Semantic tokens keep
/// selection, candidates and conflicts distinct from decorative surfaces.
enum Theme {
    static let bg = dynamic(light: 0xF7F5EE, dark: 0x141716)
    static let bgPanel = dynamic(light: 0xEFEDE3, dark: 0x191D1B)
    static let bgPanel2 = dynamic(light: 0xFFFFFF, dark: 0x202622)
    static let border = dynamic(light: 0x1E2421, dark: 0xE2E8F0, alpha: 0.14)
    static let borderStrong = dynamic(light: 0x1E2421, dark: 0xE2E8F0, alpha: 0.38)
    static let text = dynamic(light: 0x1E2421, dark: 0xF0F1E9)
    static let textDim = dynamic(light: 0x4D574F, dark: 0xB4BCB3)
    static let textFaint = dynamic(light: 0x626B63, dark: 0x8D998F)
    static let accent = dynamic(light: 0x8A5A0C, dark: 0xE8B86D)
    static let accentLight = dynamic(light: 0x7A4A00, dark: 0xF5CE90)
    static let accentDark = dynamic(light: 0xA06A18, dark: 0xC99548)
    static let accentGlow = accent.opacity(0.12)
    static let danger = dynamic(light: 0xB3261E, dark: 0xFF8C87)
    static let ok = dynamic(light: 0x1B7A3D, dark: 0x22C55E)

    // Sudoku-specific
    static let givenDigit = text
    static let userDigit = accentLight
    static let selectedCellBg = dynamic(light: 0xF3DCAE, dark: 0x55472F)
    static let peerHighlightBg = dynamic(light: 0xE8EDDF, dark: 0x28332B)
    static let sameNumberHighlightBg = dynamic(light: 0xE6DEB8, dark: 0x414332)
    static let conflictBg = dynamic(light: 0xF8D9D5, dark: 0x492E2B)
    static let conflictText = danger
    static let noteText = textDim

    static let radius: CGFloat = 10
    static let ease: Animation = .timingCurve(0.22, 1, 0.36, 1, duration: 0.35)

    private static func dynamic(light: UInt32, dark: UInt32, alpha: CGFloat = 1) -> Color {
        func parts(_ hex: UInt32) -> (CGFloat, CGFloat, CGFloat) {
            (CGFloat(hex >> 16 & 0xFF) / 255, CGFloat(hex >> 8 & 0xFF) / 255, CGFloat(hex & 0xFF) / 255)
        }
        let l = parts(light), d = parts(dark)
        #if os(macOS)
        return Color(nsColor: NSColor(name: nil) { appearance in
            let c = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? d : l
            return NSColor(srgbRed: c.0, green: c.1, blue: c.2, alpha: alpha)
        })
        #else
        return Color(uiColor: UIColor { traits in
            let c = traits.userInterfaceStyle == .dark ? d : l
            return UIColor(red: c.0, green: c.1, blue: c.2, alpha: alpha)
        })
        #endif
    }
}

extension Font {
    /// A size that follows the Dynamic Type setting on iOS. macOS has no such setting and its
    /// text styles are much smaller, so there the size is used as it is.
    static func scaled(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        #if os(iOS)
        let style: Font.TextStyle
        switch size {
        case ...11: style = .caption2
        case ...12: style = .caption
        case ...13: style = .footnote
        case ...15: style = .subheadline
        case ...16: style = .callout
        case ...17: style = .body
        case ...20: style = .title3
        default: style = .title2
        }
        return .system(style, weight: weight)
        #else
        return .system(size: size, weight: weight)
        #endif
    }
}
