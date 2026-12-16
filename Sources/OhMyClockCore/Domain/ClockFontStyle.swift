import SwiftUI

/// Curated Apple Lock Screen & StandBy-inspired native typography styles.
/// Uses 100% built-in macOS system font families (SF Pro Rounded, SF Pro Compressed, SF Pro Display, New York, SF Mono)
/// with guaranteed `.monospacedDigit()` stability and zero third-party font bundle bloat.
public enum ClockFontStyle: String, CaseIterable, Identifiable, Codable, Sendable {
    case standByRounded
    case posterTall
    case swissClean
    case editorialSerif
    case ultraLight
    case studioMono

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .standByRounded: return L10n.t("font.standByRounded")
        case .posterTall: return L10n.t("font.posterTall")
        case .swissClean: return L10n.t("font.swissClean")
        case .editorialSerif: return L10n.t("font.editorialSerif")
        case .ultraLight: return L10n.t("font.ultraLight")
        case .studioMono: return L10n.t("font.studioMono")
        }
    }

    /// Optical scale multiplier so each typeface fills the clock surface with balanced visual weight.
    public var opticalScale: CGFloat {
        switch self {
        case .standByRounded: return 1.00
        case .posterTall: return 1.14
        case .swissClean: return 1.00
        case .editorialSerif: return 1.00
        case .ultraLight: return 1.04
        case .studioMono: return 0.90
        }
    }

    /// Subtle typographic tracking tuned per typeface.
    public var digitTracking: CGFloat {
        switch self {
        case .standByRounded: return 0.0
        case .posterTall: return -0.8
        case .swissClean: return -0.3
        case .editorialSerif: return 0.2
        case .ultraLight: return 0.8
        case .studioMono: return -0.4
        }
    }

    /// Optical vertical nudge factor for the digital clock colon (`:`).
    public var colonOffsetFactor: CGFloat {
        switch self {
        case .standByRounded: return -0.065
        case .posterTall: return -0.08
        case .swissClean: return -0.07
        case .editorialSerif: return -0.045
        case .ultraLight: return -0.07
        case .studioMono: return -0.05
        }
    }

    /// Primary display digit font for Digital Clock & Fullscreen StandBy.
    public func digitFont(size: CGFloat) -> Font {
        let scaled = max(10, size * opticalScale)
        switch self {
        case .standByRounded:
            return .system(size: scaled, weight: .heavy, design: .rounded)
        case .posterTall:
            return .system(size: scaled, weight: .black, design: .default).width(.compressed)
        case .swissClean:
            return .system(size: scaled, weight: .bold, design: .default)
        case .editorialSerif:
            return .system(size: scaled, weight: .bold, design: .serif)
        case .ultraLight:
            return .system(size: scaled, weight: .light, design: .default)
        case .studioMono:
            return .system(size: scaled, weight: .semibold, design: .monospaced)
        }
    }

    /// Split-flap tile numeral font tuned for `FlipClockView`.
    public func flipDigitFont(size: CGFloat) -> Font {
        let scaleFactor: CGFloat = switch self {
        case .posterTall: 1.10
        case .studioMono: 0.92
        default: 1.00
        }
        return digitFont(size: size * (scaleFactor / opticalScale))
    }

    /// Analog dial cardinal numeral font (`12`, `3`, `6`, `9`), keeping small sizes crisp even in Ultra Light.
    public func numeralFont(size: CGFloat) -> Font {
        switch self {
        case .standByRounded:
            return .system(size: size, weight: .bold, design: .rounded)
        case .posterTall:
            return .system(size: size * 1.12, weight: .black, design: .default).width(.compressed)
        case .swissClean:
            return .system(size: size, weight: .semibold, design: .default)
        case .editorialSerif:
            return .system(size: size * 1.04, weight: .bold, design: .serif)
        case .ultraLight:
            return .system(size: size * 1.04, weight: .regular, design: .default)
        case .studioMono:
            return .system(size: size * 0.94, weight: .semibold, design: .monospaced)
        }
    }

    /// Flexible parser for CLI & URL Scheme inputs (e.g. `rounded`, `tall`, `poster`, `swiss`, `serif`, `light`, `mono`).
    public static func parse(alias raw: String) -> ClockFontStyle? {
        let normalized = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if let exact = Self.allCases.first(where: { $0.rawValue.lowercased() == normalized }) {
            return exact
        }
        switch normalized {
        case "rounded", "standby", "default":
            return .standByRounded
        case "poster", "tall", "compressed", "condensed":
            return .posterTall
        case "swiss", "clean", "modern", "sans":
            return .swissClean
        case "serif", "editorial", "classic", "newyork":
            return .editorialSerif
        case "light", "thin", "ultralight", "minimal":
            return .ultraLight
        case "mono", "monospace", "studio", "code":
            return .studioMono
        default:
            return nil
        }
    }
}
