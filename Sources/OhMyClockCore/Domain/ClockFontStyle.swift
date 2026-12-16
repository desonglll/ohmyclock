import AppKit
import SwiftUI

/// Curated Apple Lock Screen & StandBy-inspired native typography styles.
/// Uses 100% built-in macOS system font families (SF Pro Rounded, SF Pro Compressed, SF Pro Display,
/// New York + Songti SC, PingFang SC, SF Mono) with guaranteed `.monospacedDigit()` stability
/// and synchronized styling across time digits, date/weekday lines, badges, and the attached typing HUD.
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

    public var subtitleDescription: String {
        switch self {
        case .standByRounded: return L10n.t("font.desc.standByRounded")
        case .posterTall: return L10n.t("font.desc.posterTall")
        case .swissClean: return L10n.t("font.desc.swissClean")
        case .editorialSerif: return L10n.t("font.desc.editorialSerif")
        case .ultraLight: return L10n.t("font.desc.ultraLight")
        case .studioMono: return L10n.t("font.desc.studioMono")
        }
    }

    /// Optical scale multiplier so each typeface fills the clock surface with balanced visual weight.
    public var opticalScale: CGFloat {
        switch self {
        case .standByRounded: return 1.00
        case .posterTall: return 1.18
        case .swissClean: return 1.00
        case .editorialSerif: return 1.00
        case .ultraLight: return 1.05
        case .studioMono: return 0.90
        }
    }

    /// Subtle typographic tracking tuned per typeface for main time digits.
    public var digitTracking: CGFloat {
        switch self {
        case .standByRounded: return 0.0
        case .posterTall: return -1.1
        case .swissClean: return -0.3
        case .editorialSerif: return 0.2
        case .ultraLight: return 1.4
        case .studioMono: return -0.4
        }
    }

    /// Harmonized tracking for the date / weekday / focus metadata line.
    public var metadataTracking: CGFloat {
        switch self {
        case .standByRounded: return 0.5
        case .posterTall: return 1.1
        case .swissClean: return 0.7
        case .editorialSerif: return 0.8
        case .ultraLight: return 1.5
        case .studioMono: return 0.3
        }
    }

    /// Optical vertical nudge factor for the digital clock colon (`:`).
    public var colonOffsetFactor: CGFloat {
        switch self {
        case .standByRounded: return -0.065
        case .posterTall: return -0.085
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
            return .system(size: scaled, weight: .ultraLight, design: .default)
        case .studioMono:
            return .system(size: scaled, weight: .semibold, design: .monospaced)
        }
    }

    /// Synchronized font for date, weekday (`12月16日 · 周三` / `Wed, Dec 16`), and Focus badges.
    /// Uses native macOS cascade descriptors so Chinese/CJK characters visibly match Serif (`Songti SC`)
    /// and Ultra Light (`PingFang SC Light`) alongside Latin & numerals.
    public func metadataFont(size: CGFloat) -> Font {
        let clamped = max(8.5, size)
        switch self {
        case .standByRounded:
            return .system(size: clamped, weight: .semibold, design: .rounded)
        case .posterTall:
            return .system(size: clamped * 1.06, weight: .bold, design: .default).width(.condensed)
        case .swissClean:
            return .system(size: clamped, weight: .medium, design: .default)
        case .editorialSerif:
            return Self.cascadedFont(
                size: clamped * 1.04,
                weight: .semibold,
                design: .serif,
                cjkFallbackPostScriptName: "STSongti-SC-Bold"
            )
        case .ultraLight:
            return Self.cascadedFont(
                size: clamped * 1.02,
                weight: .light,
                design: .default,
                cjkFallbackPostScriptName: "PingFangSC-Light"
            )
        case .studioMono:
            return .system(size: clamped * 0.94, weight: .medium, design: .monospaced)
        }
    }

    /// Synchronized font for compact corner badges (`AM`/`PM`, timezone tags, `KPM`/`WPM` labels).
    public func badgeFont(size: CGFloat) -> Font {
        let clamped = max(8.0, size)
        switch self {
        case .standByRounded:
            return .system(size: clamped, weight: .bold, design: .rounded)
        case .posterTall:
            return .system(size: clamped * 1.08, weight: .heavy, design: .default).width(.condensed)
        case .swissClean:
            return .system(size: clamped, weight: .semibold, design: .default)
        case .editorialSerif:
            return Self.cascadedFont(
                size: clamped * 1.02,
                weight: .bold,
                design: .serif,
                cjkFallbackPostScriptName: "STSongti-SC-Bold"
            )
        case .ultraLight:
            return Self.cascadedFont(
                size: clamped,
                weight: .regular,
                design: .default,
                cjkFallbackPostScriptName: "PingFangSC-Light"
            )
        case .studioMono:
            return .system(size: clamped * 0.94, weight: .semibold, design: .monospaced)
        }
    }

    /// Synchronized numeric font for the attached typing speed HUD (`KPM` / `WPM`) values.
    public func hudMetricFont(size: CGFloat) -> Font {
        let clamped = max(10, size)
        switch self {
        case .standByRounded:
            return .system(size: clamped, weight: .bold, design: .rounded)
        case .posterTall:
            return .system(size: clamped * 1.12, weight: .heavy, design: .default).width(.compressed)
        case .swissClean:
            return .system(size: clamped, weight: .semibold, design: .default)
        case .editorialSerif:
            return .system(size: clamped * 1.04, weight: .bold, design: .serif)
        case .ultraLight:
            return .system(size: clamped * 1.04, weight: .light, design: .default)
        case .studioMono:
            return .system(size: clamped * 0.94, weight: .semibold, design: .monospaced)
        }
    }

    /// Split-flap tile numeral font tuned for `FlipClockView`.
    public func flipDigitFont(size: CGFloat) -> Font {
        let scaleFactor: CGFloat = switch self {
        case .posterTall: 1.12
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
            return .system(size: size * 1.16, weight: .black, design: .default).width(.compressed)
        case .swissClean:
            return .system(size: size, weight: .semibold, design: .default)
        case .editorialSerif:
            return .system(size: size * 1.06, weight: .bold, design: .serif)
        case .ultraLight:
            return .system(size: size * 1.04, weight: .light, design: .default)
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

    private static func cascadedFont(
        size: CGFloat,
        weight: NSFont.Weight,
        design: NSFontDescriptor.SystemDesign,
        cjkFallbackPostScriptName: String
    ) -> Font {
        let base = NSFont.systemFont(ofSize: size, weight: weight)
        let designed = base.fontDescriptor.withDesign(design) ?? base.fontDescriptor
        let cjk = NSFontDescriptor(name: cjkFallbackPostScriptName, size: size)
        let combined = designed.addingAttributes([.cascadeList: [cjk]])
        if let nsFont = NSFont(descriptor: combined, size: size) {
            return Font(nsFont)
        }
        return .system(size: size, weight: .semibold)
    }
}
